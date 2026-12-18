package id.studia.studia

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.math.PI
import kotlin.math.sin
import kotlin.random.Random

class MainActivity : FlutterActivity() {
    private var player: AudioTrack? = null
    private var epoch = 0
    private fun stopAmbient() {
        epoch++
        player?.release()
        player = null
    }
    override fun onPause() {
        stopAmbient()
        super.onPause()
    }
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "studia/ambient").setMethodCallHandler { call, result ->
            if (call.method != "room") { result.notImplemented(); return@setMethodCallHandler }
            stopAmbient()
            val room = call.arguments as? Int ?: 0
            if (room !in 1..6) { result.success(null); return@setMethodCallHandler }
            val stamp = epoch
            Thread {
                val rate = 22050
                val data = ShortArray(rate * 12)
                val random = Random(room)
                var slow = 0.0
                var fast = 0.0
                for (i in data.indices) {
                    val t = i.toDouble()/rate
                    val noise = random.nextDouble(-1.0,1.0)
                    slow = .985 * slow + .015 * noise
                    fast = .78 * fast + .22 * noise
                    val flow = .67 + .16*sin(PI*t/3) + .09*sin(PI*t/2)
                    val v = when(room) {
                        1 -> slow*flow*2 + fast*.045
                        2 -> slow*.75 + .025*sin(2*PI*82*t) + fast*.05
                        3 -> fast*.28*flow + slow*.68 + .012*sin(2*PI*391*t+sin(PI*t))
                        4 -> flow*(fast*.44 + noise*.095 + slow)
                        5 -> slow*.42 + fast*.13*Math.pow(sin(PI*t/6),32.0)
                        else -> flow*(.052*sin(2*PI*110*t)+.028*sin(2*PI*165*t)+.018*sin(2*PI*220*t)) + slow*.3
                    }
                    val fade = minOf(1.0, i/720.0,(data.size-1-i)/720.0)
                    data[i]=(v*fade*15000).toInt().coerceIn(-32767,32767).toShort()
                }
                runOnUiThread {
                    if (epoch != stamp || isFinishing || isDestroyed) { result.success(null); return@runOnUiThread }
                    try {
                        val track = AudioTrack.Builder()
                            .setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).build())
                            .setAudioFormat(AudioFormat.Builder().setSampleRate(rate).setEncoding(AudioFormat.ENCODING_PCM_16BIT).setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build())
                            .setTransferMode(AudioTrack.MODE_STATIC).setBufferSizeInBytes(data.size*2).build()
                        player=track
                        check(track.write(data,0,data.size)==data.size)
                        check(track.setLoopPoints(0,data.size,-1)==AudioTrack.SUCCESS)
                        track.setVolume(.35f)
                        track.play()
                        result.success(null)
                    } catch (_: Exception) {
                        stopAmbient()
                        result.error("audio","Playback unavailable",null)
                    }
                }
            }.start()
        }
    }
}
