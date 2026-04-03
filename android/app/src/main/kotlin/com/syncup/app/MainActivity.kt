package com.syncup.app

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.EventChannel

class MainActivity : FlutterActivity() {

    private val FG_CHANNEL = "com.syncup.app/foreground_service"
    private val DL_METHOD_CHANNEL = "com.syncup.app/deeplink_methods"
    private val DL_EVENT_CHANNEL = "com.syncup.app/deeplink_events"
    
    private var initialUri: String? = null
    private var eventSink: EventChannel.EventSink? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        val dataString = intent?.dataString
        if (dataString != null) {
            initialUri = dataString
            // Hide custom join links from GoRouter so it doesn't crash on invalid UUIDs
            if (dataString.startsWith("com.syncup.app://join")) {
                intent?.data = null
            }
        }
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        val dataString = intent?.dataString
        if (intent?.action == Intent.ACTION_VIEW && dataString != null && dataString.startsWith("com.syncup.app://join")) {
            eventSink?.success(dataString)
            return // Stop here so Flutter framework/GoRouter never sees this intent
        }
        super.onNewIntent(intent)
        if (dataString != null) {
            eventSink?.success(dataString)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Existing LocationForegroundService MethodChannel
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger, FG_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "startLocationService" -> {
                    val intent = Intent(this, LocationForegroundService::class.java).apply {
                        action = LocationForegroundService.ACTION_START
                    }
                    startForegroundService(intent)
                    result.success(null)
                }
                "stopLocationService" -> {
                    val intent = Intent(this, LocationForegroundService::class.java).apply {
                        action = LocationForegroundService.ACTION_STOP
                    }
                    startService(intent)  // stop via action, not stopService()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        // Deep Link MethodChannel
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger, DL_METHOD_CHANNEL
        ).setMethodCallHandler { call, result ->
            if (call.method == "getInitialLink") {
                result.success(initialUri)
            } else {
                result.notImplemented()
            }
        }

        // Deep Link EventChannel
        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger, DL_EVENT_CHANNEL
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                eventSink = events
            }
            override fun onCancel(arguments: Any?) {
                eventSink = null
            }
        })
    }
}