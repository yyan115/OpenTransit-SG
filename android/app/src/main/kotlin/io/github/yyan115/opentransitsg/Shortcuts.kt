package io.github.yyan115.opentransitsg

import android.content.Context
import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon

/** Favourite stops on the launcher icon. */
object Shortcuts {
    fun set(context: Context, stops: Map<*, *>) {
        val manager = context.getSystemService(ShortcutManager::class.java)
        manager.dynamicShortcuts =
            stops.entries.take(manager.maxShortcutCountPerActivity).map { (code, name) ->
                ShortcutInfo.Builder(context, code.toString())
                    .setShortLabel(name.toString())
                    .setIcon(Icon.createWithResource(context, R.drawable.ic_bus))
                    .setIntent(
                        Intent(context, MainActivity::class.java)
                            .setAction(Intent.ACTION_VIEW)
                            .putExtra(MainActivity.EXTRA_STOP, code.toString()),
                    )
                    .build()
            }
    }
}
