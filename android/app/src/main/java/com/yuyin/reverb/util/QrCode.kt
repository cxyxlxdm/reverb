package com.yuyin.reverb.util

/**
 * 极简 QR 码编码器(Byte 模式 / 纠错等级 L / 版本 1–15)。
 *
 * 为什么手写而不是引库:上游约束是「不接任何第三方 SDK」,而扫码登录需要在
 * Android / 鸿蒙两端都把 B 站下发的登录地址画成二维码 —— 两端都没有系统级的
 * 「生成二维码」API(iOS / macOS 有 CoreImage,所以那两端走系统能力)。
 * 这里只做编码,不碰任何平台类,方便直接用 JUnit 钉住矩阵。
 *
 * 覆盖范围:版本 1–15，可容纳网易云登录的 512 字节长链接。超出抛 [IllegalArgumentException],不静默截断。
 *
 * 正确性判据:与 Python `qrcode` 库在 8 种掩码下逐格比对,版本 1–9 全部 diff=0
 * (自动选掩码只影响选哪个合法掩码,不改变可扫描性,所以不比惩罚分实现)。
 */
object QrCode {

    // 版本 v 的总码字数 / 块数 / 每块纠错码字数(纠错等级 L)。
    private val TOTAL = intArrayOf(0, 26, 44, 70, 100, 134, 172, 196, 242, 292, 346, 404, 466, 532, 581, 655)
    private val BLOCKS = intArrayOf(0, 1, 1, 1, 1, 1, 2, 2, 2, 2, 4, 4, 4, 4, 4, 6)
    private val EC_PER_BLOCK = intArrayOf(0, 7, 10, 15, 20, 26, 18, 20, 24, 30, 18, 20, 24, 26, 30, 22)
    private val ALIGN = arrayOf(
        intArrayOf(), intArrayOf(), intArrayOf(6, 18), intArrayOf(6, 22), intArrayOf(6, 26),
        intArrayOf(6, 30), intArrayOf(6, 34), intArrayOf(6, 22, 38), intArrayOf(6, 24, 42),
        intArrayOf(6, 26, 46),
        intArrayOf(6, 28, 50), intArrayOf(6, 30, 54), intArrayOf(6, 32, 58),
        intArrayOf(6, 34, 62), intArrayOf(6, 26, 46, 66), intArrayOf(6, 26, 48, 70)
    )

    /** 编码结果:边长 [size] 的方阵,[modules] 里 true 表示黑点。不含静区。 */
    class Matrix(val size: Int, val modules: Array<BooleanArray>) {
        fun at(x: Int, y: Int): Boolean = modules[y][x]
    }

