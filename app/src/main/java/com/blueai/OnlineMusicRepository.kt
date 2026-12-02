package com.blueai

import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URLEncoder
import java.net.URL

data class OnlineTrack(val identifier: String, val title: String, val creator: String, val streamUrl: String)

object OnlineMusicRepository {
 fun search(query: String): List<OnlineTrack> {
  val q = if (query.isBlank()) "mediatype:audio" else "mediatype:audio AND (${query.trim()})"
  val encoded = URLEncoder.encode(q, "UTF-8")
  val searchUrl = URL("https://archive.org/advancedsearch.php?q=$encoded&fl[]=identifier&fl[]=title&fl[]=creator&rows=15&page=1&output=json")
  val connection = (searchUrl.openConnection() as HttpURLConnection).apply { connectTimeout = 10000; readTimeout = 15000; setRequestProperty("User-Agent", "BlueTune-Android/3.1") }
  val response = connection.inputStream.bufferedReader().use { it.readText() }
  connection.disconnect()
  val docs = JSONObject(response).getJSONObject("response").getJSONArray("docs")
  val output = mutableListOf<OnlineTrack>()
  for (i in 0 until docs.length()) {
   val doc = docs.getJSONObject(i)
   val id = doc.optString("identifier")
   if (id.isBlank()) continue
   try {
    val metaUrl = URL("https://archive.org/metadata/$id")
    val metaConn = (metaUrl.openConnection() as HttpURLConnection).apply { connectTimeout = 8000; readTimeout = 10000; setRequestProperty("User-Agent", "BlueTune-Android/3.1") }
    val meta = JSONObject(metaConn.inputStream.bufferedReader().use { it.readText() })
    metaConn.disconnect()
    val license = meta.optJSONObject("metadata")?.optString("licenseurl") ?: ""
    if (!(license.contains("creativecommons.org", true) || license.contains("publicdomain", true))) continue
    val files = meta.optJSONArray("files") ?: continue
    var audioName: String? = null
    for (j in 0 until files.length()) {
     val file = files.optJSONObject(j) ?: continue
     val name = file.optString("name")
     val format = file.optString("format")
     if (name.endsWith(".mp3", true) && (format.contains("mp3", true) || format.contains("MPEG", true))) { audioName = name; break }
    }
    if (audioName != null) {
     val safeName = audioName!!.split("/").joinToString("/") { URLEncoder.encode(it, "UTF-8").replace("+", "%20") }
     output.add(OnlineTrack(id, doc.optString("title", id), doc.optString("creator", "Internet Archive"), "https://archive.org/download/$id/$safeName"))
    }
   } catch (_: Exception) { }
  }
  return output
 }
}
