package ai.arcode.mobile;

import android.content.Context;
import android.content.SharedPreferences;

/** Persists the whole UI state as one JSON document in app-private storage. */
public class Store {
    private static final String PREFS = "arcode.state";
    private static final String KEY = "document";

    private final SharedPreferences preferences;

    Store(Context context) {
        preferences = context.getApplicationContext()
                .getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }

    String load() {
        try {
            String stored = preferences.getString(KEY, "");
            return stored == null ? "" : stored;
        } catch (Throwable ignored) {
            return "";
        }
    }

    void save(String json) {
        if (json == null) return;
        try {
            preferences.edit().putString(KEY, json).apply();
        } catch (Throwable ignored) {
            // A full disk must not crash the app.
        }
    }
}
