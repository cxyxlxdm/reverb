/**
 * 极简 QR 码编码器(Byte 模式 / 纠错等级 L / 版本 1-9)。与 Android `QrCode.kt` 同一算法,
 * 同一组标准矩阵向量。
 *
 * 鸿蒙没有系统级「生成二维码」API,上游约束又不接三方 SDK,所以手写这一份;
 * 只做编码、不碰任何平台类,单测直接钉矩阵。
 */
export class QrMatrix {
  readonly size: number;
  readonly modules: boolean[][];

  constructor(size: number, modules: boolean[][]) {
    this.size = size;
    this.modules = modules;
  }

  at(x: number, y: number): boolean {
    return this.modules[y][x];
  }
}

export class QrCode {
  private static readonly TOTAL: number[] = [0, 26, 44, 70, 100, 134, 172, 196, 242, 292];
  private static readonly DATA_PER_BLOCK: number[] = [0, 19, 34, 55, 80, 108, 68, 78, 97, 116];
  private static readonly BLOCKS: number[] = [0, 1, 1, 1, 1, 1, 2, 2, 2, 2];
  private static readonly EC_PER_BLOCK: number[] = [0, 7, 10, 15, 20, 26, 18, 20, 24, 30];
  private static readonly ALIGN: number[][] = [
    [], [], [6, 18], [6, 22], [6, 26],
    [6, 30], [6, 34], [6, 22, 38], [6, 24, 42], [6, 26, 46]
  ];

  static encode(text: string): QrMatrix {
    const data = QrCode.utf8(text);
    const v = QrCode.pickVersion(data.length);
    const total = QrCode.TOTAL[v];
    const dbpb = QrCode.DATA_PER_BLOCK[v];
    const blocks = QrCode.BLOCKS[v];
    const ecpb = QrCode.EC_PER_BLOCK[v];

    // 1. 比特流
    const bits: number[] = [];
    QrCode.pushBits(bits, 0b0100, 4);
    QrCode.pushBits(bits, data.length, 8);
    for (let i = 0; i < data.length; i++) QrCode.pushBits(bits, data[i], 8);
    const cap = dbpb * blocks * 8;
    const term = Math.min(4, cap - bits.length);
    for (let i = 0; i < term; i++) bits.push(0);
    while (bits.length % 8 !== 0) bits.push(0);
    const codewords: number[] = [];
    for (let bi = 0; bi < bits.length; bi += 8) {
      let value = 0;
      for (let k = 0; k < 8; k++) value = (value << 1) | bits[bi + k];
      codewords.push(value);
    }
    const pad: number[] = [0xec, 0x11];
    let pi = 0;
    while (codewords.length < dbpb * blocks) {
      codewords.push(pad[pi % 2]);
      pi++;
    }

    // 2. RS 纠错 + 交错
    const blockData: number[][] = [];
    for (let b = 0; b < blocks; b++) {
      const arr: number[] = [];
      for (let i = 0; i < dbpb; i++) arr.push(codewords[b * dbpb + i]);
      blockData.push(arr);
    }
    const blockEc: number[][] = [];
    for (let b = 0; b < blocks; b++) blockEc.push(QrCode.rsEncode(blockData[b], ecpb));
    const final: number[] = [];
    for (let i = 0; i < dbpb; i++) for (let b = 0; b < blocks; b++) final.push(blockData[b][i]);
    for (let i = 0; i < ecpb; i++) for (let b = 0; b < blocks; b++) final.push(blockEc[b][i]);

    // 3. 矩阵骨架
    const size = 17 + 4 * v;
    const mat: number[][] = [];
    const fn: boolean[][] = [];
    for (let y = 0; y < size; y++) {
      const row: number[] = [];
      const frow: boolean[] = [];
      for (let x = 0; x < size; x++) {
        row.push(0);
        frow.push(false);
      }
      mat.push(row);
      fn.push(frow);
    }
    const setf = (x: number, y: number, value: number): void => {
      if (x >= 0 && x < size && y >= 0 && y < size) {
        mat[y][x] = value;
        fn[y][x] = true;
      }
    };
    const centers: number[][] = [[3, 3], [size - 4, 3], [3, size - 4]];
    for (let ci = 0; ci < centers.length; ci++) {
      const cx = centers[ci][0];
      const cy = centers[ci][1];
      for (let dy = -4; dy <= 4; dy++) {
        for (let dx = -4; dx <= 4; dx++) {
          const d = Math.max(Math.abs(dx), Math.abs(dy));
          setf(cx + dx, cy + dy, d !== 2 && d !== 4 ? 1 : 0);
        }
      }
    }
    for (let i = 8; i < size - 8; i++) {
      setf(i, 6, i % 2 === 0 ? 1 : 0);
      setf(6, i, i % 2 === 0 ? 1 : 0);
    }
    const al = QrCode.ALIGN[v];
    for (let i = 0; i < al.length; i++) {
      for (let j = 0; j < al.length; j++) {
        if ((i === 0 && j === 0) || (i === 0 && j === al.length - 1) || (i === al.length - 1 && j === 0)) continue;
        for (let dy = -2; dy <= 2; dy++) {
          for (let dx = -2; dx <= 2; dx++) {
            setf(al[j] + dx, al[i] + dy, Math.max(Math.abs(dx), Math.abs(dy)) !== 1 ? 1 : 0);
          }
        }
      }
    }
    if (v >= 7) {
      let rem = v;
      for (let i = 0; i < 12; i++) rem = (rem << 1) ^ ((rem >> 11) * 0x1f25);
      const b = (v << 12) | rem;
      for (let i = 0; i < 18; i++) {
        const bit = (b >> i) & 1;
        const a = size - 11 + i % 3;
        const bb = Math.floor(i / 3);
        setf(a, bb, bit);
        setf(bb, a, bit);
      }
    }
    for (let i = 0; i < 9; i++) {
      if (i !== 6) {
        setf(8, i, 0);
        setf(i, 8, 0);
      }
    }
    for (let i = 0; i < 8; i++) {
      setf(size - 1 - i, 8, 0);
      setf(8, size - 1 - i, 0);
    }
    setf(8, size - 8, 1);

    // 4. 数据放置
    let idx = 0;
    let right = size - 1;
    while (right >= 1) {
      if (right === 6) right = 5;
      for (let vert = 0; vert < size; vert++) {
        for (let j = 0; j < 2; j++) {
          const x = right - j;
          const upward = ((right + 1) & 2) === 0;
          const y = upward ? size - 1 - vert : vert;
          if (!fn[y][x]) {
            const bit = idx < final.length * 8
              ? (final[idx >> 3] >> (7 - (idx & 7))) & 1
              : 0;
            mat[y][x] = bit;
            idx++;
          }
        }
      }
      right -= 2;
    }

    // 5. 八种掩码选惩罚分最低
    let best: boolean[][] | null = null;
    let bestPenalty = 2147483647;
    for (let mask = 0; mask < 8; mask++) {
      const cand: boolean[][] = [];
      for (let y = 0; y < size; y++) {
        const row: boolean[] = [];
        for (let x = 0; x < size; x++) row.push(mat[y][x] === 1);
        cand.push(row);
      }
      for (let y = 0; y < size; y++) {
        for (let x = 0; x < size; x++) {
          if (!fn[y][x] && QrCode.maskBit(mask, x, y)) cand[y][x] = !cand[y][x];
        }
      }
      QrCode.drawFormat(cand, size, mask);
      const p = QrCode.penalty(cand, size);
      if (p < bestPenalty) {
        bestPenalty = p;
        best = cand;
      }
    }
    return new QrMatrix(size, best as boolean[][]);
  }

