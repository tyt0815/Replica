package io.replicamedia.replica.backend

import java.io.File
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

internal class DownloadCatalog(private val storageDir: File) {
    private val metaDir = File(storageDir, ".meta")
    private val json = Json { ignoreUnknownKeys = true }
    private val records = linkedMapOf<String, JsonObject>()
    private val stamps = mutableMapOf<String, Pair<Long, Long>>()
    private var initialized = false

    @Synchronized
    fun list(reconcile: Boolean = false): JsonArray {
        if (!initialized || reconcile) scan()
        return JsonArray(records.values.sortedByDescending {
            it["downloaded_at_ms"]?.jsonPrimitive?.content?.toLongOrNull() ?: 0L
        })
    }

    @Synchronized
    fun put(id: String, record: JsonObject) {
        if (!initialized) scan()
        metaDir.mkdirs()
        val target = File(metaDir, "$id.json")
        val temporary = File.createTempFile("$id-", ".json.part", metaDir)
        try {
            temporary.writeText(record.toString(), Charsets.UTF_8)
            java.nio.file.Files.move(temporary.toPath(), target.toPath(),
                java.nio.file.StandardCopyOption.REPLACE_EXISTING)
            records[id] = record
            stamps[id] = target.length() to target.lastModified()
        } finally {
            temporary.delete()
        }
    }

    @Synchronized
    fun remove(id: String) {
        if (!initialized) scan()
        val record = records[id]
        val path = record?.get("file_path")?.jsonPrimitive?.content
        if (!path.isNullOrEmpty()) {
            val audio = File(path)
            check(!audio.exists() || audio.delete()) { "음원 파일을 삭제하지 못했습니다." }
        }
        val metadata = File(metaDir, "$id.json")
        check(!metadata.exists() || metadata.delete()) { "음원 정보를 삭제하지 못했습니다." }
        records.remove(id)
        stamps.remove(id)
    }

    private fun scan() {
        File(metaDir, "thumbs").listFiles()?.filter {
            it.isFile && it.extension in setOf("img", "part")
        }?.forEach { it.delete() }
        val present = mutableSetOf<String>()
        for (file in metaDir.listFiles { f -> f.isFile && f.extension == "json" }.orEmpty()) {
            val id = file.nameWithoutExtension
            present.add(id)
            val stamp = file.length() to file.lastModified()
            val record = if (stamps[id] == stamp) records[id] else
                runCatching { json.parseToJsonElement(file.readText(Charsets.UTF_8)).jsonObject }.getOrNull()
            val audio = record?.get("file_path")?.jsonPrimitive?.content?.let(::File)
            if (record != null && audio?.isFile == true) {
                val artwork = File(metaDir, "$id.jpg")
                records[id] = if (artwork.isFile && !record.containsKey("cover_path"))
                    JsonObject(record + ("cover_path" to JsonPrimitive(artwork.absolutePath))) else record
                stamps[id] = stamp
            } else {
                records.remove(id)
                stamps.remove(id)
            }
        }
        records.keys.retainAll(present)
        stamps.keys.retainAll(present)
        initialized = true
    }
}
