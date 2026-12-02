package com.blueai

import android.content.ComponentName
import android.content.Context
import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import android.provider.MediaStore
import android.media.audiofx.LoudnessEnhancer
import android.net.Uri
import android.os.Bundle
import android.provider.OpenableColumns
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.rememberCoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.Player
import androidx.media3.session.MediaController
import androidx.media3.session.SessionToken
import com.google.common.util.concurrent.ListenableFuture
import kotlinx.coroutines.delay

private val bg = Color(0xFF06121E)
private val blue = Color(0xFF10334D)
private val cyan = Color(0xFF65D7FF)
private val muted = Color(0xFF9CB9CC)
data class Track(val uri: Uri, val title: String)

class MainActivity : ComponentActivity() {
 override fun onCreate(savedInstanceState: Bundle?) { super.onCreate(savedInstanceState); setContent { MusicApp(this) } }
}

@Composable
private fun MusicApp(context: Context) {
 var player by remember { mutableStateOf<MediaController?>(null) }
 var page by remember { mutableStateOf("Home") }
 var tracks by remember { mutableStateOf(emptyList<Track>()) }
 var favourites by remember { mutableStateOf(setOf<String>()) }
 var search by remember { mutableStateOf("") }
 var onlineSearch by remember { mutableStateOf("") }
 var onlineTracks by remember { mutableStateOf(emptyList<OnlineTrack>()) }
 var onlineLoading by remember { mutableStateOf(false) }
 var boost by remember { mutableFloatStateOf(0f) }
 var enhancer by remember { mutableStateOf<LoudnessEnhancer?>(null) }
 val scope = rememberCoroutineScope()
 val permission = if (Build.VERSION.SDK_INT >= 33) Manifest.permission.READ_MEDIA_AUDIO else Manifest.permission.READ_EXTERNAL_STORAGE
 val libraryPermission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted -> if (granted) tracks = scanDeviceMusic(context) }
 var playing by remember { mutableStateOf(false) }
 var title by remember { mutableStateOf("Choose your first song") }
 var position by remember { mutableLongStateOf(0L) }
 var duration by remember { mutableLongStateOf(0L) }
 val picker = rememberLauncherForActivityResult(ActivityResultContracts.OpenMultipleDocuments()) { uris ->
  val added = uris.map { uri ->
   runCatching { context.contentResolver.takePersistableUriPermission(uri, android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION) }
   var name = "Unknown track"
   context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { if (it.moveToFirst()) name = it.getString(0) ?: name }
   Track(uri, name.substringBeforeLast('.'))
  }
  val combined = (tracks + added).distinctBy { it.uri }
  tracks = combined
  if (player != null && player!!.mediaItemCount == 0 && combined.isNotEmpty()) startPlaylist(player!!, combined, combined.first().uri)
 }
 DisposableEffect(context) {
  val token = SessionToken(context, ComponentName(context, PlaybackService::class.java))
  val future: ListenableFuture<MediaController> = MediaController.Builder(context, token).buildAsync()
  future.addListener({
   runCatching {
    player = future.get()
    player?.addListener(object : Player.Listener {
     override fun onIsPlayingChanged(value: Boolean) { playing = value }
     override fun onMediaItemTransition(item: MediaItem?, reason: Int) { title = item?.mediaMetadata?.title?.toString() ?: "Unknown track" }
    })
   }
  }, context.mainExecutor)
  onDispose { MediaController.releaseFuture(future) }
 }
 LaunchedEffect(Unit) { libraryPermission.launch(permission) }
 LaunchedEffect(player) {
  while (true) {
   player?.let { position = it.currentPosition.coerceAtLeast(0); duration = it.duration.coerceAtLeast(0); playing = it.isPlaying; title = it.mediaMetadata.title?.toString() ?: title }
   delay(500)
  }
 }
 val visible = (if (page == "Favourites") tracks.filter { favourites.contains(it.uri.toString()) } else tracks).filter { it.title.contains(search, true) }
 MaterialTheme(colorScheme = darkColorScheme(primary = cyan, background = bg, surface = blue, onPrimary = bg, onBackground = Color.White, onSurface = Color.White)) {
  Column(Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(Color(0xFF071827), Color(0xFF0B2C45), bg))).statusBarsPadding().navigationBarsPadding().padding(horizontal = 18.dp)) {
   Row(Modifier.fillMaxWidth().padding(vertical = 17.dp), verticalAlignment = Alignment.CenterVertically) {
    Column(Modifier.weight(1f)) { Text("BLUETUNE", fontSize = 24.sp, color = Color.White, fontWeight = FontWeight.Bold, letterSpacing = 3.sp); Text("YOUR MUSIC. YOUR MOMENT.", color = cyan, fontSize = 9.sp, letterSpacing = 2.sp) }
    IconButton(onClick = { libraryPermission.launch(permission) }) { Icon(Icons.Default.FolderOpen, "Scan music library", tint = cyan) }
   }
   if (page == "Home") {
    Text("Good music.\nGood mood.", color = Color.White, fontSize = 29.sp, lineHeight = 35.sp, fontWeight = FontWeight.SemiBold)
    Spacer(Modifier.height(18.dp))
    NowPlaying(title, playing, position, duration, { player?.let { if (it.isPlaying) it.pause() else it.play() } }, { player?.seekToPreviousMediaItem() }, { player?.seekToNextMediaItem() })
    Spacer(Modifier.height(22.dp))
    Row(verticalAlignment = Alignment.CenterVertically) { Text("Recently added", color = Color.White, fontSize = 18.sp, fontWeight = FontWeight.SemiBold); Spacer(Modifier.weight(1f)); Text(tracks.size.toString() + " TRACKS", color = muted, fontSize = 10.sp) }
    Spacer(Modifier.height(10.dp))
    if (tracks.isEmpty()) EmptyState { libraryPermission.launch(permission) }
    else TrackRows(tracks.take(5), favourites, { uri -> player?.let { startPlaylist(it, tracks, uri) } }, { uri -> favourites = if (favourites.contains(uri)) favourites - uri else favourites + uri })
   } else {
    Text(if (page == "Library") "Your library" else "Favourites", color = Color.White, fontSize = 26.sp, fontWeight = FontWeight.SemiBold)
    Spacer(Modifier.height(12.dp))
    OutlinedTextField(search, { search = it }, Modifier.fillMaxWidth(), placeholder = { Text("Search your music", color = muted) }, leadingIcon = { Icon(Icons.Default.Search, null, tint = cyan) }, singleLine = true)
    Spacer(Modifier.height(12.dp))
    if (page == "Online") {
     Row(verticalAlignment = Alignment.CenterVertically) {
      OutlinedTextField(onlineSearch, { onlineSearch = it }, Modifier.weight(1f), placeholder = { Text("Search online audio", color = muted) }, singleLine = true)
      Spacer(Modifier.width(8.dp))
      IconButton(onClick = { scope.launch { onlineLoading = true; onlineTracks = withContext(Dispatchers.IO) { OnlineMusicRepository.search(onlineSearch) }; onlineLoading = false } }) { Icon(Icons.Default.Search, null, tint = cyan) }
     }
     Text("Internet Archive audio · public collections", color = muted, fontSize = 10.sp)
     if (onlineLoading) CircularProgressIndicator(color = cyan)
     LazyColumn(verticalArrangement = Arrangement.spacedBy(7.dp)) { items(onlineTracks) { item -> Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(blue).clickable { player?.let { p -> p.setMediaItem(MediaItem.Builder().setUri(item.streamUrl).setMediaMetadata(MediaMetadata.Builder().setTitle(item.title).setArtist(item.creator).build()).build()); p.prepare(); p.play() } }.padding(12.dp), verticalAlignment = Alignment.CenterVertically) { Icon(Icons.Default.Public, null, tint = cyan); Spacer(Modifier.width(10.dp)); Column(Modifier.weight(1f)) { Text(item.title, color = Color.White, maxLines = 1, overflow = TextOverflow.Ellipsis); Text(item.creator, color = muted, fontSize = 10.sp) }; Icon(Icons.Default.PlayArrow, null, tint = cyan) } } }
    } else if (visible.isEmpty()) EmptyState { libraryPermission.launch(permission) }
    else TrackRows(visible, favourites, { uri -> player?.let { startPlaylist(it, tracks, uri) } }, { uri -> favourites = if (favourites.contains(uri)) favourites - uri else favourites + uri })
   }
   Spacer(Modifier.weight(1f))
   if (page == "Home") {
    Text("VOLUME BOOST", color = cyan, fontSize = 10.sp, letterSpacing = 2.sp)
    Row(verticalAlignment = Alignment.CenterVertically) { Text(if (boost == 0f) "Off" else "+${boost.toInt() / 100f} dB", color = muted, fontSize = 11.sp); Slider(value = boost, onValueChange = { value -> boost = value; runCatching { val sessionId = PlaybackService.playerInstance?.audioSessionId ?: 0; if (enhancer == null && sessionId > 0) enhancer = LoudnessEnhancer(sessionId).apply { enabled = true }; enhancer?.setTargetGain(value.toInt()) } }, valueRange = 0f..600f, modifier = Modifier.weight(1f)) }
    Text("Boost may cause distortion at high levels. Keep listening volume comfortable.", color = muted, fontSize = 9.sp)
   }
   if (player?.currentMediaItem != null) MiniBar(title, playing, { player?.let { if (it.isPlaying) it.pause() else it.play() } }, { player?.seekToNextMediaItem() })
   Row(Modifier.fillMaxWidth().padding(vertical = 8.dp), horizontalArrangement = Arrangement.SpaceAround) {
    NavItem(Icons.Default.Home, "Home", page == "Home") { page = "Home"; search = "" }
    NavItem(Icons.Default.LibraryMusic, "Library", page == "Library") { page = "Library"; search = "" }
    NavItem(Icons.Default.Favorite, "Favourites", page == "Favourites") { page = "Favourites"; search = "" }
    NavItem(Icons.Default.Public, "Online", page == "Online") { page = "Online"; search = "" }
   }
  }
 }
}

