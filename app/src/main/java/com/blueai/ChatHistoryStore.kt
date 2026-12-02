package com.blueai

import android.content.Context
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.flow.first
import org.json.JSONArray
import org.json.JSONObject

private val Context.jarvisStore by preferencesDataStore(name = "jarvis_history")

class ChatHistoryStore(private val context: Context) {
    private val historyKey = stringPreferencesKey("messages_json")

    suspend fun load(): List<ChatMessage> {
        val raw = context.jarvisStore.data.first()[historyKey] ?: return emptyList()
        return runCatching {
            val array = JSONArray(raw)
            (0 until array.length()).mapNotNull { index ->
                val item = array.optJSONObject(index) ?: return@mapNotNull null
                val role = item.optString("role")
                val content = item.optString("content")
                if ((role == "user" || role == "assistant") && content.isNotBlank()) ChatMessage(role, content) else null
            }
        }.getOrDefault(emptyList())
    }

    suspend fun save(messages: List<ChatMessage>) {
        val array = JSONArray()
        messages.takeLast(80).forEach { item ->
            array.put(JSONObject().put("role", item.role).put("content", item.content))
        }
        context.jarvisStore.edit { it[historyKey] = array.toString() }
    }

    suspend fun clear() {
        context.jarvisStore.edit { it.remove(historyKey) }
    }
}