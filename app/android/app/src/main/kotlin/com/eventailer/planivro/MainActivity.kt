package com.eventailer.planivro

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var updates: AndroidUpdateBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        updates = AndroidUpdateBridge(this)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "planivro/updates")
            .setMethodCallHandler { call, result -> updates?.handle(call, result) }
    }

    override fun onDestroy() {
        updates?.close()
        super.onDestroy()
    }
}
