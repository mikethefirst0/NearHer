package dev.nearher.app

import io.flutter.embedding.android.FlutterFragmentActivity

import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.content.Intent
import android.provider.Settings

class MainActivity : FlutterFragmentActivity() {
    private var shortcuts:MethodChannel?=null
    override fun onNewIntent(intent:Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        shortcuts?.invokeMethod("ready",null)
    }
    private var pending:MethodChannel.Result?=null
    override fun configureFlutterEngine(engine:FlutterEngine) {
        super.configureFlutterEngine(engine)
        shortcuts=MethodChannel(engine.dartExecutor.binaryMessenger,"nearher/shortcuts").also { channel ->
            channel.setMethodCallHandler { call,result ->
                if(call.method=="take") {
                    val action=intent?.getStringExtra("nearherShortcut")
                    intent?.removeExtra("nearherShortcut")
                    result.success(action?.takeIf { it=="entry" || it=="calendar" })
                } else result.notImplemented()
            }
        }
        MethodChannel(engine.dartExecutor.binaryMessenger,"nearher/day").setMethodCallHandler { call, result ->
            when(call.method) {
                "read" -> {
                    DayWidget.refresh(this)
                    result.success(mapOf("minute" to Daily.minute(this),"allowed" to Daily.allowed(this)))
                }
                "save" -> {
                    val m=call.arguments as? Int
                    if(m==null || m !in -1..1439) result.error("range","minute",null)
                    else {
                        Daily.store(this).edit().putInt("minute",m).apply()
                        Daily.schedule(this)
                        result.success(null)
                    }
                }
                "permission" -> {
                    if(android.os.Build.VERSION.SDK_INT>=33 && !Daily.allowed(this) && pending==null) {
                        pending=result
                        requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),510)
                    } else result.success(Daily.allowed(this))
                }
                "settings" -> {
                    startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,android.net.Uri.parse("package:"+packageName)))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
    override fun onRequestPermissionsResult(requestCode:Int,permissions:Array<out String>,grantResults:IntArray) {
        super.onRequestPermissionsResult(requestCode,permissions,grantResults)
        if(requestCode==510) {
            pending?.success(Daily.allowed(this))
            pending=null
        }
    }
}
