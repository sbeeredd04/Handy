package com.handy.keyboard;

import android.Manifest;
import android.content.Context;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.os.Build;
import android.speech.SpeechRecognizer;

final class KeyboardSettings {
    static final String LAPTOP_MODE = "laptop_mode";
    static final String PAIRING = "pairing";

    private KeyboardSettings() {}

    static SharedPreferences get(Context context) {
        return context.getSharedPreferences("keyboard", Context.MODE_PRIVATE);
    }

    static boolean hasMicrophone(Context context) {
        return context.checkSelfPermission(Manifest.permission.RECORD_AUDIO)
                == PackageManager.PERMISSION_GRANTED;
    }

    static boolean hasLocalRecognizer(Context context) {
        return Build.VERSION.SDK_INT >= Build.VERSION_CODES.S
                && SpeechRecognizer.isOnDeviceRecognitionAvailable(context);
    }
}
