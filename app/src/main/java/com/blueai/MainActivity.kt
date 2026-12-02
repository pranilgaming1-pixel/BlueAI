package com.blueai

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.speech.RecognizerIntent
import android.speech.tts.TextToSpeech
import android.util.Base64
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.core.*
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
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
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import java.util.Locale

data class ChatMessage(val role: String, val content: String) { val isUser: Boolean get() = role == "user" }
private val Ink = Color(0xFF06131F)
private val Blue = Color(0xFF0D304A)
private val Cyan = Color(0xFF65D7FF)
private val Muted = Color(0xFF9CB9CC)
private val Glass = Color(0xB3123048)

class MainActivity : ComponentActivity(), TextToSpeech.OnInitListener {
    private var tts: TextToSpeech? = null
    private var ready = false
    override fun onCreate(savedInstanceState: Bundle?) { super.onCreate(savedInstanceState); tts = TextToSpeech(this, this); setContent { JarvisApp(::speak) } }
    override fun onInit(status: Int) { ready = status == TextToSpeech.SUCCESS; if (ready) tts?.setLanguage(Locale.UK) }
    private fun speak(value: String) { if (ready) tts?.speak(value, TextToSpeech.QUEUE_FLUSH, null, "jarvis-response") }
    override fun onDestroy() { tts?.stop(); tts?.shutdown(); super.onDestroy() }
}

@Composable
private fun JarvisApp(speak: (String) -> Unit) {
    val context = LocalContext.current
    val store = remember(context) { ChatHistoryStore(context) }
    val client = remember { AiClient() }
    val messages = remember { mutableStateListOf<ChatMessage>() }
    val scope = rememberCoroutineScope()
    var page by remember { mutableStateOf("Home") }
    var input by remember { mutableStateOf("") }
    var url by remember { mutableStateOf("") }
    var token by remember { mutableStateOf("") }
    var status by remember { mutableStateOf("READY WHEN YOU ARE") }
    var busy by remember { mutableStateOf(false) }
    var imageUri by remember { mutableStateOf<Uri?>(null) }
    var imageData by remember { mutableStateOf<String?>(null) }
    var settings by remember { mutableStateOf(false) }
    LaunchedEffect(Unit) { messages.addAll(store.load()) }

    val imagePicker = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        if (uri != null) runCatching {
            val bytes = context.contentResolver.openInputStream(uri)?.use { it.readBytes() } ?: error("Could not read image.")
            require(bytes.size <= 4 * 1024 * 1024) { "Choose an image smaller than 4 MB." }
            val mime = context.contentResolver.getType(uri) ?: "image/jpeg"
            require(mime in listOf("image/jpeg", "image/png", "image/webp")) { "Choose JPG, PNG or WEBP." }
            imageData = "data:$mime;base64," + Base64.encodeToString(bytes, Base64.NO_WRAP)
            imageUri = uri
            status = "IMAGE READY TO ANALYSE"
        }.onFailure { status = it.message ?: "IMAGE COULD NOT BE ADDED" }
    }
    fun pickImage() { imagePicker.launch(androidx.activity.result.PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) }
    val voice = rememberLauncherForActivityResult(ActivityResultContracts.StartActivityForResult()) { result ->
        if (result.resultCode == android.app.Activity.RESULT_OK) { input = result.data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull().orEmpty(); page = "Chat" }
    }
    fun startVoice() {
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "en-GB")
            putExtra(RecognizerIntent.EXTRA_PROMPT, "Speak to J.A.R.V.I.S.")
        }
        runCatching { voice.launch(intent) }.onFailure { status = "VOICE INPUT UNAVAILABLE" }
    }
    fun send() {
        val prompt = input.trim().ifBlank { if (imageData != null) "Please analyse this image." else "" }
        if (prompt.isBlank() || busy) return
        if (!url.startsWith("https://") || token.isBlank()) { settings = true; status = "SET UP YOUR SECURE AI CONNECTION"; return }
        val attached = imageData
        messages.add(ChatMessage("user", prompt + if (attached != null) " [Image attached]" else ""))
        input = ""; imageData = null; imageUri = null; page = "Chat"; busy = true; status = "J.A.R.V.I.S. IS THINKING"
        scope.launch {
            runCatching { store.save(messages.toList()); client.reply(url, token, messages.toList(), attached) }
                .onSuccess { answer -> messages.add(ChatMessage("assistant", answer)); store.save(messages.toList()); status = "READY WHEN YOU ARE"; speak(answer) }
                .onFailure { error -> messages.add(ChatMessage("assistant", "I couldn't complete that request: ${error.message ?: "Connection error"}")); store.save(messages.toList()); status = "CONNECTION NEEDS ATTENTION" }
            busy = false
        }
    }

    MaterialTheme(colorScheme = darkColorScheme(primary = Cyan, background = Ink, surface = Blue, onPrimary = Ink, onBackground = Color.White, onSurface = Color.White)) {
        Box(Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(Color(0xFF06111C), Color(0xFF0B2C45), Ink)))) {
            Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding()) {
                when (page) {
                    "Home" -> HomeScreen(status, input, { input = it }, ::send, ::pickImage, ::startVoice, { page = "Chat" }, { page = "Explore" }, { settings = true })
                    "Chat" -> ChatScreen(messages, busy, input, { input = it }, ::send, { page = "Home" }, ::pickImage, ::startVoice, imageUri != null, { imageUri = null; imageData = null })
                    else -> ExploreScreen({ page = "Home" }, { input = it; page = "Chat" }, ::pickImage)
                }
                if (page != "Chat") BottomNav(page, { page = "Home" }, { page = "Chat" }, { page = "Explore" })
            }
            if (settings) SettingsDialog(url, token, { url = it }, { token = it }, { settings = false })
        }
    }
}

