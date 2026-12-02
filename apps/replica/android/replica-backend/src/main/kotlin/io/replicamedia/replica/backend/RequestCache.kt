package io.replicamedia.replica.backend

import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

internal class RequestCache<K : Any, V : Any>(
    private val capacity: Int = 256,
    private val ttlMillis: Long = 300_000,
    private val clock: () -> Long = System::currentTimeMillis,
) {
    private data class Entry<V>(val value: V, val expires: Long)
    private val entries = LinkedHashMap<K, Entry<V>>(16, 0.75f, true)
    private val locks = Array(32) { Mutex() }
    private var generation = 0L

    suspend fun get(key: K, load: suspend () -> V): V =
        locks[(key.hashCode() and Int.MAX_VALUE) % locks.size].withLock {
            val version = synchronized(entries) {
                val cached = entries[key]
                if (cached != null && cached.expires > clock()) return@withLock cached.value
                generation
            }
            val value = load()
            synchronized(entries) {
                if (version == generation) {
                    entries[key] = Entry(value, clock() + ttlMillis)
                    while (entries.size > capacity) entries.remove(entries.keys.first())
                }
            }
            value
        }

    fun clear() = synchronized(entries) {
        generation++
        entries.clear()
    }
}
