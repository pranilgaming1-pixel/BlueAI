package com.blueai
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.session.MediaSession
import androidx.media3.session.MediaSessionService

class PlaybackService : MediaSessionService() {
 private var session: MediaSession? = null
 companion object { @Volatile var playerInstance: ExoPlayer? = null }
 override fun onCreate() {
  super.onCreate()
  val exo = ExoPlayer.Builder(this).build()
  playerInstance = exo
  session = MediaSession.Builder(this, exo).build()
 }
 override fun onGetSession(controllerInfo: MediaSession.ControllerInfo): MediaSession? = session
 override fun onDestroy() {
  session?.run { player.release(); release() }
  session = null
  playerInstance = null
  super.onDestroy()
 }
}
