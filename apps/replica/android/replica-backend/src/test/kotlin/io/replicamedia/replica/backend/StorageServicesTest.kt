package io.replicamedia.replica.backend

import java.io.File
import java.nio.file.Files
import java.util.concurrent.atomic.AtomicInteger
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.delay
import kotlinx.coroutines.runBlocking
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

class StorageServicesTest {
    @Test
    fun unavailableHighResolutionThumbnailDoesNotPoisonTheFallbackKey() = runBlocking {
        val directory = Files.createTempDirectory("replica-thumbnail-fallback").toFile()
        try {
            val store = ThumbnailStore(directory)
            var rejected = false
            try {
                store.get("https://example.com/maxres.jpg", "same_sqhd") {
                    it.writeBytes(ByteArray(1000))
                }
            } catch (_: IllegalStateException) {
                rejected = true
            }
            assertTrue(rejected)
            val fallback = store.get("https://example.com/hq720.jpg", "same_sqhd") {
                it.writeBytes(ByteArray(1600))
            }
            assertEquals(1600L, fallback.length())
            assertEquals(1, File(directory, "thumbnails").listFiles()!!.size)
        } finally {
            directory.deleteRecursively()
        }
    }

    @Test
    fun thumbnailRequestsShareOneFileAndPruneTheSameDirectory() = runBlocking {
        val directory = Files.createTempDirectory("replica-thumbnails").toFile()
        try {
            val store = ThumbnailStore(directory, maxFiles = 2)
            val downloads = AtomicInteger()
            val results = (1..8).map {
                async {
                    store.get("https://example.com/image", "fixture_sqsd") { target ->
                        downloads.incrementAndGet()
                        delay(10)
                        target.writeBytes(ByteArray(1600) { 1 })
                    }
                }
            }.awaitAll()
            assertEquals(1, downloads.get())
            assertEquals(1, results.map { it.absolutePath }.distinct().size)
            assertEquals("thumbnails", results.first().parentFile.name)
            for (key in listOf("second", "third")) {
                store.get("https://example.com/$key", key) { it.writeBytes(ByteArray(1600)) }
            }
            store.trim()
            assertTrue(File(directory, "thumbnails").listFiles()!!.size <= 2)
            assertFalse(File(directory, "thumbs").exists())
        } finally {
            directory.deleteRecursively()
        }
    }

    @Test
    fun catalogUpdatesIncrementallyAndReconcilesExternalChanges() {
        val directory = Files.createTempDirectory("replica-catalog").toFile()
        try {
            val audio = File(directory, "song.opus").apply { writeText("audio") }
            val catalog = DownloadCatalog(directory)
            val record = JsonObject(mapOf("video_id" to JsonPrimitive("one"), "file_path" to JsonPrimitive(audio.path)))
            catalog.put("one", record)
            assertEquals(JsonArray(listOf(record)), catalog.list())
            audio.delete()
            assertEquals(1, catalog.list().size)
            assertTrue(catalog.list(reconcile = true).isEmpty())
            audio.writeText("audio")
            catalog.put("one", record)
            catalog.remove("one")
            assertFalse(audio.exists())
            assertTrue(catalog.list().isEmpty())
            assertFalse(File(directory, ".meta/one.json").exists())
        } finally {
            directory.deleteRecursively()
        }
    }

    @Test
    fun requestCacheSharesLoadsExpiresAndRespectsCapacity() = runBlocking {
        var now = 0L
        val cache = RequestCache<String, String>(capacity = 2, ttlMillis = 100, clock = { now })
        val loads = AtomicInteger()
        suspend fun read(key: String) = cache.get(key) { delay(10); loads.incrementAndGet(); key }
        (1..8).map { async { read("a") } }.awaitAll()
        assertEquals(1, loads.get())
        read("b")
        read("c")
        read("a")
        assertEquals(4, loads.get())
        now = 101
        read("a")
        assertEquals(5, loads.get())
        cache.clear()
        read("a")
        assertEquals(6, loads.get())
    }
}
