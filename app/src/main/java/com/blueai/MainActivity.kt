package com.blueai

import android.Manifest
import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import android.media.audiofx.LoudnessEnhancer
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.MediaStore
import android.provider.OpenableColumns
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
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

private val bg = Color(0xFF000000)
private val panel = Color(0xFF1D1D20)
private val panel2 = Color(0xFF29292D)
private val accent = Color(0xFFFF3155)
private val soft = Color(0xFFB9B9C0)
data class Track(val uri: Uri, val title: String)

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent { MusicApp(this) }
    }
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
    var playing by remember { mutableStateOf(false) }
    var title by remember { mutableStateOf("Choose a song") }
    var position by remember { mutableLongStateOf(0L) }
    var duration by remember { mutableLongStateOf(0L) }
    val scope = rememberCoroutineScope()
    val permission = if (Build.VERSION.SDK_INT >= 33) Manifest.permission.READ_MEDIA_AUDIO else Manifest.permission.READ_EXTERNAL_STORAGE
    val libraryPermission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        if (granted) tracks = scanDeviceMusic(context)
    }
    val picker = rememberLauncherForActivityResult(ActivityResultContracts.OpenMultipleDocuments()) { uris ->
        val added = uris.map { uri ->
            runCatching { context.contentResolver.takePersistableUriPermission(uri, android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION) }
            var name = "Unknown track"
            context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use {
                if (it.moveToFirst()) name = it.getString(0) ?: name
            }
            Track(uri, name.substringBeforeLast('.'))
        }
        tracks = (tracks + added).distinctBy { it.uri }
    }

    DisposableEffect(context) {
        val token = SessionToken(context, ComponentName(context, PlaybackService::class.java))
        val future: ListenableFuture<MediaController> = MediaController.Builder(context, token).buildAsync()
        future.addListener({
            runCatching {
                player = future.get()
                player?.addListener(object : Player.Listener {
                    override fun onIsPlayingChanged(value: Boolean) { playing = value }
                    override fun onMediaItemTransition(item: MediaItem?, reason: Int) {
                        title = item?.mediaMetadata?.title?.toString() ?: "Unknown track"
                    }
                })
            }
        }, context.mainExecutor)
        onDispose { MediaController.releaseFuture(future) }
    }
    LaunchedEffect(Unit) { libraryPermission.launch(permission) }
    LaunchedEffect(player) {
        while (true) {
            player?.let {
                position = it.currentPosition.coerceAtLeast(0)
                duration = it.duration.coerceAtLeast(0)
                playing = it.isPlaying
                title = it.mediaMetadata.title?.toString() ?: title
            }
            delay(400)
        }
    }

    MaterialTheme(colorScheme = darkColorScheme(primary = accent, background = bg, surface = panel, onBackground = Color.White, onSurface = Color.White)) {
        Box(Modifier.fillMaxSize().background(bg).statusBarsPadding().navigationBarsPadding()) {
            Column(Modifier.fillMaxSize().padding(horizontal = 20.dp)) {
                if (page == "Player") {
                    PlayerScreen(
                        title = title, playing = playing, position = position, duration = duration,
                        favourite = player?.currentMediaItem?.localConfiguration?.uri?.toString()?.let { favourites.contains(it) } == true,
                        toggleFavourite = {
                            val uri = player?.currentMediaItem?.localConfiguration?.uri?.toString()
                            if (uri != null) favourites = if (favourites.contains(uri)) favourites - uri else favourites + uri
                        },
                        onBack = { page = "Home" },
                        play = { player?.let { if (it.isPlaying) it.pause() else it.play() } },
                        previous = { player?.seekToPreviousMediaItem() },
                        next = { player?.seekToNextMediaItem() },
                        seek = { player?.seekTo(it) },
                        boost = boost,
                        setBoost = { value ->
                            boost = value
                            runCatching {
                                val id = PlaybackService.playerInstance?.audioSessionId ?: 0
                                if (enhancer == null && id > 0) enhancer = LoudnessEnhancer(id).apply { enabled = true }
                                enhancer?.setTargetGain(value.toInt())
                            }
                        }
                    )
                } else {
                    Row(Modifier.fillMaxWidth().padding(top = 16.dp, bottom = 14.dp), verticalAlignment = Alignment.CenterVertically) {
                        Column(Modifier.weight(1f)) {
                            Text(if (page == "Home") "Home" else if (page == "Online") "Explore" else if (page == "Favourites") "Favourites" else "Library",
                                color = Color.White, fontSize = 34.sp, fontWeight = FontWeight.Bold)
                            if (page == "Home") Text("Find the soundtrack to your day", color = soft, fontSize = 12.sp)
                        }
                        Box(Modifier.size(48.dp).clip(CircleShape).background(Brush.linearGradient(listOf(Color(0xFFB7C9F2), Color(0xFF777DAF)))), contentAlignment = Alignment.Center) {
                            Icon(Icons.Default.Person, null, tint = Color.White, modifier = Modifier.size(30.dp))
                        }
                    }

                    when (page) {
                        "Home" -> {
                            LazyColumn(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(22.dp), contentPadding = PaddingValues(bottom = 12.dp)) {
                                item {
                                    Box(Modifier.fillMaxWidth().clip(RoundedCornerShape(25.dp)).background(panel).padding(18.dp)) {
                                        Column {
                                            Row(verticalAlignment = Alignment.CenterVertically) {
                                                Icon(Icons.Default.MusicNote, null, tint = accent, modifier = Modifier.size(38.dp))
                                                Spacer(Modifier.width(14.dp))
                                                Column(Modifier.weight(1f)) {
                                                    Text("Your music, all in one place", color = Color.White, fontSize = 17.sp, fontWeight = FontWeight.SemiBold)
                                                    Text("Scan your phone and start listening.", color = soft, fontSize = 12.sp)
                                                }
                                                IconButton(onClick = { libraryPermission.launch(permission) }) { Icon(Icons.Default.Refresh, null, tint = soft) }
                                            }
                                            Spacer(Modifier.height(16.dp))
                                            Button(onClick = { libraryPermission.launch(permission) }, modifier = Modifier.fillMaxWidth().height(48.dp),
                                                shape = RoundedCornerShape(13.dp), colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF3A2028), contentColor = accent)) {
                                                Text("Scan music library", fontWeight = FontWeight.SemiBold)
                                            }
                                        }
                                    }
                                }
                                item {
                                    Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(9.dp)) {
                                        listOf("All", "Energise", "Workout", "Relax", "Focus").forEachIndexed { index, chip ->
                                            Box(Modifier.clip(CircleShape).background(if (index == 0) accent else panel2).clickable { }.padding(horizontal = 19.dp, vertical = 10.dp)) {
                                                Text(chip, color = Color.White, fontSize = 14.sp)
                                            }
                                        }
                                    }
                                }
                                item { SectionHeading("Top picks for you", tracks.size.toString() + " songs") }
                                if (tracks.isEmpty()) {
                                    item { EmptyHome { libraryPermission.launch(permission) } }
                                } else {
                                    item {
                                        LazyRow(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                                            items(tracks.take(10), key = { it.uri.toString() }) { track ->
                                                HomeTrackCard(track) {
                                                    player?.let { startPlaylist(it, tracks, track.uri); page = "Player" }
                                                }
                                            }
                                        }
                                    }
                                }
                                item { SectionHeading("Recently added", "See all") }
                                items(tracks.take(6), key = { "recent-" + it.uri.toString() }) { track ->
                                    TrackRow(track, favourites.contains(track.uri.toString()), {
                                        player?.let { startPlaylist(it, tracks, track.uri); page = "Player" }
                                    }, {
                                        favourites = if (favourites.contains(track.uri.toString())) favourites - track.uri.toString() else favourites + track.uri.toString()
                                    })
                                }
                            }
                        }
                        "Library", "Favourites" -> {
                            OutlinedTextField(search, { search = it }, Modifier.fillMaxWidth(), placeholder = { Text("Search songs", color = soft) },
                                leadingIcon = { Icon(Icons.Default.Search, null, tint = soft) }, singleLine = true,
                                colors = OutlinedTextFieldDefaults.colors(unfocusedBorderColor = panel2, focusedBorderColor = accent))
                            Spacer(Modifier.height(12.dp))
                            val source = if (page == "Favourites") tracks.filter { favourites.contains(it.uri.toString()) } else tracks
                            val visible = source.filter { it.title.contains(search, true) }
                            if (visible.isEmpty()) EmptyHome { libraryPermission.launch(permission) }
                            else LazyColumn(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(7.dp)) {
                                items(visible, key = { it.uri.toString() }) { track ->
                                    TrackRow(track, favourites.contains(track.uri.toString()), {
                                        player?.let { startPlaylist(it, tracks, track.uri); page = "Player" }
                                    }, {
                                        favourites = if (favourites.contains(track.uri.toString())) favourites - track.uri.toString() else favourites + track.uri.toString()
                                    })
                                }
                            }
                        }
                        else -> {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                OutlinedTextField(onlineSearch, { onlineSearch = it }, Modifier.weight(1f), placeholder = { Text("Search online audio", color = soft) }, singleLine = true,
                                    colors = OutlinedTextFieldDefaults.colors(unfocusedBorderColor = panel2, focusedBorderColor = accent))
                                IconButton(onClick = { scope.launch { onlineLoading = true; onlineTracks = withContext(Dispatchers.IO) { OnlineMusicRepository.search(onlineSearch) }; onlineLoading = false } }) {
                                    Icon(Icons.Default.Search, null, tint = accent)
                                }
                            }
                            Text("Openly licensed audio collections", color = soft, fontSize = 11.sp, modifier = Modifier.padding(vertical = 8.dp))
                            if (onlineLoading) CircularProgressIndicator(color = accent)
                            LazyColumn(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                items(onlineTracks) { item ->
                                    Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(15.dp)).background(panel).clickable {
                                        player?.let { p ->
                                            p.setMediaItem(MediaItem.Builder().setUri(item.streamUrl).setMediaMetadata(MediaMetadata.Builder().setTitle(item.title).setArtist(item.creator).build()).build())
                                            p.prepare(); p.play(); page = "Player"
                                        }
                                    }.padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
                                        CoverTile(48)
                                        Spacer(Modifier.width(12.dp))
                                        Column(Modifier.weight(1f)) {
                                            Text(item.title, color = Color.White, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                            Text(item.creator, color = soft, fontSize = 11.sp)
                                        }
                                        Icon(Icons.Default.PlayCircle, null, tint = accent)
                                    }
                                }
                            }
                        }
                    }
                    if (player?.currentMediaItem != null) {
                        MiniPlayer(title, playing, { page = "Player" }, { player?.let { if (it.isPlaying) it.pause() else it.play() } }, { player?.seekToNextMediaItem() })
                    }
                    BottomNavigation(page) { page = it; search = "" }
                }
            }
        }
    }
}

