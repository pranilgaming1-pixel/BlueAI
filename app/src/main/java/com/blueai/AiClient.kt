package com.blueai

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URL

class AiClient {
    suspend fun reply(backendUrl: String, accessToken: String, history: List<ChatMessage>): String = withContext(Dispatchers.IO) {
        require(backendUrl.startsWith("https://")) { "Configure a secure HTTPS J.A.R.V.I.S. backend URL first." }
        require(accessToken.isNotBlank()) { "Enter the private backend access token." }
        val base = backendUrl.trim().trimEnd('/')
        val endpoint = if (base.endsWith("/chat")) base else "$base/chat"
        val connection = (URL(endpoint).openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            connectTimeout = 15000
            readTimeout = 60000
            doOutput = true
            setRequestProperty("Content-Type", "application/json")
            setRequestProperty("Authorization", "Bearer $accessToken")
        }
        try {
            val messages = JSONArray()
            history.takeLast(24).forEach { item ->
                messages.put(JSONObject().put("role", item.role).put("content", item.content))
            }
            val body = JSONObject().put("messages", messages)
            connection.outputStream.use { it.write(body.toString().toByteArray(Charsets.UTF_8)) }
            val code = connection.responseCode
            val stream = if (code in 200..299) connection.inputStream else connection.errorStream
            val response = BufferedReader(InputStreamReader(stream)).use { it.readText() }
            val json = JSONObject(response)
            if (code !in 200..299) {
                throw IllegalStateException(json.optString("error").ifBlank { "Backend returned HTTP $code." })
            }
            json.optString("reply").takeIf { it.isNotBlank() }
                ?: throw IllegalStateException("The J.A.R.V.I.S. backend returned an empty reply.")
        } finally {
            connection.disconnect()
        }
    }
}