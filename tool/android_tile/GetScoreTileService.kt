package __PACKAGE__

import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService

/** The "9etScore" button in the phone's quick settings panel. One tap opens the app. */
class GetScoreTileService : TileService() {
    // A tile the service never sets is shown dimmed and cannot be tapped, so set it
    // at every chance: when it is added, when the panel opens, and after a tap.
    private fun ready() {
        try {
            val tile = qsTile ?: return
            tile.state = Tile.STATE_ACTIVE
            tile.updateTile()
        } catch (_: Exception) {
        }
    }

    override fun onTileAdded() = ready()

    override fun onStartListening() = ready()

    override fun onClick() {
        val launch = packageManager.getLaunchIntentForPackage(packageName) ?: return
        launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (Build.VERSION.SDK_INT >= 34) {
            val pending = PendingIntent.getActivity(
                this, 0, launch,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            startActivityAndCollapse(pending)
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(launch)
        }
    }
}
