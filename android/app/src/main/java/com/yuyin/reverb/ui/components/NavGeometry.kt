package com.yuyin.reverb.ui.components

/** 优先保留 304dp 栏宽，空间不足时先缩小两侧外距。 */
internal fun navMargin(widthDp: Int): Int = ((widthDp - 304) / 2).coerceIn(0, 12)

/** 触摸、拖动落点与图标使用同样的内边界。两端额外的留白归最近的按钮。 */
internal fun navIndex(x: Float, width: Float, inset: Float, count: Int): Int {
    val band = width - 2 * inset
    if (band <= 0 || count <= 1) return 0
    return ((x - inset) * count / band).toInt().coerceIn(0, count - 1)
}
