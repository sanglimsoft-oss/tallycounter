package app.tallycounter

import android.view.KeyEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var keys: MethodChannel? = null
    private var capture = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        keys = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.tallycounter/keys")
        keys?.setMethodCallHandler { call, result ->
            if (call.method == "setCapture") {
                capture = call.arguments as? Boolean ?: false
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }

    // While counting, the volume buttons count instead of changing the volume.
    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val up = event.keyCode == KeyEvent.KEYCODE_VOLUME_UP
        if (capture && (up || event.keyCode == KeyEvent.KEYCODE_VOLUME_DOWN)) {
            // Holding a button down counts once.
            if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0) {
                keys?.invokeMethod("volume", up)
            }
            return true
        }
        return super.dispatchKeyEvent(event)
    }
}