@Composable
private fun PlayerScreen(
    title: String, playing: Boolean, position: Long, duration: Long, favourite: Boolean,
    toggleFavourite: () -> Unit, onBack: () -> Unit, play: () -> Unit, previous: () -> Unit, next: () -> Unit,
    seek: (Long) -> Unit, boost: Float, setBoost: (Float) -> Unit
) {
    Column(Modifier.fillMaxSize(), horizontalAlignment = Alignment.CenterHorizontally) {
        Row(Modifier.fillMaxWidth().padding(top = 8.dp, bottom = 18.dp), verticalAlignment = Alignment.CenterVertically) {
            IconButton(onClick = onBack) { Icon(Icons.Default.KeyboardArrowDown, "Back", tint = Color.White, modifier = Modifier.size(30.dp)) }
            Spacer(Modifier.weight(1f))
            Text("NOW PLAYING", color = soft, fontSize = 11.sp, letterSpacing = 2.sp)
            Spacer(Modifier.weight(1f))
            IconButton(onClick = toggleFavourite) { Icon(if (favourite) Icons.Default.Star else Icons.Default.StarBorder, "Favourite", tint = if (favourite) accent else Color.White) }
        }
        Spacer(Modifier.weight(0.5f))
        Box(Modifier.fillMaxWidth().aspectRatio(1f).padding(horizontal = 22.dp).clip(RoundedCornerShape(18.dp)).background(Color(0xFF1A1A1D)), contentAlignment = Alignment.Center) {
            Box(Modifier.fillMaxSize().background(Brush.linearGradient(listOf(Color(0xFF27272B), Color(0xFF111114)))))
            Icon(Icons.Default.MusicNote, null, tint = Color(0xFF3D3D43), modifier = Modifier.size(104.dp))
        }
        Spacer(Modifier.weight(0.7f))
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text(title, color = Color.White, fontSize = 21.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text("On this device", color = soft, fontSize = 14.sp)
            }
            IconButton(onClick = toggleFavourite) { Icon(if (favourite) Icons.Default.Star else Icons.Default.StarBorder, null, tint = if (favourite) accent else Color.White, modifier = Modifier.size(27.dp)) }
            IconButton(onClick = {}) { Icon(Icons.Default.MoreHoriz, null, tint = Color.White) }
        }
        Spacer(Modifier.height(15.dp))
        Slider(value = if (duration > 0) position.toFloat().coerceIn(0f, duration.toFloat()) else 0f,
            onValueChange = { seek(it.toLong()) }, valueRange = 0f..duration.coerceAtLeast(1).toFloat(),
            colors = SliderDefaults.colors(thumbColor = Color.White, activeTrackColor = Color.White, inactiveTrackColor = panel2))
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Text(timeLabel(position), color = soft, fontSize = 11.sp)
            Text("-" + timeLabel((duration - position).coerceAtLeast(0)), color = soft, fontSize = 11.sp)
        }
        Spacer(Modifier.height(28.dp))
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceEvenly, verticalAlignment = Alignment.CenterVertically) {
            IconButton(onClick = previous, modifier = Modifier.size(56.dp)) { Icon(Icons.Default.SkipPrevious, null, tint = Color.White, modifier = Modifier.size(42.dp)) }
            Box(Modifier.size(76.dp).clip(CircleShape).background(Color.White).clickable { play() }, contentAlignment = Alignment.Center) {
                Icon(if (playing) Icons.Default.Pause else Icons.Default.PlayArrow, null, tint = bg, modifier = Modifier.size(47.dp))
            }
            IconButton(onClick = next, modifier = Modifier.size(56.dp)) { Icon(Icons.Default.SkipNext, null, tint = Color.White, modifier = Modifier.size(42.dp)) }
        }
        Spacer(Modifier.height(30.dp))
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.Default.VolumeDown, null, tint = Color.White)
            Slider(value = boost, onValueChange = setBoost, valueRange = 0f..600f, modifier = Modifier.weight(1f),
                colors = SliderDefaults.colors(thumbColor = Color.White, activeTrackColor = Color.White, inactiveTrackColor = panel2))
            Icon(Icons.Default.VolumeUp, null, tint = Color.White)
        }
        Text("Volume boost · extra gain can distort audio", color = soft, fontSize = 10.sp)
        Spacer(Modifier.weight(0.6f))
        Row(Modifier.fillMaxWidth().padding(bottom = 20.dp), horizontalArrangement = Arrangement.SpaceEvenly) {
            Icon(Icons.Default.Notes, "Lyrics", tint = soft, modifier = Modifier.size(25.dp))
            Icon(Icons.Default.Cast, "Cast", tint = soft, modifier = Modifier.size(25.dp))
            Icon(Icons.Default.QueueMusic, "Queue", tint = soft, modifier = Modifier.size(25.dp))
        }
    }
}

