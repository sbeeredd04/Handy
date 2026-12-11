package com.handy.keyboard;

import android.media.AudioFormat;
import android.media.AudioRecord;
import android.media.MediaRecorder;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.Proxy;
import java.net.URI;
import java.net.URL;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.MessageDigest;
import java.security.cert.Certificate;
import java.security.cert.CertificateException;
import java.security.cert.X509Certificate;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import javax.net.ssl.HttpsURLConnection;
import javax.net.ssl.SSLContext;
import javax.net.ssl.SSLPeerUnverifiedException;
import javax.net.ssl.TrustManager;
import javax.net.ssl.X509TrustManager;

/** One user-initiated recording and upload to a specifically paired laptop. */
public final class LaptopSession {
    public interface Listener {
        void complete(String text);
        void failed();
    }

    private static final int SAMPLE_RATE = 16000;
    private static final int MAX_SECONDS = 60;
    private static final int WAV_HEADER = 44;
    private static final int MAX_RESPONSE = 64 * 1024;
    private final Pairing pairing;
    private final Listener listener;
    private final Handler main = new Handler(Looper.getMainLooper());
    private volatile boolean finishRequested;
    private volatile boolean cancelled;
    private boolean started;
    private HttpsURLConnection activeConnection;

    public LaptopSession(String pairing, Listener listener) {
        this.pairing = Pairing.parse(pairing);
        this.listener = listener;
    }

    public static boolean validPairing(String value) {
        return Pairing.parse(value) != null;
    }

    public synchronized void start() throws Exception {
        if (pairing == null || cancelled || started) {
            throw new IllegalStateException("Cannot start this session");
        }
        started = true;
        new Thread(this::run, "Handy laptop dictation").start();
    }

    public void finish() {
        finishRequested = true;
    }

    public synchronized void cancel() {
        cancelled = true;
        if (activeConnection != null) {
            HttpsURLConnection connection = activeConnection;
            new Thread(connection::disconnect, "Handy cancel upload").start();
            activeConnection = null;
        }
    }

    private void run() {
        try {
            if (cancelled) return;
            ByteBuffer audio = record();
            if (cancelled) return;
            String text = transcribe(audio);
            main.post(() -> {
                if (!cancelled) listener.complete(text);
            });
        } catch (Exception e) {
            main.post(() -> {
                if (!cancelled) listener.failed();
            });
        }
    }

    private ByteBuffer record() throws IOException, InterruptedException {
        int minBuffer = AudioRecord.getMinBufferSize(SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT);
        if (minBuffer <= 0) throw new IOException("PCM recording unavailable");

        ByteBuffer audio = ByteBuffer.allocate(WAV_HEADER + SAMPLE_RATE * 2 * MAX_SECONDS)
                .order(ByteOrder.LITTLE_ENDIAN);
        audio.position(WAV_HEADER);
        AudioRecord mic;
        try {
            mic = new AudioRecord(MediaRecorder.AudioSource.MIC, SAMPLE_RATE,
                    AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT,
                    Math.max(minBuffer, SAMPLE_RATE / 5));
        } catch (SecurityException e) {
            throw new IOException("Microphone permission unavailable", e);
        }
        try {
            if (cancelled || finishRequested) return audio;
            if (mic.getState() != AudioRecord.STATE_INITIALIZED) throw new IOException("Microphone unavailable");
            mic.startRecording();
            if (mic.getRecordingState() != AudioRecord.RECORDSTATE_RECORDING) throw new IOException("Microphone did not start");
            long deadline = SystemClock.elapsedRealtime() + MAX_SECONDS * 1000L;
            short[] samples = new short[1024];
            while (!cancelled && !finishRequested && audio.hasRemaining()
                    && SystemClock.elapsedRealtime() < deadline) {
                int requested = Math.min(samples.length, audio.remaining() / 2);
                int count = mic.read(samples, 0, requested, AudioRecord.READ_NON_BLOCKING);
                if (count < 0) throw new IOException("Microphone read failed");
                if (count == 0) Thread.sleep(10);
                for (int i = 0; i < count; i++) audio.putShort(samples[i]);
            }
        } finally {
            mic.release();
        }
        return audio;
    }

    private static void writeWavHeader(ByteBuffer audio, int bytes) {
        audio.position(0);
        audio.put("RIFF".getBytes(StandardCharsets.US_ASCII)).putInt(36 + bytes);
        audio.put("WAVEfmt ".getBytes(StandardCharsets.US_ASCII)).putInt(16);
        audio.putShort((short) 1).putShort((short) 1).putInt(SAMPLE_RATE);
        audio.putInt(SAMPLE_RATE * 2).putShort((short) 2).putShort((short) 16);
        audio.put("data".getBytes(StandardCharsets.US_ASCII)).putInt(bytes);
    }

