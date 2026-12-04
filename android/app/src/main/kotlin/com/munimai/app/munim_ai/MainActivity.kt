package com.munimai.app.munim_ai

import android.Manifest
import android.content.pm.PackageManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val permChannel = "com.munimai.app/sms"
    private val permReqCode = 4092
    private var pendingPermResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, permChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestMicPermission" -> {
                        requestRuntimePermission(Manifest.permission.RECORD_AUDIO, result)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun requestRuntimePermission(permission: String, result: MethodChannel.Result) {
        if (ContextCompat.checkSelfPermission(this, permission) == PackageManager.PERMISSION_GRANTED) {
            result.success(true)
            return
        }
        pendingPermResult?.error("CANCELLED", "Superseded by new permission request", null)
        pendingPermResult = result
        ActivityCompat.requestPermissions(this, arrayOf(permission), permReqCode)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == permReqCode) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermResult?.success(granted)
            pendingPermResult = null
        }
    }
}
