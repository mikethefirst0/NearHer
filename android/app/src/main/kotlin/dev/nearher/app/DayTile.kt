package dev.nearher.app

import android.annotation.SuppressLint
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService

// Neutral Quick Settings tile: opens today's diary entry, shows no data itself.
class DayTile:TileService() {
    override fun onStartListening() {
        super.onStartListening()
        val tile=qsTile ?: return
        tile.state=Tile.STATE_INACTIVE
        tile.label=Daily.say(this,"Заметка дня","Day note")
        tile.updateTile()
    }

    @SuppressLint("StartActivityAndCollapseDeprecated")
    private fun launch() {
        val intent=Intent(this,MainActivity::class.java).putExtra("nearherShortcut","entry")
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        if(Build.VERSION.SDK_INT>=34) startActivityAndCollapse(PendingIntent.getActivity(this,44,intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
        else @Suppress("DEPRECATION") startActivityAndCollapse(intent)
    }

    override fun onClick() {
        super.onClick()
        if(isLocked) unlockAndRun { launch() } else launch()
    }
}