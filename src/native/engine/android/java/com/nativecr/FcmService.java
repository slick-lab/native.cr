
package com.nativecr;

import android.util.Log;
import android.os.Handler;
import android.os.Looper;

import java.util.Map;

public class FcmService extends com.google.firebase.messaging.FirebaseMessagingService {

    private static final String TAG = "NativeCR.FCM";

    private static final Handler MAIN =
        new Handler(Looper.getMainLooper());

    private static void postToNative(Runnable runnable) {
        MAIN.post(runnable);
    }

    // Called when Firebase generates a new registration token.
    @Override
    public void onNewToken(final String token) {
        super.onNewToken(token);

        final String safeToken = token != null ? token : "";

        Log.d(TAG, "New FCM token received");

        PushManager.storeToken(safeToken);

        postToNative(new Runnable() {
            @Override
            public void run() {
                try {
                    nativeOnTokenRefresh(safeToken);
                } catch (UnsatisfiedLinkError e) {
                    Log.w(TAG, "Native library not ready: " + e.getMessage());
                } catch (Exception e) {
                    Log.e(TAG, "Token callback error: " + e.getMessage());
                }
            }
        });
    }

    // Called when a push message arrives while the app is in the foreground.
    @Override
    public void onMessageReceived(
            com.google.firebase.messaging.RemoteMessage message) {

        super.onMessageReceived(message);

        String title = "";
        String body = "";

        com.google.firebase.messaging.RemoteMessage.Notification notification =
            message.getNotification();

        if (notification != null) {
            title = notification.getTitle() != null
                ? notification.getTitle() : "";

            body = notification.getBody() != null
                ? notification.getBody() : "";
        }

        // Build JSON payload from Firebase data.
        StringBuilder json = new StringBuilder("{");

        boolean first = true;

        for (Map.Entry<String, String> entry :
                message.getData().entrySet()) {

            if (!first) {
                json.append(",");
            }

            json.append("\"")
                .append(escapeJson(entry.getKey()))
                .append("\":\"")
                .append(escapeJson(entry.getValue()))
                .append("\"");

            first = false;
        }

        json.append("}");

        // Make captured variables final for Java 8.
        final String callbackTitle = title;
        final String callbackBody = body;
        final String callbackPayload = json.toString();

        Log.d(TAG, "Message received: " + callbackTitle);

        // Show a local notification for foreground messages.
        if (!callbackTitle.isEmpty() || !callbackBody.isEmpty()) {

            NotificationHelper.showNotification(
                (int) System.currentTimeMillis(),
                "default",
                callbackTitle,
                callbackBody,
                null,
                null,
                null,
                0,
                androidx.core.app.NotificationCompat.PRIORITY_HIGH,
                true,
                null,
                true,
                0,
                callbackPayload,
                false,
                ""
            );
        }

        // Send message to Crystal on the main thread.
        postToNative(new Runnable() {
            @Override
            public void run() {
                try {
                    nativeOnMessageReceived(
                        callbackTitle,
                        callbackBody,
                        callbackPayload
                    );
                } catch (UnsatisfiedLinkError e) {
                    Log.w(TAG, "Native library not ready: " + e.getMessage());
                } catch (Exception e) {
                    Log.e(TAG, "Message callback error: " + e.getMessage());
                }
            }
        });
    }

    // Escape JSON strings correctly.
    private static String escapeJson(String value) {
        if (value == null) {
            return "";
        }

        StringBuilder result = new StringBuilder();

        for (int i = 0; i < value.length(); i++) {
            char c = value.charAt(i);

            switch (c) {
                case '"':
                    result.append("\\\"");
                    break;

                case '\\':
                    result.append("\\\\");
                    break;

                case '\b':
                    result.append("\\b");
                    break;

                case '\f':
                    result.append("\\f");
                    break;

                case '\n':
                    result.append("\\n");
                    break;

                case '\r':
                    result.append("\\r");
                    break;

                case '\t':
                    result.append("\\t");
                    break;

                default:
                    if (c < 0x20) {
                        result.append(String.format("\\u%04x", (int) c));
                    } else {
                        result.append(c);
                    }
            }
        }

        return result.toString();
    }

    // Crystal native callbacks.
    private static native void nativeOnTokenRefresh(String token);

    private static native void nativeOnMessageReceived(
        String title,
        String body,
        String payload
    );
}