@Composable private fun Orb(modifier: Modifier = Modifier) {
    val anim = rememberInfiniteTransition(label = "orb")
    val pulse by anim.animateFloat(0.94f, 1.05f, infiniteRepeatable(tween(1800, easing = FastOutSlowInEasing), RepeatMode.Reverse), label = "pulse")
    Box(modifier.scale(pulse), contentAlignment = Alignment.Center) {
        Box(Modifier.fillMaxSize().background(Brush.radialGradient(listOf(Color(0x6657D8FF), Color(0x222D9FEA), Color.Transparent)), CircleShape))
        Box(Modifier.fillMaxSize(.78f).border(1.dp, Color(0xAA68DFFF), CircleShape).background(Brush.radialGradient(listOf(Color(0xAA4AC9FF), Color(0x66417DCB), Color(0xFF0B2748))), CircleShape))
        Box(Modifier.fillMaxSize(.48f).background(Brush.radialGradient(listOf(Color(0xFFB6F2FF), Color(0xFF47BFFF), Color(0xFF1768B6))), CircleShape))
    }
}

@Composable private fun HomeScreen(status: String, input: String, onInput: (String)->Unit, send:()->Unit, image:()->Unit, voice:()->Unit, chat:()->Unit, explore:()->Unit, settings:()->Unit) {
    Column(Modifier.fillMaxSize().padding(horizontal = 20.dp)) {
        Row(Modifier.fillMaxWidth().padding(top=14.dp), verticalAlignment=Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) { Text("J.A.R.V.I.S.", color=Color.White, fontSize=22.sp, fontWeight=FontWeight.SemiBold, letterSpacing=2.sp); Text("PERSONAL AI ASSISTANT", color=Cyan, fontSize=9.sp, letterSpacing=2.sp) }
            Text("⋯", color=Muted, fontSize=27.sp, modifier=Modifier.clickable { settings() }.padding(8.dp))
        }
        Spacer(Modifier.weight(.7f))
        Orb(Modifier.size(145.dp).align(Alignment.CenterHorizontally))
        Spacer(Modifier.height(22.dp))
        Text("Hello, Sir.", color=Color.White, fontSize=27.sp, modifier=Modifier.fillMaxWidth(), textAlign=TextAlign.Center)
        Text("How can I help you today?", color=Muted, fontSize=14.sp, modifier=Modifier.fillMaxWidth(), textAlign=TextAlign.Center)
        Spacer(Modifier.height(10.dp))
        Text(status, color=Cyan, fontSize=9.sp, letterSpacing=1.5.sp, modifier=Modifier.fillMaxWidth(), textAlign=TextAlign.Center)
        Spacer(Modifier.height(20.dp))
        Composer(input,onInput,send,image,voice)
        Spacer(Modifier.height(10.dp))
        Row(horizontalArrangement=Arrangement.spacedBy(6.dp)) {
            Chip("Image analysis",Modifier.weight(1f),image); Chip("Deep research",Modifier.weight(1f),chat); Chip("Generate ideas",Modifier.weight(1f),chat)
        }
        Spacer(Modifier.height(22.dp))
        Row(verticalAlignment=Alignment.CenterVertically) { Text("Discover AI tools",color=Color.White,fontSize=16.sp,fontWeight=FontWeight.SemiBold); Spacer(Modifier.weight(1f)); Text("SEE ALL  ›",color=Cyan,fontSize=10.sp,modifier=Modifier.clickable { explore() }) }
        Spacer(Modifier.height(11.dp))
        Row(horizontalArrangement=Arrangement.spacedBy(9.dp)) {
            ToolCard("◈","Image\nanalysis",Color(0xFF15516D),Modifier.weight(1f),image)
            ToolCard("⌘","Homework\nsolver",Color(0xFF1B5360),Modifier.weight(1f),chat)
            ToolCard("✧","Creative\nassistant",Color(0xFF244A66),Modifier.weight(1f),chat)
        }
        Spacer(Modifier.weight(.45f))
    }
}