    fun encode(text: String): Matrix {
        val data = text.toByteArray(Charsets.UTF_8)
        val v = pickVersion(data.size)
        val total = TOTAL[v]
        val capacity = dataCapacity(v)
        val blocks = BLOCKS[v]
        val ecpb = EC_PER_BLOCK[v]

        // ---- 1. 比特流:模式 0100 + 长度(版本 10 起为 16 位) + 字节 ----
        val bits = ArrayList<Int>(total * 8)
        fun push(value: Int, n: Int) {
            for (i in n - 1 downTo 0) bits.add((value shr i) and 1)
        }
        push(0b0100, 4)
        push(data.size, lengthBits(v))
        for (b in data) push(b.toInt() and 0xFF, 8)
        val cap = capacity * 8
        repeat(minOf(4, cap - bits.size)) { bits.add(0) }
        while (bits.size % 8 != 0) bits.add(0)
        val codewords = ArrayList<Int>(capacity)
        var bi = 0
        while (bi < bits.size) {
            var value = 0
            for (k in 0 until 8) value = (value shl 1) or bits[bi + k]
            codewords.add(value)
            bi += 8
        }
        val pad = intArrayOf(0xEC, 0x11)
        var pi = 0
        while (codewords.size < capacity) {
            codewords.add(pad[pi % 2])
            pi++
        }

        // ---- 2. RS 纠错 + 交错 ----
        // 混合块先短后长，长块在交错时多输出一个字节。
        var offset = 0
        val blockData = Array(blocks) { b ->
            val count = capacity / blocks + if (b >= blocks - capacity % blocks) 1 else 0
            IntArray(count) { codewords[offset++] }
        }
        val blockEc = Array(blocks) { b -> rsEncode(blockData[b], ecpb) }
        val final = IntArray(total)
        var fi = 0
        for (i in blockData.last().indices) for (block in blockData) {
            if (i < block.size) final[fi++] = block[i]
        }
        for (i in 0 until ecpb) for (b in 0 until blocks) final[fi++] = blockEc[b][i]

        // ---- 3. 矩阵骨架 ----
        val size = 17 + 4 * v
        val mat = Array(size) { IntArray(size) }
        val fn = Array(size) { BooleanArray(size) }
        fun setf(x: Int, y: Int, value: Int) {
            if (x in 0 until size && y in 0 until size) {
                mat[y][x] = value
                fn[y][x] = true
            }
        }

        // 定位图案 + 分隔符:以三个 3x3 中心画到 d=4,内部 d=2 留白、d=3 外框。
        val centers = arrayOf(intArrayOf(3, 3), intArrayOf(size - 4, 3), intArrayOf(3, size - 4))
        for (c in centers) {
            for (dy in -4..4) for (dx in -4..4) {
                val d = maxOf(kotlin.math.abs(dx), kotlin.math.abs(dy))
                setf(c[0] + dx, c[1] + dy, if (d != 2 && d != 4) 1 else 0)
            }
        }
        // 时序
        for (i in 8 until size - 8) {
            setf(i, 6, if (i % 2 == 0) 1 else 0)
            setf(6, i, if (i % 2 == 0) 1 else 0)
        }
        // 对齐图案(跳过与定位图案重叠的三个角)
        val al = ALIGN[v]
        for (i in al.indices) for (j in al.indices) {
            if ((i == 0 && j == 0) || (i == 0 && j == al.size - 1) || (i == al.size - 1 && j == 0)) continue
            for (dy in -2..2) for (dx in -2..2) {
                setf(al[j] + dx, al[i] + dy, if (maxOf(kotlin.math.abs(dx), kotlin.math.abs(dy)) != 1) 1 else 0)
            }
        }
        // 版本信息(v >= 7)
        if (v >= 7) {
            var rem = v
            repeat(12) { rem = (rem shl 1) xor ((rem shr 11) * 0x1F25) }
            val b = (v shl 12) or rem
            for (i in 0 until 18) {
                val bit = (b shr i) and 1
                val a = size - 11 + i % 3
                val bb = i / 3
                setf(a, bb, bit)
                setf(bb, a, bit)
            }
        }
        // 预留格式信息区(跳过时序穿过的 (8,6) / (6,8))
        for (i in 0 until 9) {
            if (i != 6) {
                setf(8, i, 0)
                setf(i, 8, 0)
            }
        }
        for (i in 0 until 8) {
            setf(size - 1 - i, 8, 0)
            setf(8, size - 1 - i, 0)
        }
        setf(8, size - 8, 1)

        // ---- 4. 数据放置:从右下角两列一组之字形往上 ----
        var idx = 0
        var right = size - 1
        while (right >= 1) {
            if (right == 6) right = 5
            for (vert in 0 until size) {
                for (j in 0 until 2) {
                    val x = right - j
                    val upward = ((right + 1) and 2) == 0
                    val y = if (upward) size - 1 - vert else vert
                    if (!fn[y][x]) {
                        val bit = if (idx < final.size * 8) (final[idx shr 3] shr (7 - (idx and 7))) and 1 else 0
                        mat[y][x] = bit
                        idx++
                    }
                }
            }
            right -= 2
        }

        // ---- 5. 八种掩码选惩罚分最低者 ----
        var best: Array<BooleanArray>? = null
        var bestPenalty = Int.MAX_VALUE
        for (mask in 0 until 8) {
            val cand = Array(size) { y -> BooleanArray(size) { x -> mat[y][x] == 1 } }
            for (y in 0 until size) for (x in 0 until size) {
                if (!fn[y][x] && maskBit(mask, x, y)) cand[y][x] = !cand[y][x]
            }
            drawFormat(cand, size, mask)
            val p = penalty(cand, size)
            if (p < bestPenalty) {
                bestPenalty = p
                best = cand
            }
        }
        return Matrix(size, best!!)
    }

    private fun dataCapacity(v: Int) = TOTAL[v] - BLOCKS[v] * EC_PER_BLOCK[v]
    private fun lengthBits(v: Int) = if (v < 10) 8 else 16

    private fun pickVersion(nbytes: Int): Int {
        for (v in 1..TOTAL.lastIndex) {
            if (nbytes <= dataCapacity(v) - (4 + lengthBits(v) + 7) / 8) return v
        }
        throw IllegalArgumentException("QR payload too long: $nbytes bytes")
    }