@Composable
private fun SectionHeading(title: String, trailing: String) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(title, color = Color.White, fontSize = 21.sp, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
        Text(trailing, color = soft, fontSize = 11.sp)
        Icon(Icons.Default.ChevronRight, null, tint = soft)
    }
}

@Composable
private fun HomeTrackCard(track: Track, click: () -> Unit) {
    Column(Modifier.width(230.dp).clip(RoundedCornerShape(22.dp)).background(panel).clickable { click() }) {
        Box(Modifier.fillMaxWidth().height(205.dp).background(Brush.linearGradient(listOf(Color(0xFF6BC9EF), Color(0xFF224C69)))), contentAlignment = Alignment.Center) {
            Icon(Icons.Default.MusicNote, null, tint = Color.White.copy(alpha = 0.75f), modifier = Modifier.size(65.dp))
        }
        Column(Modifier.padding(13.dp)) {
            Text(track.title, color = Color.White, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, maxLines = 2, minLines = 2, overflow = TextOverflow.Ellipsis)
            Text("On this device", color = soft, fontSize = 11.sp)
        }
    }
}

@Composable
private fun CoverTile(size: Int) {
    Box(Modifier.size(size.dp).clip(RoundedCornerShape(11.dp)).background(Brush.linearGradient(listOf(Color(0xFF72C9EF), Color(0xFF234E72)))), contentAlignment = Alignment.Center) {
        Icon(Icons.Default.MusicNote, null, tint = Color.White, modifier = Modifier.size((size / 2).dp))
    }
}