@Composable private fun ChatScreen(messages:List<ChatMessage>,busy:Boolean,input:String,onInput:(String)->Unit,send:()->Unit,back:()->Unit,image:()->Unit,voice:()->Unit,hasImage:Boolean,removeImage:()->Unit) {
    Column(Modifier.fillMaxSize().padding(horizontal=16.dp)) {
        Row(Modifier.fillMaxWidth().padding(vertical=12.dp),verticalAlignment=Alignment.CenterVertically) {
            Text("‹",color=Cyan,fontSize=32.sp,modifier=Modifier.clickable { back() }.padding(end=12.dp))
            Column(Modifier.weight(1f)) { Text("J.A.R.V.I.S.",color=Color.White,fontSize=18.sp,fontWeight=FontWeight.SemiBold); Text("ONLINE · PRIVATE SESSION",color=Cyan,fontSize=9.sp,letterSpacing=1.sp) }
            Text("⋯",color=Muted,fontSize=25.sp)
        }
        if (messages.isEmpty()) {
            Spacer(Modifier.weight(1f)); Orb(Modifier.size(100.dp).align(Alignment.CenterHorizontally))
            Text("How can I help you today?",color=Color.White,fontSize=19.sp,modifier=Modifier.fillMaxWidth(),textAlign=TextAlign.Center)
            Text("Ask me anything. I'm ready.",color=Muted,fontSize=12.sp,modifier=Modifier.fillMaxWidth(),textAlign=TextAlign.Center); Spacer(Modifier.weight(1f))
        } else LazyColumn(Modifier.weight(1f).fillMaxWidth(),verticalArrangement=Arrangement.spacedBy(12.dp)) {
            items(messages) { msg -> Row(Modifier.fillMaxWidth(),horizontalArrangement=if(msg.isUser) Arrangement.End else Arrangement.Start) {
                Surface(color=if(msg.isUser) Color(0xFF155078) else Glass,shape=RoundedCornerShape(18.dp),modifier=Modifier.widthIn(max=310.dp).border(1.dp,Color(0x334FCBFF),RoundedCornerShape(18.dp))) { Text(msg.content,color=Color.White,fontSize=14.sp,modifier=Modifier.padding(13.dp)) }
            } }
            if(busy) item { Text("J.A.R.V.I.S. is thinking…",color=Cyan,fontSize=12.sp) }
        }
        if(hasImage) Row(Modifier.padding(bottom=6.dp),verticalAlignment=Alignment.CenterVertically) { Text("▧  Image attached",color=Cyan,fontSize=12.sp); Spacer(Modifier.width(10.dp)); Text("Remove",color=Muted,fontSize=11.sp,modifier=Modifier.clickable { removeImage() }) }
        Composer(input,onInput,send,image,voice,!busy); Spacer(Modifier.height(8.dp))
    }
}

@Composable private fun ExploreScreen(back:()->Unit,chat:(String)->Unit,image:()->Unit) {
    Column(Modifier.fillMaxSize().padding(horizontal=20.dp)) {
        Row(Modifier.padding(vertical=18.dp),verticalAlignment=Alignment.CenterVertically) { Text("‹",color=Cyan,fontSize=30.sp,modifier=Modifier.clickable { back() }); Spacer(Modifier.width(12.dp)); Text("Explore tools",color=Color.White,fontSize=21.sp,fontWeight=FontWeight.SemiBold) }
        Text("YOUR AI WORKSPACE",color=Cyan,fontSize=10.sp,letterSpacing=2.sp); Spacer(Modifier.height(16.dp))
        val tools=listOf(Triple("Image understanding","Ask questions about a photo","image"),Triple("Homework assistant","Learn topics step by step","Help me understand my homework."),Triple("Writing studio","Draft and improve text","Help me improve a piece of writing."),Triple("Idea generator","Explore and plan projects","Help me brainstorm a project idea."),Triple("Research assistant","Explore a topic clearly","Help me research a topic."))
        tools.forEach { item -> Surface(color=Glass,shape=RoundedCornerShape(16.dp),modifier=Modifier.fillMaxWidth().padding(bottom=10.dp).clickable { if(item.third=="image") image() else chat(item.third) }) {
            Row(Modifier.padding(16.dp),verticalAlignment=Alignment.CenterVertically) { Text("✧",color=Cyan,fontSize=25.sp); Spacer(Modifier.width(14.dp)); Column(Modifier.weight(1f)) { Text(item.first,color=Color.White,fontSize=14.sp,fontWeight=FontWeight.SemiBold); Text(item.second,color=Muted,fontSize=11.sp) }; Text("›",color=Cyan,fontSize=24.sp) }
        } }
    }
}

