package dev.smena.smena

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SmenaWidgetStore.CHANNEL_NAME,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "updateWidgetData" -> {
                    val json = call.argument<String>("json")
                    if (json == null) {
                        result.error("INVALID_ARGS", "Missing 'json' string argument", null)
                        return@setMethodCallHandler
                    }
                    SmenaWidgetStore.savePayloadJson(applicationContext, json)
                    SmenaWidgetStore.updateAllWidgets(applicationContext)
                    result.success(true)
                }
                "refreshWidgets" -> {
                    SmenaWidgetStore.updateAllWidgets(applicationContext)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }
}
