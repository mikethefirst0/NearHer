package dev.nearher.app

import io.flutter.embedding.android.FlutterFragmentActivity

import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.content.Intent
import android.provider.Settings
import android.content.ComponentName
import android.content.pm.PackageManager
import android.os.Build

class MainActivity : FlutterFragmentActivity() {
    private fun selectLauncher(personal: Boolean) {
        check(packageName == "dev.nearher.preview")
        val regular = ComponentName(this, "$packageName.NearHerLauncher")
        val solo = ComponentName(this, "$packageName.ForHerLauncher")
        val selected = if (personal) solo else regular
        val previous = if (personal) regular else solo
        val pm = packageManager
        val on = PackageManager.COMPONENT_ENABLED_STATE_ENABLED
        val off = PackageManager.COMPONENT_ENABLED_STATE_DISABLED
        val flags = PackageManager.DONT_KILL_APP
        fun enabled(component: ComponentName): Boolean {
            val value = pm.getComponentEnabledSetting(component)
            return value == on || value == PackageManager.COMPONENT_ENABLED_STATE_DEFAULT && component == regular
        }
        if (enabled(selected) && !enabled(previous)) return
        if (Build.VERSION.SDK_INT >= 33) {
            pm.setComponentEnabledSettings(listOf(
                PackageManager.ComponentEnabledSetting(selected, on, flags),
                PackageManager.ComponentEnabledSetting(previous, off, flags)
            ))
        } else {
            // The replacement must be available before removing the old launcher.
            pm.setComponentEnabledSetting(selected, on, flags)
            pm.setComponentEnabledSetting(previous, off, flags)
        }
        check(enabled(selected) && !enabled(previous))
    }
    // With the device lock on, the app switcher and screenshots show nothing.
    private fun shield(on:Boolean) {
        val flag=android.view.WindowManager.LayoutParams.FLAG_SECURE
        if(on) window.addFlags(flag) else window.clearFlags(flag)
    }
    override fun onCreate(savedInstanceState:android.os.Bundle?) {
        shield(Daily.store(this).getBoolean("shield",false))
        super.onCreate(savedInstanceState)
    }
    private var shortcuts:MethodChannel?=null
    override fun onNewIntent(intent:Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        shortcuts?.invokeMethod("ready",null)
    }
    private var pending:MethodChannel.Result?=null
    override fun configureFlutterEngine(engine:FlutterEngine) {
        super.configureFlutterEngine(engine)
        if (packageName == "dev.nearher.preview") {
            MethodChannel(engine.dartExecutor.binaryMessenger, "nearher/launcher").setMethodCallHandler { call, result ->
                val personal = call.arguments as? Boolean
                if (call.method != "select" || personal == null) result.notImplemented()
                else runCatching { selectLauncher(personal) }
                    .onSuccess { result.success(true) }
                    .onFailure { result.error("launcher", "Launcher change unavailable", null) }
            }
        }
        MethodChannel(engine.dartExecutor.binaryMessenger, "nearher/about").setMethodCallHandler { call, result ->
            if (call.method == "version") {
                val name = runCatching { packageManager.getPackageInfo(packageName, 0).versionName }.getOrNull()
                result.success(name)
            } else result.notImplemented()
        }
        MethodChannel(engine.dartExecutor.binaryMessenger, "nearher/update").setMethodCallHandler { call, result ->
            // Only the signed GitHub build updates itself; preview builds have another package.
            if (packageName != "dev.nearher.app") { result.success(null); return@setMethodCallHandler }
            val dir = java.io.File(cacheDir, "updates")
            when (call.method) {
                "dir" -> {
                    dir.mkdirs()
                    dir.listFiles()?.forEach { if (System.currentTimeMillis() - it.lastModified() > 86_400_000L) it.delete() }
                    result.success(dir.absolutePath)
                }
                "install" -> {
                    val file = (call.arguments as? String)?.let { java.io.File(it) }
                    if (file == null || !file.isFile || file.parentFile?.canonicalPath != dir.canonicalPath) {
                        result.error("path", "Invalid update file", null)
                    } else if (Build.VERSION.SDK_INT >= 26 && !packageManager.canRequestPackageInstalls()) {
                        startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, android.net.Uri.parse("package:$packageName")))
                        result.success("permission")
                    } else {
                        val uri = androidx.core.content.FileProvider.getUriForFile(this, "$packageName.updates", file)
                        startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(uri, "application/vnd.android.package-archive")
                            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK))
                        result.success("started")
                    }
                }
                else -> result.notImplemented()
            }
        }
        val readingLinks = setOf(
            "https://www.cdc.gov/hivnexus/hcp/pep/index.html",
            "https://www.cdc.gov/sti/about/about-sti-risk-and-oral-sex.html",
            "https://www.cdc.gov/condom-use/resources/dental-dam.html",
            "https://www.betterhealth.vic.gov.au/health/HealthyLiving/Oral-sex",
            "https://www.nhs.uk/contraception/methods-of-contraception/condoms/",
            "https://www.nhs.uk/conditions/periods/fertility-in-the-menstrual-cycle/",
            "https://www.sextherapylondon.nhs.uk/sexual-difficulties/our-self-help-booklets/vulval-pain-during-sex/print",
            "https://www.who.int/ru/news-room/fact-sheets/detail/menstrual-health",
            "https://www.nhs.uk/conditions/periods/",
            "https://www.nhs.uk/conditions/pre-menstrual-syndrome/",
            "https://www.unfpa.org/menstruationfaq",
            "https://unesdoc.unesco.org/ark:/48223/pf0000226792",
            "https://menstrualhygieneday.org/",
            "https://www.who.int/news/item/22-06-2022-who-statement-on-menstrual-health-and-rights",
        )
        MethodChannel(engine.dartExecutor.binaryMessenger, "nearher/reading").setMethodCallHandler { call, result ->
            val url = call.arguments as? String
            if (call.method != "open" || url == null || url !in readingLinks) {
                result.notImplemented()
            } else {
                val opened = runCatching {
                    startActivity(Intent(Intent.ACTION_VIEW, android.net.Uri.parse(url)).addCategory(Intent.CATEGORY_BROWSABLE))
                }.isSuccess
                result.success(opened)
            }
        }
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
                    result.success(mapOf("minute" to Daily.minute(this),"allowed" to Daily.allowed(this),"lead" to Daily.store(this).getInt("lead",-1)))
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
                "lead" -> {
                    val d=call.arguments as? Int
                    if(d==null || d !in -1..3) result.error("range","lead",null)
                    else {
                        Daily.store(this).edit().putInt("lead",d).apply()
                        Daily.plan(this)
                        result.success(null)
                    }
                }
                "language" -> {
                    val en=call.arguments as? Boolean
                    if(en==null) result.error("range","language",null)
                    else {
                        Daily.store(this).edit().putBoolean("en",en).apply()
                        DayWidget.refresh(this)
                        result.success(null)
                    }
                }
                "accent" -> result.success(if(Build.VERSION.SDK_INT>=31) getColor(android.R.color.system_accent1_600) else null)
                "shield" -> {
                    val on=call.arguments as? Boolean
                    if(on==null) result.error("range","shield",null)
                    else {
                        Daily.store(this).edit().putBoolean("shield",on).apply()
                        shield(on)
                        result.success(null)
                    }
                }
                "forecast" -> {
                    val d=call.arguments as? String
                    if(d!=null && !Regex("\\d{4}-\\d{2}-\\d{2}(,\\d{4}-\\d{2}-\\d{2}){0,11}").matches(d)) result.error("range","date",null)
                    else {
                        Daily.store(this).edit().putString("next",d).apply()
                        Daily.plan(this)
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