private fun startPlaylist(player: MediaController, tracks: List<Track>, selected: Uri) {
 val items = tracks.map { MediaItem.Builder().setUri(it.uri).setMediaMetadata(MediaMetadata.Builder().setTitle(it.title).setArtist("On this device").build()).build() }
 player.setMediaItems(items, tracks.indexOfFirst { it.uri == selected }.coerceAtLeast(0), 0L)
 player.prepare()
 player.play()
}

@Composable
private fun NowPlaying(title: String, playing: Boolean, position: Long, duration: Long, play: () -> Unit, previous: () -> Unit, next: () -> Unit) {
 Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(26.dp)).background(Brush.linearGradient(listOf(Color(0xFF174D70), Color(0xFF0A2338), Color(0xFF123D59)))).border(1.dp, Color(0x554FCBFF), RoundedCornerShape(26.dp)).padding(17.dp)) {
  Box(Modifier.fillMaxWidth().height(170.dp), contentAlignment = Alignment.Center) {
   Box(Modifier.size(158.dp).clip(CircleShape).background(Brush.radialGradient(listOf(Color(0xFF85E4FF), Color(0xFF286A9B), Color(0xFF071827)))).border(1.dp, Color(0xAA8DE4FF), CircleShape), contentAlignment = Alignment.Center) {
    Box(Modifier.size(112.dp).border(1.dp, Color(0x668BE0FF), CircleShape))
    Box(Modifier.size(72.dp).clip(CircleShape).background(Brush.radialGradient(listOf(Color(0xFF8CE8FF), Color(0xFF145B91)))))
    Box(Modifier.size(12.dp).clip(CircleShape).background(Color.White))
   }
  }
  Text("NOW PLAYING", color = cyan, fontSize = 9.sp, letterSpacing = 2.sp)
  Text(title, color = Color.White, fontSize = 18.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
  Slider(value = if (duration > 0) position.toFloat().coerceIn(0f, duration.toFloat()) else 0f, onValueChange = {}, valueRange = 0f..duration.coerceAtLeast(1).toFloat(), enabled = false)
  Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically) {
   IconButton(onClick = previous) { Icon(Icons.Default.SkipPrevious, null, tint = Color.White, modifier = Modifier.size(31.dp)) }
   Box(Modifier.size(56.dp).clip(CircleShape).background(cyan).clickable { play() }, contentAlignment = Alignment.Center) { Icon(if (playing) Icons.Default.Pause else Icons.Default.PlayArrow, null, tint = bg, modifier = Modifier.size(33.dp)) }
   IconButton(onClick = next) { Icon(Icons.Default.SkipNext, null, tint = Color.White, modifier = Modifier.size(31.dp)) }
  }
 }
}

