package dev.nearher.app

import android.app.*
import android.appwidget.*
import android.content.*
import android.os.Build
import android.widget.RemoteViews
import java.util.Calendar
import java.util.Locale

object Daily {
    const val channel = "daily_v1"
    const val fire = "dev.nearher.app.DAILY"
    const val soon = "dev.nearher.app.SOON"
    fun store(c:Context) = c.getSharedPreferences("daily",Context.MODE_PRIVATE)
    fun minute(c:Context) = store(c).getInt("minute",-1)
    // Language chosen in the app; before the first launch the system language.
    fun en(c:Context) = store(c).getBoolean("en",Locale.getDefault().language!="ru")
    fun say(c:Context,ru:String,en:String) = if(en(c)) en else ru
    fun open(c:Context) = PendingIntent.getActivity(c,41,Intent(c,MainActivity::class.java),PendingIntent.FLAG_IMMUTABLE)
    fun allowed(c:Context):Boolean {
        val n=c.getSystemService(NotificationManager::class.java)
        return n.areNotificationsEnabled() && (Build.VERSION.SDK_INT<26 ||
            n.getNotificationChannel(channel)?.importance != NotificationManager.IMPORTANCE_NONE)
    }
    fun schedule(c:Context) {
        val m=minute(c)
        val alarms=c.getSystemService(AlarmManager::class.java)
        val pi=PendingIntent.getBroadcast(c,42,Intent(c,DailyReceiver::class.java).setAction(fire),PendingIntent.FLAG_IMMUTABLE)
        alarms.cancel(pi)
        val n=c.getSystemService(NotificationManager::class.java)
        if(m in 0..1439) {
            if(Build.VERSION.SDK_INT>=26) n.createNotificationChannel(NotificationChannel(channel,say(c,"Мой день","My day"),NotificationManager.IMPORTANCE_DEFAULT))
            val now=System.currentTimeMillis()
            val next=Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY,m/60)
                set(Calendar.MINUTE,m%60)
                set(Calendar.SECOND,0)
                set(Calendar.MILLISECOND,0)
                if(timeInMillis<=now) add(Calendar.DATE,1)
            }
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,next.timeInMillis,pi)
        } else n.cancel(42)
        plan(c)
        DayWidget.refresh(c)
    }
    // One neutral reminder 0-3 days before the nearest forecast date pushed by
    // the app. Later dates re-arm it after it fires, without opening the app.
    fun plan(c:Context) {
        val alarms=c.getSystemService(AlarmManager::class.java)
        val pi=PendingIntent.getBroadcast(c,43,Intent(c,DailyReceiver::class.java).setAction(soon),PendingIntent.FLAG_IMMUTABLE)
        alarms.cancel(pi)
        val lead=store(c).getInt("lead",-1)
        val days=store(c).getString("next",null)?.split(",")
        if(lead !in 0..3 || days==null) return
        val m=minute(c).let { if(it in 0..1439) it else 540 }
        val now=System.currentTimeMillis()
        val at=days.mapNotNull { day ->
            val parts=day.split("-").mapNotNull { it.toIntOrNull() }
            if(parts.size!=3) null else Calendar.getInstance().apply {
                clear()
                set(parts[0],parts[1]-1,parts[2],m/60,m%60,0)
                add(Calendar.DATE,-lead)
            }
        }.firstOrNull { it.timeInMillis>now } ?: return
        if(Build.VERSION.SDK_INT>=26) c.getSystemService(NotificationManager::class.java)
            .createNotificationChannel(NotificationChannel(channel,say(c,"Мой день","My day"),NotificationManager.IMPORTANCE_DEFAULT))
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,at.timeInMillis,pi)
    }
}

class DailyReceiver:BroadcastReceiver() {
    override fun onReceive(c:Context,i:Intent) {
        val m=Daily.minute(c)
        Daily.schedule(c)
        if(i.action==Daily.soon) {
            val lead=Daily.store(c).getInt("lead",-1)
            if(lead !in 0..3 || !Daily.allowed(c)) return
            @Suppress("DEPRECATION")
            val b=if(Build.VERSION.SDK_INT>=26) Notification.Builder(c,Daily.channel) else Notification.Builder(c)
            try {
                c.getSystemService(NotificationManager::class.java).notify(43,b.setSmallIcon(R.drawable.ic_day)
                    .setContentTitle(Daily.say(c,"Мой день","My day")).setContentText(if(lead==0) Daily.say(c,"Сегодня дата по прогнозу. Загляните в календарь.","Today is a forecast date. Take a look at the calendar.") else Daily.say(c,"Скоро дата по прогнозу. Загляните в календарь.","A forecast date is near. Take a look at the calendar."))
                    .setVisibility(Notification.VISIBILITY_SECRET).setAutoCancel(true).setContentIntent(Daily.open(c)).build())
            } catch (_:SecurityException) { /* permission revoked */ }
            return
        }
        if(i.action!=Daily.fire || m !in 0..1439 || !Daily.allowed(c)) return
        val now=Calendar.getInstance()
        val elapsed=now.get(Calendar.HOUR_OF_DAY)*60+now.get(Calendar.MINUTE)-m
        if(elapsed !in 0..119) return
        val day=now.get(Calendar.YEAR)*1000+now.get(Calendar.DAY_OF_YEAR)
        if(Daily.store(c).getInt("last",-1)==day) return
        @Suppress("DEPRECATION")
        val builder=if(Build.VERSION.SDK_INT>=26) Notification.Builder(c,Daily.channel) else Notification.Builder(c)
        val message=builder.setSmallIcon(R.drawable.ic_day).setContentTitle(Daily.say(c,"Мой день","My day"))
            .setContentText(Daily.say(c,"Если удобно, уделите минуту себе.","If it suits you, take a minute for yourself."))
            .setVisibility(Notification.VISIBILITY_SECRET).setAutoCancel(true).setContentIntent(Daily.open(c)).build()
        try {
            c.getSystemService(NotificationManager::class.java).notify(42,message)
            Daily.store(c).edit().putInt("last",day).apply()
        } catch (_:SecurityException) { /* permission revoked */ }
    }
}

class DayWidget:AppWidgetProvider() {
    override fun onUpdate(c:Context, manager:AppWidgetManager, ids:IntArray) = refresh(c)
    companion object {
        fun refresh(c:Context) {
            val m=Daily.minute(c)
            val label=when {
                m<0 -> Daily.say(c,"Открыть NearHer","Open NearHer")
                !Daily.allowed(c) -> Daily.say(c,"Уведомления отключены","Notifications are off")
                else -> String.format(Locale.ROOT,Daily.say(c,"Напоминание · %02d:%02d","Reminder · %02d:%02d"),m/60,m%60)
            }
            val views=RemoteViews(c.packageName,R.layout.day_widget)
            views.setTextViewText(R.id.caption,label)
            views.setTextViewText(R.id.entry,Daily.say(c,"Запись","Entry"))
            views.setTextViewText(R.id.calendar,Daily.say(c,"Календарь","Calendar"))
            views.setOnClickPendingIntent(R.id.day,Daily.open(c))
            for ((id,action) in listOf(R.id.entry to "entry", R.id.calendar to "calendar")) {
                val intent=Intent(c,MainActivity::class.java).putExtra("nearherShortcut",action)
                    .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
                views.setOnClickPendingIntent(id,PendingIntent.getActivity(c,id,intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
            }
            AppWidgetManager.getInstance(c).updateAppWidget(ComponentName(c,DayWidget::class.java),views)
        }
    }
}