  private static pushBits(bits: number[], value: number, n: number): void {
    for (let i = n - 1; i >= 0; i--) bits.push((value >> i) & 1);
  }

  private static pickVersion(nbytes: number): number {
    for (let v = 1; v <= 9; v++) {
      const cap = QrCode.DATA_PER_BLOCK[v] * QrCode.BLOCKS[v] * 8;
      if (4 + 8 + 8 * nbytes <= cap) return v;
    }
    throw new Error(`QR payload too long: ${nbytes} bytes`);
  }

  private static gfMul(a0: number, b0: number): number {
    let a = a0;
    let b = b0;
    let p = 0;
    for (let i = 0; i < 8; i++) {
      if ((b & 1) !== 0) p = p ^ a;
      const hi = a & 0x80;
      a = (a << 1) & 0xff;
      if (hi !== 0) a = a ^ 0x11d;
      b = b >> 1;
    }
    return p;
  }

  private static rsGen(n: number): number[] {
    let g: number[] = [1];
    let alpha = 1;
    for (let i = 0; i < n; i++) {
      const ng: number[] = [];
      for (let j = 0; j < g.length + 1; j++) ng.push(0);
      for (let j = 0; j < g.length; j++) {
        ng[j] = ng[j] ^ g[j];
        ng[j + 1] = ng[j + 1] ^ QrCode.gfMul(g[j], alpha);
      }
      g = ng;
      alpha = QrCode.gfMul(alpha, 2);
    }
    return g;
  }

  private static rsEncode(data: number[], n: number): number[] {
    const g = QrCode.rsGen(n);
    const res: number[] = [];
    for (let i = 0; i < data.length + n; i++) res.push(i < data.length ? data[i] : 0);
    for (let i = 0; i < data.length; i++) {
      const coef = res[i];
      if (coef !== 0) {
        for (let j = 0; j < g.length; j++) res[i + j] = res[i + j] ^ QrCode.gfMul(g[j], coef);
      }
    }
    const out: number[] = [];
    for (let i = 0; i < n; i++) out.push(res[data.length + i]);
    return out;
  }

