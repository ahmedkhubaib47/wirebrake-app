package com.wirebrake.app

import android.app.PendingIntent
import android.app.StatusBarManager
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import android.service.quicksettings.TileService
import android.widget.RemoteViews

/**
 * "Help me now" from outside the app: a home screen button and a quick
 * settings tile. Both only open a screen. They read and send nothing.
 */
internal object HelpEntry {
    const val HELP = "/help"

    /** Screens another part of Android may open. Anything else is ignored. */
    private val ROUTES = setOf(HELP, "/brake", "/before", "/recovery", "/paid", FamilyWatch.ROUTE, Reminders.ROUTE)

    fun routeFrom(intent: Intent?): String? = try {
        allowed(intent?.getStringExtra("route"))
    } catch (_: RuntimeException) {
        null
    }

    fun allowed(route: String?): String? = route?.takeIf { it in ROUTES }

    fun intent(context: Context, route: String = HELP): Intent = Intent(context, MainActivity::class.java)
        .setAction(Intent.ACTION_VIEW)
        .putExtra("route", route)
        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)

    fun pending(context: Context): PendingIntent = PendingIntent.getActivity(
        context,
        1,
        intent(context),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    /** Asks Android to offer the home screen button. */
    fun offerWidget(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < 26) return false
        val widgets = context.getSystemService(AppWidgetManager::class.java) ?: return false
        if (!widgets.isRequestPinAppWidgetSupported) return false
        return widgets.requestPinAppWidget(ComponentName(context, HelpWidget::class.java), null, null)
    }

    /** Asks Android to offer the quick settings tile. */
    fun offerTile(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < 33) return false
        val bar = context.getSystemService(StatusBarManager::class.java) ?: return false
        bar.requestAddTileService(
            ComponentName(context, HelpTileService::class.java),
            context.getString(R.string.help_now),
            Icon.createWithResource(context, R.drawable.ic_help_tile),
            context.mainExecutor,
        ) { }
        return true
    }
}

class HelpWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val views = RemoteViews(context.packageName, R.layout.help_widget)
        views.setOnClickPendingIntent(R.id.help_widget_button, HelpEntry.pending(context))
        manager.updateAppWidget(ids, views)
    }
}

class HelpTileService : TileService() {
    override fun onClick() {
        super.onClick()
        // From the lock screen, Android asks for the PIN first.
        if (isLocked) unlockAndRun { open() } else open()
    }

    private fun open() {
        if (Build.VERSION.SDK_INT >= 34) {
            startActivityAndCollapse(HelpEntry.pending(this))
        } else {
            @Suppress("DEPRECATION", "StartActivityAndCollapseDeprecated")
            startActivityAndCollapse(HelpEntry.intent(this))
        }
    }
}
