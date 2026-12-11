package com.eventailer.planivro

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var updates: AndroidUpdateBridge? = null
    private var reminderChannel: ReminderChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        updates = AndroidUpdateBridge(this)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "planivro/updates")
            .setMethodCallHandler { call, result -> updates?.handle(call, result) }
        reminderChannel = ReminderChannel(this)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "planivro/reminders")
            .setMethodCallHandler { call, result -> reminderChannel?.handle(call, result) }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        reminderChannel?.permissionResult(requestCode)
    }

    override fun onDestroy() {
        updates?.close()
        reminderChannel?.close()
        super.onDestroy()
    }
}
