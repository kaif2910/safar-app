package `in`.safar.safar

import android.media.AudioManager
import android.media.ToneGenerator
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val mainHandler = Handler(Looper.getMainLooper())
    private var toneGen: ToneGenerator? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "in.safar.safar/call_audio")
            .setMethodCallHandler { call, result ->
                if (call.method == "tone") {
                    val name = call.argument<String>("name") ?: "ring"
                    playCallTone(name)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun playCallTone(name: String) {
        try {
            val tg = toneGen ?: ToneGenerator(AudioManager.STREAM_MUSIC, 80).also { toneGen = it }
            when (name) {
                "ring" -> tg.startTone(ToneGenerator.TONE_SUP_RINGTONE, 420)
                "connect" -> tg.startTone(ToneGenerator.TONE_PROP_ACK, 180)
                "end" -> tg.startTone(ToneGenerator.TONE_PROP_BEEP2, 220)
            }
        } catch (_: Throwable) {
            mainHandler.post { }
        }
    }

    override fun onDestroy() {
        try {
            toneGen?.release()
        } catch (_: Throwable) {}
        toneGen = null
        super.onDestroy()
    }
}
