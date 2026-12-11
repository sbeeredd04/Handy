package com.handy.keyboard;

import android.Manifest;
import android.app.AlertDialog;
import android.content.pm.PackageManager;
import android.content.Intent;
import android.content.SharedPreferences;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.provider.Settings;
import android.view.View;
import android.view.WindowInsets;
import android.view.inputmethod.InputMethodInfo;
import android.view.inputmethod.InputMethodManager;
import android.widget.Button;
import android.widget.EditText;
import android.widget.RadioGroup;
import android.widget.TextView;

import androidx.activity.ComponentActivity;
import androidx.activity.result.ActivityResultLauncher;

import com.journeyapps.barcodescanner.ScanContract;
import com.journeyapps.barcodescanner.ScanOptions;

public final class SetupActivity extends ComponentActivity {
    private final ActivityResultLauncher<ScanOptions> scanner = registerForActivityResult(new ScanContract(),
            result -> onPairingScanned(result.getContents()));
    private static final int RECORD_PERMISSION = 1;
    private static final String ASKED_FOR_MIC = "asked_for_mic";
    private SharedPreferences preferences;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        setContentView(R.layout.setup);
        if (Build.VERSION.SDK_INT >= 35) {
            findViewById(R.id.screen).setOnApplyWindowInsetsListener((view, insets) -> {
                android.graphics.Insets padding = insets.getInsets(WindowInsets.Type.systemBars()
                        | WindowInsets.Type.displayCutout() | WindowInsets.Type.ime());
                view.setPadding(padding.left, padding.top, padding.right, padding.bottom);
                return insets;
            });
        }
        preferences = KeyboardSettings.get(this);
        findViewById(R.id.mic).setOnClickListener(v -> allowMicrophone());
        findViewById(R.id.enable).setOnClickListener(v ->
                startActivity(new Intent(Settings.ACTION_INPUT_METHOD_SETTINGS)));
        findViewById(R.id.choose).setOnClickListener(v ->
                getSystemService(InputMethodManager.class).showInputMethodPicker());

        RadioGroup modes = findViewById(R.id.modes);
        modes.check(preferences.getBoolean(KeyboardSettings.LAPTOP_MODE, false) ? R.id.laptop : R.id.phone);
        modes.setOnCheckedChangeListener((group, id) -> {
            preferences.edit().putBoolean(KeyboardSettings.LAPTOP_MODE, id == R.id.laptop).apply();
            showMode();
        });
        findViewById(R.id.scan).setOnClickListener(v -> scanner.launch(new ScanOptions()
                .setDesiredBarcodeFormats(ScanOptions.QR_CODE)
                .setBeepEnabled(false)
                .setBarcodeImageEnabled(false)
                .setOrientationLocked(false)
                .setPrompt(getString(R.string.scan_prompt))));
        findViewById(R.id.save).setOnClickListener(v -> savePairing());
        findViewById(R.id.forget).setOnClickListener(v -> {
            preferences.edit().remove(KeyboardSettings.PAIRING).apply();
            ((EditText) findViewById(R.id.pairing)).setText(null);
            showMode();
        });
    }

    @Override
    protected void onResume() {
        super.onResume();
        refreshSetup();
    }

    @Override
    public void onWindowFocusChanged(boolean hasFocus) {
        super.onWindowFocusChanged(hasFocus);
        if (hasFocus) refreshSetup();
    }

    private void refreshSetup() {
        boolean allowed = KeyboardSettings.hasMicrophone(this);
        Button microphone = findViewById(R.id.mic);
        microphone.setEnabled(!allowed);
        microphone.setText(allowed ? R.string.allowed_mic : R.string.allow_mic);

        boolean enabled = false;
        for (InputMethodInfo method : getSystemService(InputMethodManager.class).getEnabledInputMethodList()) {
            if (method.getPackageName().equals(getPackageName())) {
                enabled = true;
                break;
            }
        }
        Button enable = findViewById(R.id.enable);
        enable.setText(enabled ? R.string.enabled_keyboard : R.string.enable_keyboard);
        enable.setEnabled(!enabled);
        findViewById(R.id.choose).setEnabled(enabled);
        showMode();
    }

    private void allowMicrophone() {
        if (preferences.getBoolean(ASKED_FOR_MIC, false)
                && !shouldShowRequestPermissionRationale(Manifest.permission.RECORD_AUDIO)) {
            startActivity(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.fromParts("package", getPackageName(), null)));
        } else {
            requestPermissions(new String[] {Manifest.permission.RECORD_AUDIO}, RECORD_PERMISSION);
        }
    }

    @Override
    public void onRequestPermissionsResult(int request, String[] permissions, int[] results) {
        super.onRequestPermissionsResult(request, permissions, results);
        if (request == RECORD_PERMISSION && results.length > 0) {
            preferences.edit().putBoolean(ASKED_FOR_MIC, true).apply();
            refreshSetup();
        }
    }

    private void showMode() {
        boolean laptop = preferences.getBoolean(KeyboardSettings.LAPTOP_MODE, false);
        String pairing = preferences.getString(KeyboardSettings.PAIRING, "");
        boolean saved = LaptopSession.validPairing(pairing);
        findViewById(R.id.pair_controls).setVisibility(laptop ? View.VISIBLE : View.GONE);
        findViewById(R.id.forget).setVisibility(saved ? View.VISIBLE : View.GONE);
        findViewById(R.id.pairing).setVisibility(saved ? View.GONE : View.VISIBLE);
        boolean canScan = getPackageManager().hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY);
        findViewById(R.id.scan).setVisibility(!saved && canScan ? View.VISIBLE : View.GONE);
        findViewById(R.id.save).setVisibility(saved ? View.GONE : View.VISIBLE);
        TextView detail = findViewById(R.id.mode_detail);
        if (laptop) {
            detail.setText(saved ? getString(R.string.saved_laptop, Uri.parse(pairing).getAuthority())
                    : getString(R.string.laptop_detail));
        } else {
            detail.setText(KeyboardSettings.hasLocalRecognizer(this)
                    ? R.string.phone_detail : R.string.phone_unavailable);
        }
    }

    private void onPairingScanned(String value) {
        if (value == null) return;
        EditText field = findViewById(R.id.pairing);
        if (!LaptopSession.validPairing(value)) {
            field.setText(null);
            field.setError(getString(R.string.invalid_pairing));
            return;
        }
        field.setError(null);
        new AlertDialog.Builder(this)
                .setMessage(getString(R.string.confirm_host, Uri.parse(value).getAuthority()))
                .setNegativeButton(R.string.cancel, null)
                .setPositiveButton(R.string.save_pairing, (dialog, which) -> {
                    field.setText(value);
                    savePairing();
                })
                .show();
    }

    private void savePairing() {
        EditText input = findViewById(R.id.pairing);
        String value = input.getText().toString().trim();
        if (!LaptopSession.validPairing(value)) {
            input.setError(getString(R.string.invalid_pairing));
            return;
        }
        preferences.edit().putString(KeyboardSettings.PAIRING, value).apply();
        input.setText(null);
        getSystemService(InputMethodManager.class).hideSoftInputFromWindow(input.getWindowToken(), 0);
        showMode();
    }
}
