package com.handy.keyboard;

import androidx.annotation.RequiresApi;
import android.content.Intent;
import android.content.SharedPreferences;
import android.inputmethodservice.InputMethodService;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.speech.RecognitionListener;
import android.speech.RecognizerIntent;
import android.speech.SpeechRecognizer;
import android.text.InputType;
import android.view.KeyEvent;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowInsets;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.InputConnection;
import android.view.inputmethod.InputMethodManager;
import android.widget.Button;
import android.widget.TextView;

import java.util.ArrayList;

public final class HandyKeyboard extends InputMethodService {
    private enum Phase { IDLE, LISTENING, TRANSCRIBING }
    private static final long RECORD_LIMIT_MS = 60_000;
    private static final long RESULT_LIMIT_MS = 150_000;

    private View keyboard;
    private Phase phase = Phase.IDLE;
    private long generation;
    private InputConnection destination;
    private SpeechRecognizer phone;
    private LaptopSession laptop;
    private final Handler timer = new Handler(Looper.getMainLooper());
    private final Runnable stopRecording = this::finishRecording;
    private final Runnable timeout = () -> reset(R.string.timeout);

    @Override
    public View onCreateInputView() {
        ViewGroup frame = getWindow().getWindow().findViewById(android.R.id.content);
        keyboard = getLayoutInflater().inflate(R.layout.keyboard, frame, false);
        if (Build.VERSION.SDK_INT >= 35) {
            keyboard.setOnApplyWindowInsetsListener((view, insets) -> {
                int bottom = insets.getInsets(WindowInsets.Type.navigationBars()).bottom;
                view.setPaddingRelative(view.getPaddingStart(), view.getPaddingTop(), view.getPaddingEnd(), bottom);
                return insets;
            });
        }
        keyboard.findViewById(R.id.record).setOnClickListener(v -> {
            if (phase == Phase.LISTENING) finishRecording();
            else if (phase == Phase.IDLE) startRecording();
        });
        keyboard.findViewById(R.id.cancel).setOnClickListener(v -> reset(0));
        keyboard.findViewById(R.id.switch_keyboard).setOnClickListener(v -> {
            reset(0);
            getSystemService(InputMethodManager.class).showInputMethodPicker();
        });
        keyboard.findViewById(R.id.settings).setOnClickListener(v -> {
            reset(0);
            startActivity(new Intent(this, SetupActivity.class)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP));
        });
        keyboard.findViewById(R.id.space).setOnClickListener(v -> {
            InputConnection editor = getCurrentInputConnection();
            if (editor != null) editor.commitText(" ", 1);
        });
        keyboard.findViewById(R.id.delete).setOnClickListener(v -> sendDownUpKeyEvents(KeyEvent.KEYCODE_DEL));
        render(0);
        return keyboard;
    }

    @Override
    public boolean onEvaluateFullscreenMode() {
        return false;
    }

    @Override
    public void onStartInput(EditorInfo editor, boolean restarting) {
        // Even editors in a single app may reuse an InputConnection.
        reset(0);
        super.onStartInput(editor, restarting);
    }

    @Override
    public void onStartInputView(EditorInfo editor, boolean restarting) {
        super.onStartInputView(editor, restarting);
        render(0);
    }

    @Override
    public void onFinishInputView(boolean finishingInput) {
        reset(0);
        super.onFinishInputView(finishingInput);
    }

    @Override
    public void onFinishInput() {
        reset(0);
        super.onFinishInput();
    }

    @Override
    public void onWindowHidden() {
        reset(0);
        super.onWindowHidden();
    }

    @Override
    public void onDestroy() {
        keyboard = null;
        reset(0);
        super.onDestroy();
    }

    static boolean acceptsDictation(EditorInfo editor) {
        if (editor == null || editor.inputType == InputType.TYPE_NULL) return false;
        int type = editor.inputType & InputType.TYPE_MASK_CLASS;
        int variation = editor.inputType & InputType.TYPE_MASK_VARIATION;
        if (type == InputType.TYPE_CLASS_NUMBER) {
            return variation != InputType.TYPE_NUMBER_VARIATION_PASSWORD;
        }
        return type != InputType.TYPE_CLASS_TEXT
                || (variation != InputType.TYPE_TEXT_VARIATION_PASSWORD
                    && variation != InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD
                    && variation != InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD);
    }

    private int blockingReason() {
        if (!acceptsDictation(getCurrentInputEditorInfo()) || getCurrentInputConnection() == null) {
            return R.string.protected_field;
        }
        if (!KeyboardSettings.hasMicrophone(this)) return R.string.mic_required;
        SharedPreferences settings = KeyboardSettings.get(this);
        if (settings.getBoolean(KeyboardSettings.LAPTOP_MODE, false)) {
            return LaptopSession.validPairing(settings.getString(KeyboardSettings.PAIRING, ""))
                    ? 0 : R.string.pair_required;
        }
        return KeyboardSettings.hasLocalRecognizer(this) ? 0 : R.string.phone_unavailable;
    }

    private void startRecording() {
        int blocked = blockingReason();
        if (blocked != 0) {
            render(blocked);
            return;
        }
        long session = ++generation;
        destination = getCurrentInputConnection();
        phase = Phase.LISTENING;
        SharedPreferences settings = KeyboardSettings.get(this);
        boolean remote = settings.getBoolean(KeyboardSettings.LAPTOP_MODE, false);
        try {
            if (remote) {
                laptop = new LaptopSession(settings.getString(KeyboardSettings.PAIRING, ""),
                        new LaptopSession.Listener() {
                            @Override public void complete(String text) { insert(session, text); }
                            @Override public void failed() { fail(session, R.string.laptop_failed); }
                        });
                laptop.start();
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                startPhone(session);
            }
            timer.postDelayed(stopRecording, RECORD_LIMIT_MS);
            render(0);
        } catch (Exception failure) {
            fail(session, remote ? R.string.laptop_failed : R.string.speech_failed);
        }
    }

    @RequiresApi(Build.VERSION_CODES.S)
    private void startPhone(long session) {
        phone = SpeechRecognizer.createOnDeviceSpeechRecognizer(this);
        phone.setRecognitionListener(new RecognitionListener() {
            @Override public void onReadyForSpeech(Bundle params) {}
            @Override public void onBeginningOfSpeech() {}
            @Override public void onRmsChanged(float rms) {}
            @Override public void onBufferReceived(byte[] buffer) {}
            @Override public void onPartialResults(Bundle results) {}
            @Override public void onEvent(int type, Bundle params) {}

            @Override public void onEndOfSpeech() {
                if (session == generation && phase == Phase.LISTENING) awaitResult();
            }

            @Override public void onError(int error) {
                int message = R.string.speech_failed;
                if (error == SpeechRecognizer.ERROR_NO_MATCH || error == SpeechRecognizer.ERROR_SPEECH_TIMEOUT) {
                    message = R.string.no_speech;
                } else if (error == SpeechRecognizer.ERROR_LANGUAGE_NOT_SUPPORTED
                        || error == SpeechRecognizer.ERROR_LANGUAGE_UNAVAILABLE) {
                    message = R.string.speech_missing;
                } else if (error == SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS) {
                    message = R.string.mic_required;
                }
                fail(session, message);
            }

            @Override public void onResults(Bundle results) {
                ArrayList<String> phrases = results == null ? null
                        : results.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION);
                insert(session, phrases == null || phrases.isEmpty() ? null : phrases.get(0));
            }
        });
        Intent request = new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM);
        phone.startListening(request);
    }

    private void finishRecording() {
        if (phase != Phase.LISTENING) return;
        awaitResult();
        if (laptop != null) laptop.finish();
        else if (phone != null) phone.stopListening();
    }

    private void awaitResult() {
        phase = Phase.TRANSCRIBING;
        timer.removeCallbacks(stopRecording);
        timer.postDelayed(timeout, RESULT_LIMIT_MS);
        render(0);
    }

    private void insert(long session, String text) {
        if (session != generation) return;
        InputConnection editor = getCurrentInputConnection();
        if (editor == null || editor != destination || !acceptsDictation(getCurrentInputEditorInfo())
                || !isInputViewShown()) {
            reset(0);
            return;
        }
        if (text == null || text.trim().isEmpty()) {
            reset(R.string.no_speech);
            return;
        }
        String insertion = text.trim();
        int inputType = getCurrentInputEditorInfo().inputType;
        int variation = inputType & InputType.TYPE_MASK_VARIATION;
        if ((inputType & InputType.TYPE_MASK_CLASS) == InputType.TYPE_CLASS_TEXT
                && variation != InputType.TYPE_TEXT_VARIATION_URI
                && variation != InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS
                && variation != InputType.TYPE_TEXT_VARIATION_WEB_EMAIL_ADDRESS) {
            // Only ask for the neighboring code point on each side. Nothing outside
            // this method receives editor context, including the laptop.
            insertion = TranscriptSpacing.between(editor.getTextBeforeCursor(2, 0), insertion,
                    editor.getTextAfterCursor(2, 0));
        }
        reset(editor.commitText(insertion, 1) ? 0 : R.string.insert_failed);
    }

    private void fail(long session, int message) {
        if (session == generation) reset(message);
    }

    private void reset(int message) {
        ++generation;
        phase = Phase.IDLE;
        destination = null;
        timer.removeCallbacks(stopRecording);
        timer.removeCallbacks(timeout);
        if (phone != null) {
            phone.cancel();
            phone.destroy();
            phone = null;
        }
        if (laptop != null) {
            laptop.cancel();
            laptop = null;
        }
        render(message);
    }

    private void render(int message) {
        if (keyboard == null) return;
        boolean idle = phase == Phase.IDLE;
        int blocked = idle ? blockingReason() : 0;
        boolean remote = KeyboardSettings.get(this).getBoolean(KeyboardSettings.LAPTOP_MODE, false);
        if (message == 0) {
            if (blocked != 0) message = blocked;
            else if (phase == Phase.LISTENING) message = remote ? R.string.laptop_listening : R.string.phone_listening;
            else if (phase == Phase.TRANSCRIBING) message = R.string.transcribing;
            else message = remote ? R.string.laptop_idle : R.string.phone_idle;
        }
        ((TextView) keyboard.findViewById(R.id.status)).setText(message);
        Button record = keyboard.findViewById(R.id.record);
        record.setEnabled(blocked == 0 && phase != Phase.TRANSCRIBING);
        record.setText(idle ? R.string.dictate : phase == Phase.LISTENING ? R.string.finish : R.string.transcribing);
        keyboard.findViewById(R.id.cancel).setVisibility(idle ? View.GONE : View.VISIBLE);
        keyboard.findViewById(R.id.space).setEnabled(idle && acceptsDictation(getCurrentInputEditorInfo()));
        keyboard.findViewById(R.id.delete).setEnabled(idle && acceptsDictation(getCurrentInputEditorInfo()));
    }
}
