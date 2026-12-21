package com.yuyin.reverb.ui

import kotlin.math.abs

private const val ANGLE_TOLERANCE = 0.25f

/**
 * 抽屉的锁轴判定,不依赖 Compose 的指针调度。
 * [touchSlop] 是 Android 的 `ViewConfiguration.touchSlop`。
 *
 * 只观察位移,不消费事件;横向先越过 touchSlop,再确认右滑占主导。
 * 起手时纵向已占主导、横向左移或回撤半条 slop 就彻底放弃本指手势。
 * 状态由调用方在每个手势开始时 [start]。
 */
object DrawerDragDetector {
    private class State(
        val originX: Float,
        val originY: Float,
        val touchSlop: Float,
        val horizontalPeak: Float,
        val rejected: Boolean,
    )

    private val state = ThreadLocal<State>()

    fun start(x: Float, y: Float, touchSlop: Float) {
        val invalid = (touchSlop <= 0f) or (touchSlop > 3.4e38f)
        state.set(State(x, y, touchSlop, horizontalPeak = 0f, rejected = invalid))
    }

    fun finish() {
        val current = state.get() ?: return
        state.set(State(current.originX, current.originY, current.touchSlop, current.horizontalPeak, rejected = true))
    }

    fun isRejected(): Boolean = state.get()?.rejected ?: true

    /** 仅观察轴向位移;子项已消费的越阈事件不会触发确认。 */
    fun observe(x: Float, y: Float, consumed: Boolean) {
        val current = state.get() ?: return
        if (current.rejected || !x.isFinite() || !y.isFinite()) {
            state.set(State(current.originX, current.originY, current.touchSlop, current.horizontalPeak, rejected = true))
            return
        }
        val dx = x - current.originX
        val dy = y - current.originY
        val peak = maxOf(current.horizontalPeak, dx)
        val valid = isUsableSlop(current.touchSlop)
        val pulledBack = peak - dx >= 0.5f * current.touchSlop
        val tooSteep = abs(dy) > ANGLE_TOLERANCE * dx
        val claimed = consumed && dx > current.touchSlop
        val rejected = !valid || dx <= 0f || pulledBack || tooSteep || claimed
        state.set(State(current.originX, current.originY, current.touchSlop, peak, rejected = rejected))
    }
}

private fun isUsableSlop(touchSlop: Float): Boolean = touchSlop > 0f && touchSlop < Float.POSITIVE_INFINITY

/// 已开始拖动后,只续接向右或基本保持横向的帧;明显上滑或向左回拖就交还子项。
internal fun drawerAxisActive(previousX: Float, x: Float, y: Float, touchSlop: Float): Boolean {
    return when {
        x > previousX -> true
        x < (previousX - touchSlop) -> false
        y > touchSlop -> false
        (-y) > touchSlop -> false
        else -> true
    }
}
