package io.replicamedia.replica.backend

import kmphttp.KmpHttpClient
import kmphttp.create
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlin.test.Test
import kotlin.test.assertEquals

class InnertubeSupplementTest {
    @Test
    fun parseMusicHubResponseReadsRichGridAndStationLockups() {
        val sample = Json.parseToJsonElement(
            """
            {
              "contents": {
                "twoColumnBrowseResultsRenderer": {
                  "tabs": [
                    {
                      "tabRenderer": {
                        "selected": true,
                        "content": {
                          "sectionListRenderer": { "contents": [] },
                          "richGridRenderer": {
                            "contents": [
                              {
                                "richSectionRenderer": {
                                  "content": {
                                    "richShelfRenderer": {
                                      "title": { "simpleText": "JP Top" },
                                      "contents": [
                                        {
                                          "richItemRenderer": {
                                            "content": {
                                              "lockupViewModel": {
                                                "contentId": "RDCLAK5uy_test_station",
                                                "contentType": "LOCKUP_CONTENT_TYPE_STATION",
                                                "contentImage": {
                                                  "collectionThumbnailViewModel": {
                                                    "primaryThumbnail": {
                                                      "thumbnailViewModel": {
                                                        "image": {
                                                          "sources": [
                                                            { "url": "https://i.ytimg.com/s.jpg", "width": 640, "height": 640 }
                                                          ]
                                                        }
                                                      }
                                                    }
                                                  }
                                                },
                                                "metadata": {
                                                  "lockupMetadataViewModel": {
                                                    "title": { "content": "Hits of 2026" },
                                                    "metadata": {
                                                      "contentMetadataViewModel": {
                                                        "metadataRows": [
                                                          {
                                                            "metadataParts": [
                                                              { "text": { "content": "YouTube Music" } }
                                                            ]
                                                          }
                                                        ]
                                                      }
                                                    }
                                                  }
                                                }
                                              }
                                            }
                                          }
                                        }
                                      ]
                                    }
                                  }
                                }
                              }
                            ]
                          }
                        }
                      }
                    }
                  ]
                }
              }
            }
            """.trimIndent(),
        ).jsonObject

        val supplement = InnertubeSupplement(KmpHttpClient.create {}) { "" }
        val result = supplement.parseMusicHubResponse(sample)
        val sections = result["sections"]!!.jsonArray
        assertEquals(1, sections.size)
        val section = sections[0].jsonObject
        assertEquals("JP Top", section["title"]!!.jsonPrimitive.content)
        val items = section["items"]!!.jsonArray
        assertEquals(1, items.size)
        val item = items[0].jsonObject
        assertEquals("playlist", item["kind"]!!.jsonPrimitive.content)
        assertEquals("RDCLAK5uy_test_station", item["id"]!!.jsonPrimitive.content)
        assertEquals("Hits of 2026", item["title"]!!.jsonPrimitive.content)
        assertEquals("/playlist?list=RDCLAK5uy_test_station", item["url"]!!.jsonPrimitive.content)
    }

    @Test
    fun extractAssignedJsonObjectHandlesBracesInsideStrings() {
        val supplement = InnertubeSupplement(KmpHttpClient.create {}) { "" }
        val html = """<script>var ytInitialData = {"title":"a } ; { \"b\"","contents":{"richGridRenderer":{"contents":[{"richItemRenderer":{"content":{"videoRenderer":{"videoId":"dQw4w9WgXcQ","title":{"runs":[{"text":"Fresh Video"}]},"ownerText":{"runs":[{"text":"Channel X"}]}}}}}]}}};</script>"""
        val extracted = supplement.extractAssignedJsonObject(html, "ytInitialData")
        val root = Json.parseToJsonElement(extracted!!).jsonObject
        val parsed = supplement.parseHomeFeedRoot(root)
        val tracks = parsed["tracks"]!!.jsonArray
        assertEquals(1, tracks.size)
        assertEquals("dQw4w9WgXcQ", tracks[0].jsonObject["video_id"]?.jsonPrimitive?.content)
        assertEquals("Fresh Video", tracks[0].jsonObject["title"]?.jsonPrimitive?.content)
    }
}