    private fun gfMul(a0: Int, b0: Int): Int {
        var a = a0
        var b = b0
        var p = 0
        repeat(8) {
            if ((b and 1) != 0) p = p xor a
            val hi = a and 0x80
            a = (a shl 1) and 0xFF
            if (hi != 0) a = a xor 0x11D
            b = b shr 1
        }
        return p
    }

    private fun rsGen(n: Int): IntArray {
        var g = intArrayOf(1)
        var alpha = 1
        repeat(n) {
            val ng = IntArray(g.size + 1)
            for (j in g.indices) {
                ng[j] = ng[j] xor g[j]
                ng[j + 1] = ng[j + 1] xor gfMul(g[j], alpha)
            }
            g = ng
            alpha = gfMul(alpha, 2)
        }
        return g
    }

    private fun rsEncode(data: IntArray, n: Int): IntArray {
        val g = rsGen(n)
        val res = IntArray(data.size + n)
        for (i in data.indices) res[i] = data[i]
        for (i in data.indices) {
            val coef = res[i]
            if (coef != 0) {
                for (j in g.indices) res[i + j] = res[i + j] xor gfMul(g[j], coef)
            }
        }
        return IntArray(n) { res[data.size + it] }
    }

    private fun maskBit(mask: Int, x: Int, y: Int): Boolean = when (mask) {
        0 -> (x + y) % 2 == 0
        1 -> y % 2 == 0
        2 -> x % 3 == 0
        3 -> (x + y) % 3 == 0
        4 -> (x / 3 + y / 2) % 2 == 0
        5 -> (x * y) % 2 + (x * y) % 3 == 0
        6 -> ((x * y) % 2 + (x * y) % 3) % 2 == 0
        else -> ((x + y) % 2 + (x * y) % 3) % 2 == 0
    }

    private fun drawFormat(m: Array<BooleanArray>, size: Int, mask: Int) {
        val d = (0b01 shl 3) or mask
        var rem = d
        repeat(10) { rem = (rem shl 1) xor ((rem shr 9) * 0x537) }
        val b = ((d shl 10) or rem) xor 0x5412
        fun bit(i: Int) = ((b shr i) and 1) == 1
        for (i in 0 until 6) m[i][8] = bit(i)
        m[7][8] = bit(6)
        m[8][8] = bit(7)
        m[8][7] = bit(8)
        for (i in 9 until 15) m[8][14 - i] = bit(i)
        for (i in 0 until 8) m[8][size - 1 - i] = bit(i)
        for (i in 8 until 15) m[size - 15 + i][8] = bit(i)
        m[size - 8][8] = true
    }

    private fun penalty(m: Array<BooleanArray>, size: Int): Int {
        var p = 0
        // 连续同色 >= 5
        for (y in 0 until size) {
            var run = 1
            for (x in 1 until size) {
                if (m[y][x] == m[y][x - 1]) run++ else {
                    if (run >= 5) p += 3 + (run - 5)
                    run = 1
                }
            }
            if (run >= 5) p += 3 + (run - 5)
        }
        for (x in 0 until size) {
            var run = 1
            for (y in 1 until size) {
                if (m[y][x] == m[y - 1][x]) run++ else {
                    if (run >= 5) p += 3 + (run - 5)
                    run = 1
                }
            }
            if (run >= 5) p += 3 + (run - 5)
        }
        // 2x2 同色块
        for (y in 0 until size - 1) for (x in 0 until size - 1) {
            val c = m[y][x]
            if (m[y][x + 1] == c && m[y + 1][x] == c && m[y + 1][x + 1] == c) p += 3
        }
        // 1:1:3:1:1 模式(含两侧各 4 个空白位)
        val pat = booleanArrayOf(true, false, true, true, true, false, true, false, false, false, false)
        val pat2 = booleanArrayOf(false, false, false, false, true, false, true, true, true, false, true)
        fun matches(get: (Int) -> Boolean): Boolean {
            var ok1 = true
            var ok2 = true
            for (i in 0 until 11) {
                val v = get(i)
                if (v != pat[i]) ok1 = false
                if (v != pat2[i]) ok2 = false
            }
            return ok1 || ok2
        }
        for (y in 0 until size) for (x in 0 until size - 10) {
            if (matches { i -> m[y][x + i] }) p += 40
        }
        for (x in 0 until size) for (y in 0 until size - 10) {
            if (matches { i -> m[y + i][x] }) p += 40
        }
        // 深色比例
        var dark = 0
        for (y in 0 until size) for (x in 0 until size) if (m[y][x]) dark++
        val total = size * size
        val k = kotlin.math.abs(dark * 20 - total * 10) / total
        p += k * 10
        return p
    }
}
