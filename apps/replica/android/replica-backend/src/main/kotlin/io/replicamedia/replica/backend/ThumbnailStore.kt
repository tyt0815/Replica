package io.replicamedia.replica.backend

import java.io.File
import java.security.MessageDigest
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

internal class ThumbnailStore(
    private val cacheDir: File,
    private val maxBytes: Long = 60L * 1024 * 1024,
    private val maxFiles: Int = 400,
) {
    private val locks = Array(32) { Mutex() }
    private val pruning = Mutex()
    private val writes = java.util.concurrent.atomic.AtomicInteger()
    private val directory = File(cacheDir, "thumbnails")

    suspend fun get(
        url: String,
        cacheKey: String?,
        download: suspend (File) -> Unit,
    ): File {
        val key = cacheKey?.takeIf { it.matches(Regex("[A-Za-z0-9_-]+")) }
            ?: MessageDigest.getInstance("SHA-256").digest(url.toByteArray())
                .joinToString("") { "%02x".format(it) }
        return locks[(key.hashCode() and Int.MAX_VALUE) % locks.size].withLock {
            directory.mkdirs()
            val target = File(directory, "$key.jpg")
            if (target.isFile && target.length() >= 1500) return@withLock target
            val temporary = File.createTempFile("thumb-$key-", ".part", directory)
            try {
                download(temporary)
                check(temporary.length() >= 1500) { "썸네일 응답이 너무 작습니다." }
                if (target.exists()) target.delete()
                check(temporary.renameTo(target)) { "썸네일 저장에 실패했습니다." }
                if (writes.incrementAndGet() >= 40) {
                    writes.set(0)
                    trim(target)
                }
                target
            } finally {
                temporary.delete()
            }
        }
    }

    suspend fun trim(protected: File? = null) = pruning.withLock {
        val files = directory.listFiles()?.filter { it.isFile && it.extension == "jpg" }.orEmpty()
        var bytes = files.sumOf { it.length() }
        var count = files.size
        if (bytes > maxBytes || count > maxFiles) {
            for (file in files.sortedBy { it.lastModified() }) {
                if (bytes <= maxBytes * 3 / 4 && count <= maxFiles * 3 / 4) break
                if (file == protected) continue
                val size = file.length()
                if (file.delete()) {
                    bytes -= size
                    count--
                }
            }
        }
        val cutoff = System.currentTimeMillis() - 24L * 60 * 60 * 1000
        directory.listFiles()?.filter { it.isFile && it.extension == "part" && it.lastModified() < cutoff }
            ?.forEach { it.delete() }
        File(cacheDir, "thumbs").listFiles()?.filter { it.isFile && it.extension in setOf("img", "part") }
            ?.forEach { it.delete() }
    }
}
