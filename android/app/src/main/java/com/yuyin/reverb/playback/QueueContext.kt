package com.yuyin.reverb.playback

import com.yuyin.reverb.data.model.Episode

/** 手动点播插在来源列表的当前项后面。已经排在来源里的同一集只播一次。 */
internal data class QueueContext(
    val episodes: List<Episode>,
    val index: Int,
    val shuffle: List<Int> = emptyList(),
    val cursor: Int = -1
) {
    fun inserting(episode: Episode): QueueContext {
        val before = episodes.take(index + 1).filterNot { it.id == episode.id }
        val after = episodes.drop(index + 1).filterNot { it.id == episode.id }
        val list = before + episode + after
        if (shuffle.isEmpty()) return QueueContext(list, before.size)
        // 保留未播部分的洗牌顺序，不把已播项重新混进来。
        val indices = list.indices.associateBy { list[it].id }
        val order = QueueContext(shuffle.mapNotNull(episodes::getOrNull), cursor).inserting(episode)
        return QueueContext(list, before.size, order.episodes.map { indices.getValue(it.id) }, order.index)
    }

    /** 从手动队列之后开始预告。随机模式只用返回值判断是否还有内容。 */
    fun following(manual: List<Episode>): Episode? {
        val reserved = manual.mapTo(HashSet()) { it.id }
        val rest = if (shuffle.isEmpty()) episodes.asSequence().drop(index + 1)
        else shuffle.asSequence().drop(cursor + 1).mapNotNull(episodes::getOrNull)
        return rest.firstOrNull { it.id !in reserved }
    }
}

data class QueueContinuation(val source: String, val mode: PlayMode, val title: String?)

/** 撤销时优先插回原后继之前，期间发生跳集或重排时避免覆盖其它操作。 */
internal data class QueueRemoval(val episode: Episode, val index: Int, val following: String?) {
    fun restore(queue: List<Episode>): List<Episode> {
        if (queue.any { it.id == episode.id }) return queue
        val next = queue.indexOfFirst { it.id == following }
        val position = if (next >= 0) next else index.coerceIn(0, queue.size)
        return queue.toMutableList().apply { add(position, episode) }
    }
}
