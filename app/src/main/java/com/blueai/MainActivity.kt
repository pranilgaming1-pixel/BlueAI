package com.blueai

import android.content.Intent
import android.os.Bundle
import android.speech.RecognizerIntent
import android.speech.tts.TextToSpeech
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import java.util.Locale

data class ChatMessage(val role: String, val content: String) {
    val isUser: Boolean get() = role == "user"
}

class MainActivity : ComponentActivity(), TextToSpeech.OnInitListener {
    private var tts: TextToSpeech? = null
    private var ttsReady = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        tts = TextToSpeech(this, this)
        setContent { JarvisApp(::speak) }
    }

    override fun onInit(status: Int) {
        ttsReady = status == TextToSpeech.SUCCESS
        if (ttsReady) {
            val result = tts?.setLanguage(Locale.UK)
            if (result == TextToSpeech.LANG_MISSING_DATA || result == TextToSpeech.LANG_NOT_SUPPORTED) {
                tts?.language = Locale.getDefault()
            }
        }
    }

    private fun speak(text: String) {
        if (ttsReady) tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "jarvis-response")
    }

    override fun onDestroy() {
        tts?.stop()
        tts?.shutdown()
        super.onDestroy()
    }
}

@Composable
private fun JarvisApp(speak: (String) -> Unit) {
    val navy = Color(0xFF061321)
    val panel = Color(0xFF10283B)
    val blue = Color(0xFF55C5FF)
    val context = LocalContext.current
    val store = remember(context) { ChatHistoryStore(context) }
    val client = remember { AiClient() }
    val messages = remember { mutableStateListOf<ChatMessage>() }
    val scope = rememberCoroutineScope()
    var input by remember { mutableStateOf("") }
    var backendUrl by remember { mutableStateOf("") }
    var backendToken by remember { mutableStateOf("") }
    var status by remember { mutableStateOf("SYSTEM STARTING") }
    var busy by remember { mutableStateOf(false) }
    var showSettings by remember { mutableStateOf(true) }

    LaunchedEffect(Unit) {
        messages.addAll(store.load())
        status = "SYSTEM READY"
    }

    val speechLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.StartActivityForResult()
    ) { result ->
        if (result.resultCode == android.app.Activity.RESULT_OK) {
            input = result.data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
                ?.firstOrNull().orEmpty()
        }
    }

    fun sendMessage() {
        val text = input.trim()
        if (text.isBlank() || busy) return
        if (!backendUrl.startsWith("https://")) {
            status = "CONFIGURE A SECURE BACKEND URL"
            showSettings = true
            return
        }
        input = ""
        messages.add(ChatMessage("user", text))
        busy = true
        status = "J.A.R.V.I.S. IS THINKING"
        scope.launch {
            runCatching {
                store.save(messages.toList())
                client.reply(backendUrl, backendToken, messages.toList())
            }.onSuccess { answer ->
                messages.add(ChatMessage("assistant", answer))
                store.save(messages.toList())
                status = "SYSTEM READY"
                speak(answer)
            }.onFailure { error ->
                val message = error.message ?: "Unknown connection error"
                messages.add(ChatMessage("assistant", "I couldn't complete that request: $message"))
                store.save(messages.toList())
                status = "REQUEST FAILED · CHECK BACKEND"
            }
            busy = false
        }
    }

    MaterialTheme(colorScheme = darkColorScheme(
        primary = blue,
        background = navy,
        surface = panel,
        onPrimary = navy,
        onBackground = Color.White,
        onSurface = Color.White
    )) {
        Surface(Modifier.fillMaxSize(), color = navy) {
            Column(
                Modifier.fillMaxSize().imePadding().padding(horizontal = 16.dp, vertical = 12.dp),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text("J.A.R.V.I.S.", color = Color.White, fontSize = 25.sp)
                        Text("JUST A RATHER VERY INTELLIGENT SYSTEM", color = blue, fontSize = 9.sp, letterSpacing = 1.sp)
                    }
                    TextButton(onClick = { showSettings = !showSettings }) {
                        Text(if (showSettings) "HIDE SETTINGS" else "SETTINGS", color = blue, fontSize = 11.sp)
                    }
                }

                Orb(status = status, blue = blue)
                Text(status, color = blue, fontSize = 10.sp, letterSpacing = 1.2.sp)
                Spacer(Modifier.height(10.dp))

                if (showSettings) {
                    Column(
                        Modifier.fillMaxWidth().background(panel, RoundedCornerShape(16.dp)).padding(12.dp)
                    ) {
                        Text("SECURE AI CONNECTION", color = blue, fontSize = 11.sp, letterSpacing = 1.sp)
                        Spacer(Modifier.height(6.dp))
                        OutlinedTextField(
                            value = backendUrl,
                            onValueChange = { backendUrl = it },
                            modifier = Modifier.fillMaxWidth(),
                            singleLine = true,
                            label = { Text("Private backend HTTPS URL") },
                            placeholder = { Text("https://your-private-server.example") },
                            colors = OutlinedTextFieldDefaults.colors(
                                focusedTextColor = Color.White,
                                unfocusedTextColor = Color.White,
                                focusedBorderColor = blue,
                                unfocusedBorderColor = Color(0xFF426078),
                                focusedLabelColor = blue
                            )
                        )
                        OutlinedTextField(
                            value = backendToken,
                            onValueChange = { backendToken = it },
                            modifier = Modifier.fillMaxWidth(),
                            singleLine = true,
                            label = { Text("Private backend access token") },
                            visualTransformation = androidx.compose.ui.text.input.PasswordVisualTransformation(),
                            colors = OutlinedTextFieldDefaults.colors(
                                focusedTextColor = Color.White,
                                unfocusedTextColor = Color.White,
                                focusedBorderColor = blue,
                                unfocusedBorderColor = Color(0xFF426078),
                                focusedLabelColor = blue
                            )
                        )
                        Text(
                            "A trusted adult should configure the private backend and provider billing. The provider API key stays on the server. Never paste it into this app.",
                            color = Color.LightGray,
                            fontSize = 10.sp
                        )
                    }
                    Spacer(Modifier.height(10.dp))
                }

                LazyColumn(
                    modifier = Modifier.weight(1f).fillMaxWidth(),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    if (messages.isEmpty()) {
                        item {
                            Text(
                                "Good day, Sir. J.A.R.V.I.S. is ready. Configure the private AI connection to begin.",
                                color = Color(0xFFB8D5E8),
                                modifier = Modifier.padding(vertical = 12.dp)
                            )
                        }
                    }
                    items(messages) { message ->
                        Row(
                            Modifier.fillMaxWidth(),
                            horizontalArrangement = if (message.isUser) Arrangement.End else Arrangement.Start
                        ) {
                            Surface(
                                color = if (message.isUser) Color(0xFF123D5B) else panel,
                                shape = RoundedCornerShape(16.dp),
                                modifier = Modifier.widthIn(max = 310.dp)
                            ) {
                                Text(
                                    message.content,
                                    color = Color.White,
                                    modifier = Modifier.padding(12.dp),
                                    fontSize = 14.sp
                                )
                            }
                        }
                    }
                    if (busy) item {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            CircularProgressIndicator(
                                modifier = Modifier.size(16.dp),
                                color = blue,
                                strokeWidth = 2.dp
                            )
                            Spacer(Modifier.width(8.dp))
                            Text("Processing your request…", color = blue, fontSize = 12.sp)
                        }
                    }
                }

                Row(
                    Modifier.fillMaxWidth().background(panel, RoundedCornerShape(24.dp)).padding(6.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    IconButton(onClick = {
                        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "en-GB")
                            putExtra(RecognizerIntent.EXTRA_PROMPT, "Speak to J.A.R.V.I.S.")
                        }
                        runCatching { speechLauncher.launch(intent) }
                            .onFailure { status = "SPEECH RECOGNITION UNAVAILABLE" }
                    }) {
                        Text("🎙", fontSize = 19.sp)
                    }
                    OutlinedTextField(
                        value = input,
                        onValueChange = { input = it },
                        modifier = Modifier.weight(1f),
                        placeholder = { Text("Message J.A.R.V.I.S.…", fontSize = 13.sp) },
                        singleLine = true,
                        colors = OutlinedTextFieldDefaults.colors(
                            focusedTextColor = Color.White,
                            unfocusedTextColor = Color.White,
                            focusedBorderColor = blue,
                            unfocusedBorderColor = Color.Transparent
                        )
                    )
                    IconButton(onClick = { sendMessage() }, enabled = !busy && input.isNotBlank()) {
                        Text("➤", color = blue, fontSize = 23.sp)
                    }
                }
                Spacer(Modifier.height(4.dp))
                Text("VOICE: ENGLISH (UNITED KINGDOM)  ·  CONVERSATION HISTORY ON DEVICE", color = Color.Gray, fontSize = 9.sp)
            }
        }
    }
}

@Composable
private fun Orb(status: String, blue: Color) {
    val transition = rememberInfiniteTransition(label = "jarvis-orb")
    val pulse by transition.animateFloat(
        initialValue = 0.92f,
        targetValue = if (status.contains("THINKING")) 1.12f else 1.03f,
        animationSpec = infiniteRepeatable(
            animation = tween(1400, easing = FastOutSlowInEasing),
            repeatMode = RepeatMode.Reverse
        ),
        label = "orb-pulse"
    )
    Box(
        Modifier.padding(vertical = 12.dp).size(112.dp).scale(pulse)
            .background(blue.copy(alpha = 0.08f), CircleShape),
        contentAlignment = Alignment.Center
    ) {
        Box(Modifier.size(84.dp).background(blue.copy(alpha = 0.15f), CircleShape), contentAlignment = Alignment.Center) {
            Box(Modifier.size(58.dp).background(blue.copy(alpha = 0.28f), CircleShape), contentAlignment = Alignment.Center) {
                Box(Modifier.size(30.dp).background(blue, CircleShape))
            }
        }
    }
}