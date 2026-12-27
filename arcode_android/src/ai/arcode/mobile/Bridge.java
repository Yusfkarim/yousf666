package ai.arcode.mobile;

import android.app.Activity;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.os.Build;
import android.webkit.JavascriptInterface;
import android.webkit.WebView;
import android.widget.Toast;

import org.json.JSONObject;

/**
 * The narrow native surface the web UI may call. Everything app-specific lives
 * in JavaScript; this bridge only does what a WebView cannot: HTTP with stream
 * reading, persistence, clipboard and toasts.
 */
public class Bridge {
    private final Activity activity;
    private final WebView web;
    private final Store store;
    private final Net net;

    public Bridge(Activity activity, WebView web) {
        this.activity = activity;
        this.web = web;
        this.store = new Store(activity);
        this.net = new Net(this);
    }

    /** Sends an event back into the web layer. */
    void emit(final String type, final String payload) {
        final String script = "window.arcodeEmit && window.arcodeEmit("
                + JSONObject.quote(type) + "," + JSONObject.quote(payload) + ")";
        activity.runOnUiThread(new Runnable() {
            @Override
            public void run() {
                try {
                    web.evaluateJavascript(script, null);
                } catch (Throwable ignored) {
                    // The WebView may be gone while a request is still running.
                }
            }
        });
    }

    @JavascriptInterface
    public String loadState() {
        return store.load();
    }

    @JavascriptInterface
    public void saveState(String json) {
        store.save(json);
    }

    @JavascriptInterface
    public void request(String id, String method, String url, String headersJson, String body) {
        net.request(id, method, url, headersJson, body);
    }

    @JavascriptInterface
    public void stream(String id, String method, String url, String headersJson, String body) {
        net.stream(id, method, url, headersJson, body);
    }

    @JavascriptInterface
    public void abort(String id) {
        net.abort(id);
    }

    @JavascriptInterface
    public String info() {
        JSONObject out = new JSONObject();
        try {
            out.put("version", Config.VERSION);
            out.put("sdk", Build.VERSION.SDK_INT);
            out.put("device", (Build.MANUFACTURER + " " + Build.MODEL).trim());
        } catch (Throwable ignored) {
            // Never let diagnostics break the bridge.
        }
        return out.toString();
    }

    @JavascriptInterface
    public void copy(final String text) {
        activity.runOnUiThread(new Runnable() {
            @Override
            public void run() {
                try {
                    ClipboardManager manager =
                            (ClipboardManager) activity.getSystemService(Context.CLIPBOARD_SERVICE);
                    if (manager != null) {
                        manager.setPrimaryClip(ClipData.newPlainText("arcode", text));
                    }
                } catch (Throwable ignored) {
                    // Clipboard access can be denied by the OS; ignore quietly.
                }
            }
        });
    }

    @JavascriptInterface
    public void toast(final String text) {
        activity.runOnUiThread(new Runnable() {
            @Override
            public void run() {
                try {
                    Toast.makeText(activity, text, Toast.LENGTH_SHORT).show();
                } catch (Throwable ignored) {
                    // Toasts are best effort only.
                }
            }
        });
    }

    @JavascriptInterface
    public void finish() {
        activity.runOnUiThread(new Runnable() {
            @Override
            public void run() {
                activity.finish();
            }
        });
    }

    void shutdown() {
        net.shutdown();
    }
}