@Composable
private fun TrackRows(tracks: List<Track>, favourites: Set<String>, select: (Uri) -> Unit, favourite: (String) -> Unit) {
 LazyColumn(verticalArrangement = Arrangement.spacedBy(7.dp)) {
  items(tracks, key = { it.uri.toString() }) { track ->
   Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(blue).clickable { select(track.uri) }.padding(10.dp), verticalAlignment = Alignment.CenterVertically) {
    Box(Modifier.size(42.dp).clip(RoundedCornerShape(11.dp)).background(Color(0xFF23658C)), contentAlignment = Alignment.Center) { Icon(Icons.Default.MusicNote, null, tint = Color.White) }
    Spacer(Modifier.width(11.dp))
    Text(track.title, color = Color.White, fontSize = 13.sp, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
    IconButton(onClick = { favourite(track.uri.toString()) }) { Icon(if (favourites.contains(track.uri.toString())) Icons.Default.Favorite else Icons.Default.FavoriteBorder, null, tint = cyan) }
   }
  }
 }
}

@Composable
private fun EmptyState(add: () -> Unit) {
 Column(Modifier.fillMaxWidth().padding(vertical = 28.dp), horizontalAlignment = Alignment.CenterHorizontally) {
  Icon(Icons.Default.LibraryMusic, null, tint = cyan, modifier = Modifier.size(42.dp))
  Text("Your library is waiting", color = Color.White, fontWeight = FontWeight.SemiBold)
  Text("Add audio files from your phone to begin.", color = muted, fontSize = 11.sp)
  Spacer(Modifier.height(10.dp))
  Button(onClick = add, colors = ButtonDefaults.buttonColors(containerColor = cyan, contentColor = bg)) { Icon(Icons.Default.Add, null); Text(" Add music") }
 }
}

