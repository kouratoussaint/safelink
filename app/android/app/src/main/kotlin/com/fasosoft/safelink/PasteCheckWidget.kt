package com.fasosoft.safelink

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.os.Build
import android.widget.RemoteViews

/**
 * Widget « Coller et vérifier » de l'écran d'accueil (issue #80).
 *
 * Même chemin que la tuile du volet (ADR 0014) : le toucher ouvre le panneau
 * rapide ([QuickCheckActivity], ADR 0015), qui lit le texte copié une fois
 * au premier plan. Le widget ne lit rien, ne garde rien et n'a pas de mise à
 * jour périodique.
 */
class PasteCheckWidget : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        manager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val views = views(context)
        for (id in appWidgetIds) manager.updateAppWidget(id, views)
    }

    companion object {
        private fun views(context: Context): RemoteViews =
            RemoteViews(context.packageName, R.layout.widget_coller).apply {
                setOnClickPendingIntent(
                    R.id.widget_root,
                    PendingIntent.getActivity(
                        context,
                        0,
                        QuickCheckActivity.intent(context),
                        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                    ),
                )
            }

        /** L'écran d'accueil sait proposer l'ajout du widget (Android 8 et plus). */
        fun canPin(context: Context): Boolean =
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                context.getSystemService(AppWidgetManager::class.java)
                    ?.isRequestPinAppWidgetSupported == true

        /**
         * Demande à l'écran d'accueil d'ajouter le widget ; `true` si la
         * demande a été montrée (l'utilisateur confirme ensuite).
         */
        fun pin(context: Context): Boolean {
            if (!canPin(context)) return false
            return context.getSystemService(AppWidgetManager::class.java)
                .requestPinAppWidget(
                    ComponentName(context, PasteCheckWidget::class.java),
                    null,
                    null,
                )
        }
    }
}
