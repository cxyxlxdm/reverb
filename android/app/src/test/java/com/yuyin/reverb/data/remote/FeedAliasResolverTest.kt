package com.yuyin.reverb.data.remote

import kotlinx.coroutines.runBlocking
import okhttp3.Interceptor
import okhttp3.OkHttpClient
import okhttp3.Protocol
import okhttp3.Response
import okhttp3.ResponseBody.Companion.toResponseBody
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.concurrent.atomic.AtomicInteger

/** H320:小宇宙源自动换址的识别、白名单、缓存与请求边界。 */
class FeedAliasResolverTest {

    private fun clientReturning(json: String, hits: AtomicInteger = AtomicInteger()): Pair<OkHttpClient, AtomicInteger> {
        val client = OkHttpClient.Builder().addInterceptor(Interceptor { chain ->
            hits.incrementAndGet()
            assertEquals("cgi.getpodcast.xyz", chain.request().url.host)
            assertEquals("https://getpodcast.xyz/", chain.request().header("Referer"))
            assertTrue(chain.request().header("User-Agent")!!.contains("Mozilla/5.0"))
            assertTrue(chain.request().url.queryParameter("url")!!.contains("feed.xyzfm.space"))
            Response.Builder()
                .request(chain.request())
                .protocol(Protocol.HTTP_1_1)
                .code(200)
                .message("OK")
                .body(json.toResponseBody())
                .build()
        }).build()
        return client to hits
    }

    @Test
    fun `只识别小宇宙源`() {
        assertTrue(FeedAliasResolver.isXyzFeed("https://feed.xyzfm.space/q88r8mmm6v8q"))
        assertTrue(FeedAliasResolver.isXyzFeed("http://feed.xyzfm.space/tewruhycd3hp"))
        assertFalse(FeedAliasResolver.isXyzFeed("https://feed.xyzfm.space/"))
        assertFalse(FeedAliasResolver.isXyzFeed("https://rssgen.podwise.ai/rss/xyz/abc"))
        assertFalse(FeedAliasResolver.isXyzFeed("https://feed.example.com/q88r8mmm6v8q"))
    }

    @Test
    fun `换址目标必须在白名单内`() {
        assertTrue(FeedAliasResolver.isAllowedTarget("https://rssgen.podwise.ai/rss/xyz/q88r8mmm6v8q"))
        assertFalse(FeedAliasResolver.isAllowedTarget("http://rssgen.podwise.ai/rss/xyz/q88r8mmm6v8q"))
        assertFalse(FeedAliasResolver.isAllowedTarget("https://rssgen.podwise.ai/other/q88r8mmm6v8q"))
        assertFalse(FeedAliasResolver.isAllowedTarget("https://evil.example/rss/xyz/q88r8mmm6v8q"))
    }

    @Test
    fun `成功换址后同一地址只请求一次`() = runBlocking {
        val rss = "https://rssgen.podwise.ai/rss/xyz/q88r8mmm6v8q"
        val (client, hits) = clientReturning("""{"code":0,"rss":"$rss"}""")
        val resolver = FeedAliasResolver(client)
        val feed = "https://feed.xyzfm.space/q88r8mmm6v8q"
        assertEquals(rss, resolver.resolve(feed))
        assertEquals(rss, resolver.resolve(feed))
        assertEquals(1, hits.get())
    }

    @Test
    fun `失败码与越界目标不进候选链`() = runBlocking {
        val (badCode, _) = clientReturning("""{"code":1,"rss":"https://rssgen.podwise.ai/rss/xyz/a"}""")
        assertNull(FeedAliasResolver(badCode).resolve("https://feed.xyzfm.space/a"))

        val (badTarget, _) = clientReturning("""{"code":0,"rss":"https://evil.example/rss/xyz/a"}""")
        assertNull(FeedAliasResolver(badTarget).resolve("https://feed.xyzfm.space/a"))
    }

    @Test
    fun `非小宇宙源不发解析请求`() = runBlocking {
        val (client, hits) = clientReturning("""{"code":0,"rss":"https://rssgen.podwise.ai/rss/xyz/a"}""")
        assertNull(FeedAliasResolver(client).resolve("https://www.ximalaya.com/album/12817863.xml"))
        assertEquals(0, hits.get())
    }
}