@Composable
private fun MiniBar(title: String, playing: Boolean, play: () -> Unit, next: () -> Unit) {
 Row(Modifier.fillMaxWidth().padding(bottom = 8.dp).clip(RoundedCornerShape(15.dp)).background(Color(0xFF164363)).padding(8.dp), verticalAlignment = Alignment.CenterVertically) {
  Icon(Icons.Default.MusicNote, null, tint = cyan); Spacer(Modifier.width(8.dp))
  Text(title, color = Color.White, fontSize = 12.sp, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
  IconButton(onClick = play) { Icon(if (playing) Icons.Default.Pause else Icons.Default.PlayArrow, null, tint = Color.White) }
  IconButton(onClick = next) { Icon(Icons.Default.SkipNext, null, tint = Color.White) }
 }
}

@Composable
private fun NavItem(icon: androidx.compose.ui.graphics.vector.ImageVector, label: String, selected: Boolean, click: () -> Unit) {
 Column(Modifier.clickable { click() }.padding(horizontal = 13.dp), horizontalAlignment = Alignment.CenterHorizontally) {
  Icon(icon, null, tint = if (selected) cyan else muted, modifier = Modifier.size(20.dp))
  Text(label, color = if (selected) cyan else muted, fontSize = 10.sp)
 }
}

private fun scanDeviceMusic(context: Context): List<Track> {
 val collection = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
 val projection = arrayOf(MediaStore.Audio.Media._ID, MediaStore.Audio.Media.TITLE)
 val result = mutableListOf<Track>()
 context.contentResolver.query(collection, projection, "${MediaStore.Audio.Media.IS_MUSIC} != 0", null, MediaStore.Audio.Media.TITLE + " COLLATE NOCASE ASC")?.use { cursor ->
  val idCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
  val titleCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
  while (cursor.moveToNext()) {
   val id = cursor.getLong(idCol)
   val title = cursor.getString(titleCol) ?: "Unknown track"
   result.add(Track(Uri.withAppendedPath(collection, id.toString()), title))
  }
 }
 return result
}