@Composable
private fun TrackRow(track: Track, favourite: Boolean, select: () -> Unit, toggle: () -> Unit) {
    Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(15.dp)).background(panel).clickable { select() }.padding(10.dp), verticalAlignment = Alignment.CenterVertically) {
        CoverTile(48)
        Spacer(Modifier.width(12.dp))
        Column(Modifier.weight(1f)) {
            Text(track.title, color = Color.White, fontSize = 13.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text("Local audio", color = soft, fontSize = 10.sp)
        }
        IconButton(onClick = toggle) { Icon(if (favourite) Icons.Default.Favorite else Icons.Default.FavoriteBorder, null, tint = if (favourite) accent else soft) }
    }
}

@Composable
private fun EmptyHome(add: () -> Unit) {
    Column(Modifier.fillMaxWidth().padding(vertical = 30.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        Icon(Icons.Default.LibraryMusic, null, tint = soft, modifier = Modifier.size(42.dp))
        Spacer(Modifier.height(8.dp))
        Text("Your library is empty", color = Color.White, fontWeight = FontWeight.SemiBold)
        Text("Scan your phone to find your music.", color = soft, fontSize = 12.sp)
        Spacer(Modifier.height(12.dp))
        Button(onClick = add, colors = ButtonDefaults.buttonColors(containerColor = accent)) { Text("Scan music") }
    }
}

@Composable
private fun MiniPlayer(title: String, playing: Boolean, open: () -> Unit, play: () -> Unit, next: () -> Unit) {
    Row(Modifier.fillMaxWidth().padding(top = 8.dp, bottom = 7.dp).clip(RoundedCornerShape(16.dp)).background(panel2).clickable { open() }.padding(horizontal = 10.dp, vertical = 7.dp), verticalAlignment = Alignment.CenterVertically) {
        CoverTile(40)
        Spacer(Modifier.width(10.dp))
        Text(title, color = Color.White, fontSize = 12.sp, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
        IconButton(onClick = play) { Icon(if (playing) Icons.Default.Pause else Icons.Default.PlayArrow, null, tint = Color.White) }
        IconButton(onClick = next) { Icon(Icons.Default.SkipNext, null, tint = Color.White) }
    }
}

@Composable
private fun BottomNavigation(page: String, select: (String) -> Unit) {
    Row(Modifier.fillMaxWidth().padding(bottom = 5.dp).clip(RoundedCornerShape(30.dp)).background(Color(0xFF171719)).border(1.dp, Color(0xFF343438), RoundedCornerShape(30.dp)).padding(vertical = 9.dp),
        horizontalArrangement = Arrangement.SpaceEvenly, verticalAlignment = Alignment.CenterVertically) {
        BottomItem(Icons.Default.Home, "Home", page == "Home") { select("Home") }
        BottomItem(Icons.Default.Podcasts, "Radio", false) { select("Online") }
        BottomItem(Icons.Default.LibraryMusic, "Library", page == "Library") { select("Library") }
        BottomItem(Icons.Default.GridView, "Explore", page == "Online") { select("Online") }
        BottomItem(Icons.Default.Search, "Search", page == "Favourites") { select("Favourites") }
    }
}

@Composable
private fun BottomItem(icon: androidx.compose.ui.graphics.vector.ImageVector, label: String, selected: Boolean, click: () -> Unit) {
    Column(Modifier.clip(RoundedCornerShape(22.dp)).background(if (selected) Color(0xFF39202A) else Color.Transparent).clickable { click() }.padding(horizontal = 12.dp, vertical = 5.dp),
        horizontalAlignment = Alignment.CenterHorizontally) {
        Icon(icon, null, tint = if (selected) accent else soft, modifier = Modifier.size(22.dp))
        Text(label, color = if (selected) accent else soft, fontSize = 9.sp)
    }
}

private fun startPlaylist(player: MediaController, tracks: List<Track>, selected: Uri) {
    val items = tracks.map { MediaItem.Builder().setUri(it.uri).setMediaMetadata(MediaMetadata.Builder().setTitle(it.title).setArtist("On this device").build()).build() }
    player.setMediaItems(items, tracks.indexOfFirst { it.uri == selected }.coerceAtLeast(0), 0L)
    player.prepare()
    player.play()
}

private fun timeLabel(ms: Long): String {
    val seconds = (ms / 1000).coerceAtLeast(0)
    return "%d:%02d".format(seconds / 60, seconds % 60)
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
            val name = cursor.getString(titleCol) ?: "Unknown track"
            result.add(Track(Uri.withAppendedPath(collection, id.toString()), name))
        }
    }
    return result
}
