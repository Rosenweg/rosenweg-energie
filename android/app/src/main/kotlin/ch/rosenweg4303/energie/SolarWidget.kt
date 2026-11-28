// SPDX-License-Identifier: GPL-3.0-or-later
package ch.rosenweg4303.energie

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.concurrent.thread
import kotlin.math.abs
import kotlin.math.roundToInt

/**
 * Widget „Solar jetzt“ (Entscheid E8 b): Produktion, Einspeisung bzw. Bezug
 * und Eigenverbrauch der Solaranlage. Offene Daten, ohne Anmeldung: das
 * Widget fragt selbst `/api/energy/anlagen` und die Live-Abfrage der ersten
 * Anlage ab (nichts fest auf Haus 9). Android aktualisiert hoechstens alle
 * 30 Minuten; Antippen oeffnet die App, „↻“ fragt sofort neu.
 */
class SolarWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val ergebnis = goAsync()
        thread(name = "solar-widget") {
            try {
                val text = abfragen()
                for (id in ids) manager.updateAppWidget(id, ansicht(context, text))
            } finally {
                ergebnis.finish()
            }
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == NEU) {
            val m = AppWidgetManager.getInstance(context)
            onUpdate(context, m, m.getAppWidgetIds(ComponentName(context, SolarWidget::class.java)))
        }
    }

    private data class Stand(val titel: String, val produktion: String, val netz: String, val eigen: String, val zeit: String)

    private fun holen(pfad: String): String {
        val c = URL(API + pfad).openConnection() as HttpURLConnection
        c.connectTimeout = 10000
        c.readTimeout = 10000
        c.setRequestProperty("Accept", "application/json")
        try {
            if (c.responseCode !in 200..299) throw IllegalStateException("HTTP ${c.responseCode}")
            return c.inputStream.bufferedReader().use { it.readText() }
        } finally {
            c.disconnect()
        }
    }

    private fun abfragen(): Stand? = try {
        val anlagen = JSONArray(holen("/api/energy/anlagen"))
        var anlage: JSONObject? = null
        for (i in 0 until anlagen.length()) {
            val a = anlagen.getJSONObject(i)
            if (!a.isNull("live")) { anlage = a; break }
        }
        if (anlage == null) null else {
            val s = JSONObject(holen(anlage.getString("live")))
            val p = s.optDouble("production_w", 0.0)
            val g = s.optDouble("grid_w", 0.0)
            Stand(
                titel = anlage.optString("name", "Solaranlage"),
                produktion = leistung(p),
                netz = if (g < 0) "Einspeisung ${leistung(-g)}" else "Bezug ${leistung(g)}",
                eigen = "Eigenverbrauch ${s.optInt("self_pct", 0)} %",
                zeit = SimpleDateFormat("HH:mm", Locale.GERMAN).format(Date()),
            )
        }
    } catch (e: Exception) {
        null
    }

    private fun ansicht(context: Context, s: Stand?): RemoteViews {
        val v = RemoteViews(context.packageName, R.layout.solar_widget)
        if (s == null) {
            v.setTextViewText(R.id.solar_wert, "–")
            v.setTextViewText(R.id.solar_netz, "Keine Verbindung")
            v.setTextViewText(R.id.solar_eigen, "")
        } else {
            v.setTextViewText(R.id.solar_titel, s.titel)
            v.setTextViewText(R.id.solar_wert, s.produktion)
            v.setTextViewText(R.id.solar_netz, s.netz)
            v.setTextViewText(R.id.solar_eigen, "${s.eigen} · ${s.zeit}")
        }
        val oeffnen = PendingIntent.getActivity(
            context, 0,
            Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        v.setOnClickPendingIntent(R.id.solar_wurzel, oeffnen)
        val neu = PendingIntent.getBroadcast(
            context, 1,
            Intent(context, SolarWidget::class.java).setAction(NEU),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        v.setOnClickPendingIntent(R.id.solar_neu, neu)
        return v
    }

    companion object {
        private const val API = "https://rosenweg4303.ch"
        private const val NEU = "ch.rosenweg4303.energie.SOLAR_NEU"

        fun leistung(w: Double): String = if (abs(w) >= 1000) {
            String.format(Locale.US, "%.2f kW", w / 1000)
        } else {
            "${w.roundToInt()} W"
        }
    }
}