    private String transcribe(ByteBuffer audio) throws Exception {
        int length = audio.position();
        if (length <= WAV_HEADER) throw new IOException("Empty recording");
        writeWavHeader(audio, length - WAV_HEADER);

        HttpsURLConnection connection = pairing.open();
        synchronized (this) {
            if (cancelled) throw new IOException("Cancelled");
            activeConnection = connection;
        }
        try {
            connection.setRequestMethod("POST");
            connection.setInstanceFollowRedirects(false);
            connection.setUseCaches(false);
            connection.setConnectTimeout(10000);
            connection.setReadTimeout(180000);
            connection.setRequestProperty("Content-Type", "audio/wav");
            connection.setRequestProperty("Authorization", "Bearer " + pairing.token);
            connection.setDoOutput(true);
            connection.setFixedLengthStreamingMode(length);
            if (cancelled) throw new IOException("Cancelled");
            try (OutputStream out = connection.getOutputStream()) {
                for (int offset = 0; offset < length;) {
                    if (cancelled) throw new IOException("Cancelled");
                    int chunk = Math.min(16384, length - offset);
                    out.write(audio.array(), offset, chunk);
                    offset += chunk;
                }
            }
            if (connection.getResponseCode() != 200) throw new IOException("Transcription failed");
            try (InputStream in = connection.getInputStream()) {
                ByteArrayOutputStream body = new ByteArrayOutputStream();
                byte[] buffer = new byte[4096];
                int count;
                while ((count = in.read(buffer)) != -1) {
                    if (cancelled || body.size() + count > MAX_RESPONSE) throw new IOException("Invalid response");
                    body.write(buffer, 0, count);
                }
                Object text = new JSONObject(body.toString("UTF-8")).opt("text");
                if (!(text instanceof String) || ((String) text).trim().isEmpty()) throw new IOException("No transcript");
                return ((String) text).trim();
            }
        } finally {
            synchronized (this) {
                activeConnection = null;
            }
            connection.disconnect();
        }
    }

    private static final class Pairing {
        private static final Pattern CREDENTIALS = Pattern.compile("([0-9a-fA-F]{64})\\.([A-Za-z0-9_-]{1,256})");
        final URL endpoint;
        final byte[] fingerprint;
        final String token;

        Pairing(URL endpoint, byte[] fingerprint, String token) {
            this.endpoint = endpoint;
            this.fingerprint = fingerprint;
            this.token = token;
        }

        static Pairing parse(String value) {
            if (value == null || value.length() > 1024) return null;
            try {
                URI uri = new URI(value.trim());
                if (!"handy".equals(uri.getScheme()) || uri.getHost() == null
                        || uri.getPort() < 1 || uri.getPort() > 65535 || uri.getRawUserInfo() != null
                        || !"/".equals(uri.getRawPath()) || uri.getRawQuery() != null
                        || uri.getRawFragment() == null) return null;
                Matcher match = CREDENTIALS.matcher(uri.getRawFragment());
                if (!match.matches()) return null;
                String hex = match.group(1);
                byte[] pin = new byte[32];
                for (int i = 0; i < pin.length; i++) {
                    pin[i] = (byte) Integer.parseInt(hex.substring(2 * i, 2 * i + 2), 16);
                }
                URL endpoint = new URL("https", uri.getHost(), uri.getPort(), "/v1/transcribe");
                return new Pairing(endpoint, pin, match.group(2));
            } catch (java.net.URISyntaxException | java.net.MalformedURLException e) {
                return null;
            }
        }

        private boolean matches(Certificate leaf) throws GeneralSecurityException {
            return MessageDigest.isEqual(fingerprint, MessageDigest.getInstance("SHA-256").digest(leaf.getEncoded()));
        }

        HttpsURLConnection open() throws GeneralSecurityException, IOException {
            X509TrustManager pinnedTrust = new X509TrustManager() {
                public void checkServerTrusted(X509Certificate[] chain, String authType) throws CertificateException {
                    try {
                        if (chain != null && chain.length > 0 && matches(chain[0])) return;
                    } catch (GeneralSecurityException e) {
                        throw new CertificateException(e);
                    }
                    throw new CertificateException("Laptop certificate changed");
                }

                public void checkClientTrusted(X509Certificate[] chain, String authType) throws CertificateException {
                    throw new CertificateException("Client certificates unsupported");
                }

                public X509Certificate[] getAcceptedIssuers() {
                    return new X509Certificate[0];
                }
            };
            SSLContext context = SSLContext.getInstance("TLS");
            context.init(null, new TrustManager[]{pinnedTrust}, null);
            HttpsURLConnection connection = (HttpsURLConnection) endpoint.openConnection(Proxy.NO_PROXY);
            connection.setSSLSocketFactory(context.getSocketFactory());
            // The pairing pin identifies the laptop even when its LAN address differs from its certificate name.
            connection.setHostnameVerifier((host, session) -> {
                try {
                    Certificate[] peer = session.getPeerCertificates();
                    return endpoint.getHost().equalsIgnoreCase(host) && peer.length > 0 && matches(peer[0]);
                } catch (SSLPeerUnverifiedException | GeneralSecurityException e) {
                    return false;
                }
            });
            return connection;
        }
    }
}
