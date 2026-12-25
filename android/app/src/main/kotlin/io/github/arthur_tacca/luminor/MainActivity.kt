package io.github.arthur_tacca.luminor

import android.os.Bundle
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import io.flutter.embedding.android.FlutterActivity

/**
 * Has the game fill the screen from the start. That it is kept on its side is in the manifest.
 *
 * Flutter has a setting for this as well (`SystemUiMode`). By its own account Android takes no
 * notice of that in an app that is made for Android 16 or later, which this one is.
 */
class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        hideBars()
    }

    // Whenever the game is come back to, as the bars may have been brought back meanwhile.
    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) hideBars()
    }

    private fun hideBars() {
        WindowCompat.getInsetsController(window, window.decorView).apply {
            // A swipe from the edge of the screen shows them for a moment.
            systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            hide(WindowInsetsCompat.Type.systemBars())
        }
    }
}
