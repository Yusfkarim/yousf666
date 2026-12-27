package ai.arcode.mobile;

import org.json.JSONObject;

import java.io.BufferedReader;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.Collections;
import java.util.HashMap;
import java.util.Iterator;
import java.util.Map;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * Runs HTTP work off the UI thread.
 *
 * Two shapes are supported: {@link #request} returns the whole body once, and
 * {@link #stream} forwards every response line while it arrives so the web
 * layer can parse Server-Sent Events itself.
 */
public class Net {
    private static final int CONNECT_TIMEOUT_MS = 25000;
    private static final int READ_TIMEOUT_MS = 300000;

    private final Bridge bridge;
    private final ExecutorService pool = Executors.newCachedThreadPool();
    private final Map<String, HttpURLConnection> active =
            Collections.synchronizedMap(new HashMap<String, HttpURLConnection>());

    Net(Bridge bridge) {
        this.bridge = bridge;
    }

    void request(final String id, final String method, final String url,
                 final String headersJson, final String body) {
        pool.execute(new Runnable() {
            @Override
            public void run() {
                HttpURLConnection connection = null;
                try {
                    connection = open(method, url, headersJson, body);
                    active.put(id, connection);
                    int status = connection.getResponseCode();
                    InputStream stream = status >= 400
                            ? connection.getErrorStream()
                            : connection.getInputStream();
                    String text = stream == null ? "" : readAll(stream);
                    JSONObject out = new JSONObject();
                    out.put("id", id);
                    out.put("kind", "response");
                    out.put("status", status);
                    out.put("body", text);
                    bridge.emit("net", out.toString());
                } catch (Throwable error) {
                    emitError(id, error);
                } finally {
                    active.remove(id);
                    if (connection != null) connection.disconnect();
                }
            }
        });
    }

    void stream(final String id, final String method, final String url,
                final String headersJson, final String body) {
        pool.execute(new Runnable() {
            @Override
            public void run() {
                HttpURLConnection connection = null;
                try {
                    connection = open(method, url, headersJson, body);
                    active.put(id, connection);
                    int status = connection.getResponseCode();
                    if (status >= 400) {
                        InputStream error = connection.getErrorStream();
                        String text = error == null ? "" : readAll(error);
                        JSONObject out = new JSONObject();
                        out.put("id", id);
                        out.put("kind", "error");
                        out.put("status", status);
                        out.put("body", text);
                        bridge.emit("net", out.toString());
                        return;
                    }
                    InputStream input = connection.getInputStream();
                    BufferedReader reader =
                            new BufferedReader(new InputStreamReader(input, "UTF-8"));
                    JSONObject opened = new JSONObject();
                    opened.put("id", id);
                    opened.put("kind", "open");
                    opened.put("status", status);
                    bridge.emit("net", opened.toString());

                    String line;
                    while ((line = reader.readLine()) != null) {
                        JSONObject event = new JSONObject();
                        event.put("id", id);
                        event.put("kind", "line");
                        event.put("line", line);
                        bridge.emit("net", event.toString());
                    }
                    JSONObject end = new JSONObject();
                    end.put("id", id);
                    end.put("kind", "end");
                    bridge.emit("net", end.toString());
                } catch (Throwable error) {
                    emitError(id, error);
                } finally {
                    active.remove(id);
                    if (connection != null) connection.disconnect();
                }
            }
        });
    }

    void abort(String id) {
        HttpURLConnection connection = active.remove(id);
        if (connection != null) {
            try {
                connection.disconnect();
            } catch (Throwable ignored) {
                // Disconnecting an already closed connection is harmless.
            }
        }
    }

    void shutdown() {
        for (HttpURLConnection connection : active.values()) {
            try {
                connection.disconnect();
            } catch (Throwable ignored) {
                // Best effort during teardown.
            }
        }
        active.clear();
        pool.shutdownNow();
    }

    private HttpURLConnection open(String method, String url, String headersJson,
                                   String body) throws IOException {
        URL target = new URL(url);
        HttpURLConnection connection = (HttpURLConnection) target.openConnection();
        connection.setRequestMethod(
                method == null || method.isEmpty() ? "GET" : method.toUpperCase());
        connection.setConnectTimeout(CONNECT_TIMEOUT_MS);
        connection.setReadTimeout(READ_TIMEOUT_MS);
        connection.setInstanceFollowRedirects(true);
        connection.setRequestProperty("Accept-Encoding", "identity");
        connection.setRequestProperty("User-Agent", "ArcodeMobile/" + Config.VERSION);

        if (headersJson != null && headersJson.length() > 0) {
            try {
                JSONObject headers = new JSONObject(headersJson);
                Iterator<String> keys = headers.keys();
                while (keys.hasNext()) {
                    String key = keys.next();
                    Object value = headers.get(key);
                    if (value != null) connection.setRequestProperty(key, String.valueOf(value));
                }
            } catch (Throwable ignored) {
                // Malformed header maps fall back to the defaults above.
            }
        }

        if (body != null) {
            connection.setDoOutput(true);
            connection.setRequestProperty("Content-Type", "application/json; charset=utf-8");
            byte[] payload = body.getBytes("UTF-8");
            connection.setFixedLengthStreamingMode(payload.length);
            OutputStream output = connection.getOutputStream();
            output.write(payload);
            output.flush();
            output.close();
        }
        return connection;
    }

    private static String readAll(InputStream stream) throws IOException {
        try {
            ByteArrayOutputStream buffer = new ByteArrayOutputStream();
            byte[] chunk = new byte[8192];
            int read;
            while ((read = stream.read(chunk)) != -1) {
                buffer.write(chunk, 0, read);
            }
            return new String(buffer.toByteArray(), "UTF-8");
        } finally {
            try {
                stream.close();
            } catch (Throwable ignored) {
                // Nothing useful to do.
            }
        }
    }

    private void emitError(String id, Throwable error) {
        try {
            JSONObject out = new JSONObject();
            out.put("id", id);
            out.put("kind", "error");
            String message = error.getMessage();
            out.put("body", message == null ? error.toString() : message);
            bridge.emit("net", out.toString());
        } catch (Throwable ignored) {
            // If even the error envelope fails there is nothing left to report.
        }
    }
}
