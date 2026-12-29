package ai.zcode.zcode_remote

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity extends FragmentActivity, required by local_auth
// for BiometricPrompt (plain FlutterActivity returns NOT_FRAGMENT_ACTIVITY).
class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // AppCompat themes are required by FragmentActivity; use the ready-made
        // Flutter host theme that inherits Theme.AppCompat.DayNight.NoActionBar.
        setTheme(R.style.Theme_ZcodeRemote)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "ai.zcode.zcode_remote/widget",
        ).setMethodCallHandler { call, result ->
            if (call.method == "updateSummary") {
                val summary = call.argument<String>("summary") ?: "No active tasks"
                val prefs = getSharedPreferences("zcode_widget_state", Context.MODE_PRIVATE)
                prefs.edit().putString("summary", summary).apply()
                val manager = AppWidgetManager.getInstance(this)
                val ids = manager.getAppWidgetIds(
                    ComponentName(this, ZcodeWidgetProvider::class.java),
                )
                manager.notifyAppWidgetViewDataChanged(ids, R.id.widget_summary)
                val intent = Intent(this, ZcodeWidgetProvider::class.java).apply {
                    action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                    putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                }
                sendBroadcast(intent)
                result.success(true)
            } else {
                result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "ai.zcode.zcode_remote/wear",
        ).setMethodCallHandler { call, result ->
            // Wear OS Data Layer integration is provided by the companion app module;
            // the phone side acknowledges updates gracefully when no watch is paired.
            result.success(true)
        }
    }
}
