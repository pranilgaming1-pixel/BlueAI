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
    suspend fun reply(apiKey: String, history: List<ChatMessage>): String = withContext(Dispatchers.IO) {
        require(apiKey.isNotBlank()) { "AI connection is not configured." }
        val connection = (URL("https://api.openai.com/v1/chat/completions").openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            connectTimeout = 20000
            readTimeout = 60000
            doOutput = true
            setRequestProperty("Authorization", "Bearer $apiKey")
            setRequestProperty("Content-Type", "application/json")
        }
        try {
            val messages = JSONArray().put(
                JSONObject().put("role", "system").put(
                    "content",
                    "You are J.A.R.V.I.S., a capable personal AI assistant. Address the user as Sir when natural. " +
                        "Use clear British English. Be helpful, accurate and concise. Never claim to have performed " +
                        "actions you did not perform. You cannot control the Android device unless an explicit app tool exists."
                )
            )
            history.takeLast(24).forEach { item ->
                messages.put(JSONObject().put("role", item.role).put("content", item.content))
            }
            val body = JSONObject()
                .put("model", "gpt-4o-mini")
                .put("messages", messages)
                .put("temperature", 0.7)
                .put("max_tokens", 1200)
            connection.outputStream.use { it.write(body.toString().toByteArray(Charsets.UTF_8)) }
            val code = connection.responseCode
            val stream = if (code in 200..299) connection.inputStream else connection.errorStream
            val response = BufferedReader(InputStreamReader(stream)).use { it.readText() }
            val json = JSONObject(response)
            if (code !in 200..299) {
                val detail = json.optJSONObject("error")?.optString("message").orEmpty()
                throw IllegalStateException(
                    when (code) {
                        401 -> "The AI service rejected the connection credentials. Check the authorised account configuration."
                        429 -> "The AI service is busy or has reached its usage limit. Try again later."
                        else -> detail.ifBlank { "The AI service returned HTTP $code." }
                    }
                )
            }
            json.optJSONArray("choices")
                ?.optJSONObject(0)
                ?.optJSONObject("message")
                ?.optString("content")
                ?.takeIf { it.isNotBlank() }
                ?: throw IllegalStateException("The AI service returned an empty response.")
        } finally {
            connection.disconnect()
        }
    }
}