@Composable private fun Composer(input:String,onInput:(String)->Unit,send:()->Unit,image:()->Unit,voice:()->Unit,enabled:Boolean=true) {
    Row(Modifier.fillMaxWidth().border(1.dp,Color(0xAA4CBFEA),RoundedCornerShape(22.dp)).background(Color(0xCC0A2941),RoundedCornerShape(22.dp)).padding(horizontal=7.dp,vertical=5.dp),verticalAlignment=Alignment.CenterVertically) {
        Text("＋",color=Muted,fontSize=22.sp,modifier=Modifier.clickable { image() }.padding(horizontal=5.dp))
        OutlinedTextField(value=input,onValueChange=onInput,modifier=Modifier.weight(1f),placeholder={Text("Ask me anything...",color=Muted,fontSize=13.sp)},singleLine=true,enabled=enabled,colors=OutlinedTextFieldDefaults.colors(focusedTextColor=Color.White,unfocusedTextColor=Color.White,focusedBorderColor=Color.Transparent,unfocusedBorderColor=Color.Transparent,focusedContainerColor=Color.Transparent,unfocusedContainerColor=Color.Transparent,cursorColor=Cyan))
        Text("🎙",fontSize=17.sp,modifier=Modifier.clickable { voice() }.padding(horizontal=5.dp))
        Box(Modifier.size(38.dp).background(Brush.linearGradient(listOf(Color(0xFF6DDFFF),Color(0xFF2989D8))),CircleShape).clickable(enabled=enabled) { send() },contentAlignment=Alignment.Center) { Text("➤",color=Ink,fontSize=20.sp,fontWeight=FontWeight.Bold) }
    }
}
@Composable private fun Chip(label:String,modifier:Modifier=Modifier,onClick:()->Unit) { Surface(modifier.clickable { onClick() },color=Color(0x332F9FCF),shape=RoundedCornerShape(30.dp),border=androidx.compose.foundation.BorderStroke(1.dp,Color(0x554EBDE8))) { Text(label,color=Color(0xFFD5F4FF),fontSize=9.sp,textAlign=TextAlign.Center,modifier=Modifier.padding(horizontal=5.dp,vertical=9.dp)) } }
@Composable private fun ToolCard(icon:String,label:String,color:Color,modifier:Modifier=Modifier,onClick:()->Unit) { Surface(modifier.height(100.dp).clickable { onClick() },color=color,shape=RoundedCornerShape(16.dp)) { Column(Modifier.fillMaxSize().padding(12.dp),verticalArrangement=Arrangement.SpaceBetween) { Text(icon,color=Color.White,fontSize=22.sp); Text(label,color=Color.White,fontSize=11.sp,lineHeight=14.sp,fontWeight=FontWeight.Medium) } } }
@Composable private fun BottomNav(page:String,home:()->Unit,chat:()->Unit,explore:()->Unit) {
    Row(Modifier.fillMaxWidth().background(Color(0xDD071A2A)).padding(horizontal=20.dp,vertical=9.dp),horizontalArrangement=Arrangement.SpaceAround) {
        Nav("⌂","Home",page=="Home",home); Nav("◌","Chat",page=="Chat",chat); Nav("✧","Explore",page=="Explore",explore)
    }
}
@Composable private fun Nav(icon:String,label:String,selected:Boolean,click:()->Unit) { Column(horizontalAlignment=Alignment.CenterHorizontally,modifier=Modifier.clickable { click() }.padding(horizontal=18.dp,vertical=2.dp)) { Text(icon,color=if(selected) Cyan else Muted,fontSize=19.sp); Text(label,color=if(selected) Cyan else Muted,fontSize=10.sp) } }
@Composable private fun SettingsDialog(url:String,token:String,onUrl:(String)->Unit,onToken:(String)->Unit,close:()->Unit) {
    AlertDialog(onDismissRequest=close,containerColor=Blue,title={Text("AI connection",color=Color.White)},text={
        Column(verticalArrangement=Arrangement.spacedBy(9.dp)) {
            Text("Connect a trusted, securely hosted J.A.R.V.I.S. backend. Never enter an AI provider key here.",color=Muted,fontSize=12.sp)
            OutlinedTextField(value=url,onValueChange=onUrl,label={Text("Backend HTTPS URL")},singleLine=true)
            OutlinedTextField(value=token,onValueChange=onToken,label={Text("Private access token")},singleLine=true,visualTransformation=androidx.compose.ui.text.input.PasswordVisualTransformation())
        }
    },confirmButton={TextButton(onClick=close){Text("Save",color=Cyan)}},dismissButton={TextButton(onClick=close){Text("Cancel",color=Muted)}})
}
