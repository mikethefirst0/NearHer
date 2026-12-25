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
    fun store(c:Context) = c.getSharedPreferences("daily",Context.MODE_PRIVATE)
    fun minute(c:Context) = store(c).getInt("minute",-1)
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
            if(Build.VERSION.SDK_INT>=26) n.createNotificationChannel(NotificationChannel(channel,"Мой день",NotificationManager.IMPORTANCE_DEFAULT))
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
        DayWidget.refresh(c)
    }
}

class DailyReceiver:BroadcastReceiver() {
    override fun onReceive(c:Context,i:Intent) {
        val m=Daily.minute(c)
        Daily.schedule(c)
        if(i.action!=Daily.fire || m !in 0..1439 || !Daily.allowed(c)) return
        val now=Calendar.getInstance()
        val elapsed=now.get(Calendar.HOUR_OF_DAY)*60+now.get(Calendar.MINUTE)-m
        if(elapsed !in 0..119) return
        val day=now.get(Calendar.YEAR)*1000+now.get(Calendar.DAY_OF_YEAR)
        if(Daily.store(c).getInt("last",-1)==day) return
        @Suppress("DEPRECATION")
        val builder=if(Build.VERSION.SDK_INT>=26) Notification.Builder(c,Daily.channel) else Notification.Builder(c)
        val message=builder.setSmallIcon(R.drawable.ic_day).setContentTitle("Мой день")
            .setContentText("Если удобно, уделите минуту себе.")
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
                m<0 -> "Открыть NearHer"
                !Daily.allowed(c) -> "Уведомления отключены"
                else -> String.format(Locale.ROOT,"Напоминание · %02d:%02d",m/60,m%60)
            }
            val views=RemoteViews(c.packageName,R.layout.day_widget)
            views.setTextViewText(R.id.caption,label)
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
