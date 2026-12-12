package at.dailymaily.app

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import at.dailymaily.app.data.ApiClient
import at.dailymaily.app.data.SecureSessionStore
import at.dailymaily.app.ui.DailyMailyApp
import at.dailymaily.app.ui.theme.DailyMailyTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        val session = SecureSessionStore(this, BuildConfig.DEFAULT_API_URL)
        val api = ApiClient(session)
        setContent {
            DailyMailyTheme {
                DailyMailyApp(api, session)
            }
        }
    }
}
