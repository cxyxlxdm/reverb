package com.yuyin.reverb.ui

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * 抽屉手势与上滑列表的回归:起手时只看 dx 会把带偏移的上滑当右滑。
 * 回归不仅验证防误触,也验证正常右滑仍在原来的触摸阈值生效。
 *
 * 1.1.8.1 另外踩过两个坑,这里都留了回归:
 * - 越过 slop 之前就按角度逐帧拒绝,手指起手几像素的抖动会把整次手势判死;
 * - 状态只有「未拒绝 / 已拒绝」,调用方等不到「已确认」的出口,拖动分支成了死代码。
 */
class DrawerDragDetectorTest {
    private val slop = 24f
    private val originX = 120f
    private val originY = 700f

    private fun path(vararg points: Float): Boolean {
        DrawerDragDetector.start(originX, originY, slop)
        points.toList().chunked(2).forEach { (x, y) ->
            DrawerDragDetector.observe(originX + x, originY + y)
        }
        val accepted = DrawerDragDetector.isAccepted()
        DrawerDragDetector.finish()
        return accepted
    }

    @Test
    fun upwardSwipeWithSmallRightDriftDoesNotOpenDrawer() {
        assertFalse(path(7f, -2f, 15f, -12f, 25f, -40f, 40f, -180f))
    }

    @Test
    fun rightJitterDuringLongUpSwipeNeverTurnsIntoDrawer() {
        assertFalse(path(13f, -1f, 26f, -6f, 30f, -30f, 24f, -120f))
    }

    @Test
    fun upwardDiagonalSwipeDoesNotOpenEvenAfterLockingTheAxis() {
        assertFalse(path(26f, -2f, 35f, -100f))
    }

    @Test
    fun plainRightSwipeOpensAtTheSameSlop() {
        DrawerDragDetector.start(originX, originY, slop)
        DrawerDragDetector.observe(originX + 23f, originY + 1f)
        assertFalse(DrawerDragDetector.isRejected())
        assertFalse(DrawerDragDetector.isAccepted())
        DrawerDragDetector.observe(originX + 25f, originY + 1f)
        assertTrue(DrawerDragDetector.isAccepted())
        assertFalse(DrawerDragDetector.isRejected())
    }

    @Test
    fun slightDiagonalRightSwipeOpens() {
        assertTrue(path(32f, 8f))
    }

    @Test
    fun tinyJitterBeforeSlopDoesNotKillTheGesture() {
        DrawerDragDetector.start(originX, originY, slop)
        DrawerDragDetector.observe(originX + 3f, originY + 2f)
        assertFalse(DrawerDragDetector.isRejected())
        DrawerDragDetector.observe(originX + 12f, originY + 5f)
        assertFalse(DrawerDragDetector.isRejected())
        assertFalse(DrawerDragDetector.isAccepted())
        DrawerDragDetector.observe(originX + 30f, originY + 6f)
        assertTrue(DrawerDragDetector.isAccepted())
        assertFalse(DrawerDragDetector.isRejected())
    }

    @Test
    fun leftwardJitterBeforeSlopDoesNotKillTheGesture() {
        DrawerDragDetector.start(originX, originY, slop)
        DrawerDragDetector.observe(originX - 5f, originY)
        assertFalse(DrawerDragDetector.isRejected())
        DrawerDragDetector.observe(originX + 26f, originY)
        assertTrue(DrawerDragDetector.isAccepted())
    }

    @Test
    fun verticalSwipeIsRejectedAsSoonAsItCrossesSlop() {
        DrawerDragDetector.start(originX, originY, slop)
        DrawerDragDetector.observe(originX + 5f, originY - 30f)
        assertTrue(DrawerDragDetector.isRejected())
    }

    @Test
    fun acceptedDrawerReleasesWhenTheGestureTurnsVertical() {
        DrawerDragDetector.start(originX, originY, slop)
        DrawerDragDetector.observe(originX + 30f, originY + 2f)
        assertTrue(DrawerDragDetector.isAccepted())
        DrawerDragDetector.observe(originX + 32f, originY + 40f)
        assertTrue(DrawerDragDetector.isRejected())
    }

    @Test
    fun leftSwipeDoesNotOpenDrawer() {
        assertFalse(path(-10f, 0f, -35f, 0f, -160f, 0f))
    }

    @Test
    fun reversingDirectionReleasesAnAlreadyOpeningDrawer() {
        DrawerDragDetector.start(originX, originY, slop)
        DrawerDragDetector.observe(originX + 30f, originY)
        assertTrue(DrawerDragDetector.isAccepted())
        DrawerDragDetector.observe(originX + 10f, originY)
        assertTrue(DrawerDragDetector.isRejected())
    }

    @Test
    fun finishedGestureCannotBeRestartedByAdditionalEvents() {
        DrawerDragDetector.start(originX, originY, slop)
        DrawerDragDetector.observe(originX + 40f, originY)
        DrawerDragDetector.finish()
        assertTrue(DrawerDragDetector.isRejected())
        assertFalse(DrawerDragDetector.isAccepted())
    }

    @Test
    fun anotherGestureCanStartAfterThePreviousOneFinishes() {
        assertFalse(path(26f, -2f, 35f, -100f))
        assertTrue(path(30f, 0f))
    }

    @Test
    fun reversalWithinHalfSlopDoesNotReopenARejectedGesture() {
        assertTrue(path(25f, 0f, 18f, 0f, 30f, 0f, 50f, 0f))
    }

    @Test
    fun badOrMissingTouchConfigurationNeverConfirmsAGesture() {
        val badSlops = floatArrayOf(0f, -1f, Float.NaN, Float.POSITIVE_INFINITY, Float.NEGATIVE_INFINITY)
        badSlops.forEach { badSlop ->
            DrawerDragDetector.start(originX, originY, badSlop)
            DrawerDragDetector.observe(originX + 100f, originY)
            assertTrue(DrawerDragDetector.isRejected())
            assertFalse(DrawerDragDetector.isAccepted())
        }
        DrawerDragDetector.finish()
        assertTrue(DrawerDragDetector.isRejected())
        assertTrue(DrawerDragDetector.isRejected())

        DrawerDragDetector.start(originX, originY, slop)
        DrawerDragDetector.observe(originX + Float.NaN, originY)
        assertTrue(DrawerDragDetector.isRejected())
    }
}
