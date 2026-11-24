package com.delearner.app;

import android.content.res.Configuration;
import android.os.Build;
import android.os.Bundle;
import android.util.Log;
import android.view.DisplayCutout;
import android.view.View;
import android.view.Window;
import android.view.WindowInsets;

import org.qtproject.qt.android.bindings.QtActivity;

public final class DLQtActivity extends QtActivity {
    private static final String LOG_TAG = "DELearnerSafeArea";
    private static DLQtActivity currentActivity;

    private static native void updateSafeAreaInsets(
            int top, int right, int bottom, int left);

    @Override
    public void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        currentActivity = this;
        configureEdgeToEdge(getWindow());
        installInsetsListener();
    }

    @Override
    protected void onResume() {
        super.onResume();
        requestSafeAreaInsets();
    }

    @Override
    public void onConfigurationChanged(Configuration configuration) {
        super.onConfigurationChanged(configuration);
        requestSafeAreaInsets();
    }

    @Override
    protected void onDestroy() {
        if (currentActivity == this) {
            currentActivity = null;
        }
        super.onDestroy();
    }

    @Override
    public void onWindowFocusChanged(boolean hasFocus) {
        super.onWindowFocusChanged(hasFocus);
        if (hasFocus) {
            requestSafeAreaInsets();
        }
    }

    public static void requestSafeAreaInsets() {
        final DLQtActivity activity = currentActivity;
        if (activity == null) {
            return;
        }
        activity.runOnUiThread(() ->
                activity.getWindow().getDecorView().requestApplyInsets());
    }

    @SuppressWarnings("deprecation")
    private static void configureEdgeToEdge(Window window) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.setDecorFitsSystemWindows(false);
            return;
        }

        window.getDecorView().setSystemUiVisibility(
                View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                        | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                        | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
    }

    @SuppressWarnings("deprecation")
    private void installInsetsListener() {
        getWindow().getDecorView().setOnApplyWindowInsetsListener((view, insets) -> {
            int top = insets.getSystemWindowInsetTop();
            int right = insets.getSystemWindowInsetRight();
            int bottom = insets.getSystemWindowInsetBottom();
            int left = insets.getSystemWindowInsetLeft();

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                final DisplayCutout cutout = insets.getDisplayCutout();
                if (cutout != null) {
                    top = Math.max(top, cutout.getSafeInsetTop());
                    right = Math.max(right, cutout.getSafeInsetRight());
                    bottom = Math.max(bottom, cutout.getSafeInsetBottom());
                    left = Math.max(left, cutout.getSafeInsetLeft());
                }
            }

            Log.i(LOG_TAG, "insets_px top=" + top + " right=" + right
                    + " bottom=" + bottom + " left=" + left);
            updateSafeAreaInsets(top, right, bottom, left);
            return insets;
        });
        requestSafeAreaInsets();
    }
}
