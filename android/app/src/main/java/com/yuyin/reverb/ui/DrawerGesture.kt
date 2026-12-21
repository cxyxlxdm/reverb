package com.yuyin.reverb.ui

import kotlin.math.abs

// 横向判定允许的纵向偏移比例: |dy| <= 0.5 * dx(约 26.5°)。
// 1.1.8.1 用 0.25 且在越过 slop 之前就逐帧判,手指起手几像素的纵向抖动就会把整次手势判死。
private const val ANGLE_TOLERANCE = 0.5f

/**
 * 抽屉的锁轴判定,不依赖 Compose 的指针调度。
 * [touchSlop] 是 Android 的 `ViewConfiguration.touchSlop`。
 *
 * 状态机 Pending → Accepted / Rejected:
 * - 越过 touchSlop 之前只累积位移,不因几像素的抖动拒绝;
 * - 横向越过 slop 且纵向仍在容差内 → Accepted;
 * - 纵向先越过 slop、横向越 slop 时角度过陡、向左滑或回撤半条 slop → Rejected;
 * - Accepted 后若明显转成纵向或向左回拖,同样退回 Rejected,把这次手势交还列表。
 *
 * 状态由调用方在每个手势开始时 [start],结束时 [finish]。
 */
object DrawerDragDetector {
    private class State(
        val originX: Float,
        val originY: Float,
        val touchSlop: Float,
        val horizontalPeak: Float,
        val accepted: Boolean,
        val rejected: Boolean,
    )

    private val state = ThreadLocal<State>()

    fun start(x: Float, y: Float, touchSlop: Float) {
        val invalid = !isUsableSlop(touchSlop) || !x.isFinite() || !y.isFinite()
        state.set(State(x, y, touchSlop, horizontalPeak = 0f, accepted = false, rejected = invalid))
    }

    fun finish() {
        val current = state.get() ?: return
        state.set(State(current.originX, current.originY, current.touchSlop, current.horizontalPeak, current.accepted, rejected = true))
    }

    fun isRejected(): Boolean = state.get()?.rejected ?: true

    /** 横向位移已越过 slop,且尚未被判为纵向滚动或回拖。 */
    fun isAccepted(): Boolean = state.get()?.let { it.accepted && !it.rejected } ?: false

    fun observe(x: Float, y: Float) {
        val current = state.get() ?: return
        if (current.rejected) return
        if (!x.isFinite() || !y.isFinite()) {
            state.set(State(current.originX, current.originY, current.touchSlop, current.horizontalPeak, current.accepted, rejected = true))
            return
        }
        val dx = x - current.originX
        val dy = y - current.originY
        val peak = maxOf(current.horizontalPeak, dx)
        val slop = current.touchSlop
        val pulledBack = peak - dx >= 0.5f * slop
        val leftSwipe = -dx > slop

        val accepted: Boolean
        val rejected: Boolean
        if (current.accepted) {
            // 已经挂上抽屉后,只有明显转成纵向或向左回拖才交还手势。
            rejected = pulledBack || leftSwipe || abs(dy) > ANGLE_TOLERANCE * dx
            accepted = !rejected
        } else {
            when {
                pulledBack || leftSwipe -> {
                    rejected = true
                    accepted = false
                }
                dx > slop -> {
                    rejected = abs(dy) > ANGLE_TOLERANCE * dx
                    accepted = !rejected
                }
                // 纵向先越过 slop:这次是列表滚动,不是抽屉。
                abs(dy) > slop -> {
                    rejected = true
                    accepted = false
                }
                else -> {
                    rejected = false
                    accepted = false
                }
            }
        }
        state.set(State(current.originX, current.originY, slop, peak, accepted, rejected))
    }
}

private fun isUsableSlop(touchSlop: Float): Boolean = touchSlop > 0f && touchSlop < Float.POSITIVE_INFINITY