  private static maskBit(mask: number, x: number, y: number): boolean {
    switch (mask) {
      case 0: return (x + y) % 2 === 0;
      case 1: return y % 2 === 0;
      case 2: return x % 3 === 0;
      case 3: return (x + y) % 3 === 0;
      case 4: return (Math.floor(x / 3) + Math.floor(y / 2)) % 2 === 0;
      case 5: return (x * y) % 2 + (x * y) % 3 === 0;
      case 6: return ((x * y) % 2 + (x * y) % 3) % 2 === 0;
      default: return ((x + y) % 2 + (x * y) % 3) % 2 === 0;
    }
  }

  private static drawFormat(m: boolean[][], size: number, mask: number): void {
    const d = (0b01 << 3) | mask;
    let rem = d;
    for (let i = 0; i < 10; i++) rem = (rem << 1) ^ ((rem >> 9) * 0x537);
    const b = ((d << 10) | rem) ^ 0x5412;
    const bit = (i: number): boolean => ((b >> i) & 1) === 1;
    for (let i = 0; i < 6; i++) m[i][8] = bit(i);
    m[7][8] = bit(6);
    m[8][8] = bit(7);
    m[8][7] = bit(8);
    for (let i = 9; i < 15; i++) m[8][14 - i] = bit(i);
    for (let i = 0; i < 8; i++) m[8][size - 1 - i] = bit(i);
    for (let i = 8; i < 15; i++) m[size - 15 + i][8] = bit(i);
    m[size - 8][8] = true;
  }

  private static penalty(m: boolean[][], size: number): number {
    let p = 0;
    for (let y = 0; y < size; y++) {
      let run = 1;
      for (let x = 1; x < size; x++) {
        if (m[y][x] === m[y][x - 1]) {
          run++;
        } else {
          if (run >= 5) p += 3 + (run - 5);
          run = 1;
        }
      }
      if (run >= 5) p += 3 + (run - 5);
    }
    for (let x = 0; x < size; x++) {
      let run = 1;
      for (let y = 1; y < size; y++) {
        if (m[y][x] === m[y - 1][x]) {
          run++;
        } else {
          if (run >= 5) p += 3 + (run - 5);
          run = 1;
        }
      }
      if (run >= 5) p += 3 + (run - 5);
    }
    for (let y = 0; y < size - 1; y++) {
      for (let x = 0; x < size - 1; x++) {
        const c = m[y][x];
        if (m[y][x + 1] === c && m[y + 1][x] === c && m[y + 1][x + 1] === c) p += 3;
      }
    }
    const pat: boolean[] = [true, false, true, true, true, false, true, false, false, false, false];
    const pat2: boolean[] = [false, false, false, false, true, false, true, true, true, false, true];
    for (let y = 0; y < size; y++) {
      for (let x = 0; x < size - 10; x++) {
        let ok1 = true;
        let ok2 = true;
        for (let i = 0; i < 11; i++) {
          const v = m[y][x + i];
          if (v !== pat[i]) ok1 = false;
          if (v !== pat2[i]) ok2 = false;
        }
        if (ok1 || ok2) p += 40;
      }
    }
    for (let x = 0; x < size; x++) {
      for (let y = 0; y < size - 10; y++) {
        let ok1 = true;
        let ok2 = true;
        for (let i = 0; i < 11; i++) {
          const v = m[y + i][x];
          if (v !== pat[i]) ok1 = false;
          if (v !== pat2[i]) ok2 = false;
        }
        if (ok1 || ok2) p += 40;
      }
    }
    let dark = 0;
    for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) if (m[y][x]) dark++;
    const total = size * size;
    const k = Math.floor(Math.abs(dark * 20 - total * 10) / total);
    p += k * 10;
    return p;
  }

  private static utf8(s: string): number[] {
    const out: number[] = [];
    for (let i = 0; i < s.length; i++) {
      const c = s.charCodeAt(i);
      if (c < 0x80) {
        out.push(c);
      } else if (c < 0x800) {
        out.push(0xc0 | (c >> 6));
        out.push(0x80 | (c & 0x3f));
      } else if (c >= 0xd800 && c <= 0xdbff && i + 1 < s.length) {
        const c2 = s.charCodeAt(++i);
        const cp = 0x10000 + ((c - 0xd800) << 10) + (c2 - 0xdc00);
        out.push(0xf0 | (cp >> 18));
        out.push(0x80 | ((cp >> 12) & 0x3f));
        out.push(0x80 | ((cp >> 6) & 0x3f));
        out.push(0x80 | (cp & 0x3f));
      } else {
        out.push(0xe0 | (c >> 12));
        out.push(0x80 | ((c >> 6) & 0x3f));
        out.push(0x80 | (c & 0x3f));
      }
    }
    return out;
  }
}
