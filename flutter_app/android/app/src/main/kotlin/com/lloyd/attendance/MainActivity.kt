package com.lloyd.attendance

import com.lloyd.attendance.migration.LegacyMigrationChannel
import com.lloyd.attendance.ota.OtaInstallerChannel
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        LegacyMigrationChannel.register(applicationContext, messenger)
        OtaInstallerChannel.register(this, messenger)
    }
}
