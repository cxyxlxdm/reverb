package com.yuyin.reverb.ui

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * 抽屉手势与上滑列表的回归:起手时只看 dx 会把带偏移的上滑当右滑。
 * 回归不仅验证防误触,也验证正常右滑仍在原来的触摸阈值生效。
 */
class DrawerDragDetectorTest {
    private val slop = 24f
    private val originX = 120f
    private val originY = 700f

    private fun path(vararg points: Float): Boolean {
        DrawerDragDetector.start(originX, originY, slop)
        points.toList().chunked(2).forEach { (x, y) ->
            DrawerDragDetector.observe(originX + x, originY + y, consumed = false)
        }
        val accepted = !DrawerDragDetector.isRejected()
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
        DrawerDragDetector.observe(originX + 23f, originY + 1f, consumed = false)
        assertFalse(DrawerDragDetector.isRejected())
        assertTrue(path(24f, 1f))
    }

    @Test
    fun slightDiagonalRightSwipeOpens() {
        assertTrue(path(32f, 8f))
    }

    @Test
    fun leftSwipeDoesNotOpenDrawer() {
        assertFalse(path(-10f, 0f, -35f, 0f, -160f, 0f))
    }

    @Test
    fun reversingDirectionReleasesAnAlreadyOpeningDrawer() {
        DrawerDragDetector.start(originX, originY, slop)
        DrawerDragDetector.observe(originX + 30f, originY, consumed = false)
        assertFalse(DrawerDragDetector.isRejected())
        DrawerDragDetector.observe(originX + 10f, originY, consumed = false)
        assertTrue(DrawerDragDetector.isRejected())
    }

    @Test
    fun finishedGestureCannotBeRestartedByAdditionalEvents() {
        DrawerDragDetector.start(originX, originY, slop)
        DrawerDragDetector.observe(originX + 40f, originY, consumed = false)
        DrawerDragDetector.finish()
        assertTrue(DrawerDragDetector.isRejected())
    }

    @Test
    fun anotherGestureCanStartAfterThePreviousOneFinishes() {
        assertFalse(path(26f, -2f, 35f, -100f))
        assertTrue(path(30f, 0f))
    }

    @Test
    fun childConsumptionOnceOverSlopPreventsTheDrawerFromTakingTheGesture() {
        DrawerDragDetector.start(originX, originY, slop)
        DrawerDragDetector.observe(originX + 15f, originY, consumed = true)
        assertFalse(DrawerDragDetector.isRejected())
        DrawerDragDetector.observe(originX + 30f, originY, consumed = true)
        assertTrue(DrawerDragDetector.isRejected())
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
            DrawerDragDetector.observe(originX + 100f, originY, consumed = false)
            assertTrue(DrawerDragDetector.isRejected())
        }
        DrawerDragDetector.finish()
        assertTrue(DrawerDragDetector.isRejected())
        assertTrue(DrawerDragDetector.isRejected())

        DrawerDragDetector.start(originX, originY, slop)
        DrawerDragDetector.observe(originX + Float.NaN, originY, consumed = false)
        assertTrue(DrawerDragDetector.isRejected())
    }

    @Test
    fun continuedDragKeepsGoingOnAnUpwardTurnButStopsWhenDraggingBackLeft() {
        assertTrue(drawerAxisActive(140f, 152f, 300f, slop))
        assertTrue(drawerAxisActive(140f, 152f, 180f, slop))
        assertFalse(drawerAxisActive(140f, 140f, 260f, slop))
        assertFalse(drawerAxisActive(140f, 115f, 300f, slop))
        assertFalse(drawerAxisActive(140f, 132f, 200f, slop))
    }
}
