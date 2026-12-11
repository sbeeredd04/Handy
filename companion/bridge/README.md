# Dictate through your laptop

Handy Keyboard can send a recording of up to 60 seconds over an encrypted connection to this bridge on your laptop. A local Whisper model returns the transcript. Python streams recordings to the decoder through memory. The bridge runs separately from Handy Desktop and can reuse its Whisper GGML models. The iPhone app can also send the resulting text for optional cleanup by a local Ollama model.

## Start the bridge

1. Put your laptop and phone on the same Wi-Fi. Find the laptop's Wi-Fi IPv4 address in network settings.
2. Install Python 3.9 or later, OpenSSL and `whisper-cli`. On macOS with Homebrew, run `brew install python openssl@3 whisper-cpp`. For Windows or Linux, install the whisper.cpp CLI from its project and put the executable and OpenSSL on your PATH. [whisper.cpp installation and releases](https://github.com/ggml-org/whisper.cpp)
3. Pick a Whisper GGML `.bin` file. If you use Handy Desktop, open **About → App Data Directory** and look in `models` for a file such as `ggml-small.bin`. The bridge also accepts a standalone model. [Download Whisper models](https://huggingface.co/ggerganov/whisper.cpp/tree/main)
4. Open a terminal in the extracted bridge folder, or in `companion/bridge` in the source checkout, and run the following command. Substitute your laptop's address and model path. On Windows use `py -3` in place of `python3`.

```shell
python3 bridge.py --host 192.168.1.42 --model "/path/to/ggml-small.bin"
```

5. Copy the private `handy://` link to the setup screen in Handy Keyboard and select laptop dictation. If you have `qrencode` installed, the terminal also shows the same link as a QR code. Treat the link like a password. Anyone who has it and can reach the laptop can submit clips while this session runs.
6. Keep the laptop awake while dictating. Stop the bridge with **Ctrl+C**. Starting it again generates new pairing credentials. Paste or scan the new link on the phone.

If your firewall asks, allow inbound connections from your private network on TCP port 8765. Guest Wi-Fi may isolate devices from one another. To use a different port, pass `--port`. To select a specific language, pass `--language en` or another Whisper language code. Pass `--whisper-cli "/path/to/whisper-cli"` when the executable is outside PATH.

For an Android emulator on this laptop, use the loopback listener and advertise the emulator's host alias.

```shell
python3 bridge.py --host 127.0.0.1 --advertise 10.0.2.2 --model "/path/to/ggml-small.bin"
```

## Clean up transcripts on the laptop

Start Ollama on the laptop and choose an installed chat model. The bridge connects directly to `127.0.0.1:11434`. It requests local inference explicitly on every call. The launcher offers models already installed on this laptop. It never downloads an Ollama model or selects a cloud model for you. [Ollama local setup](https://docs.ollama.com/quickstart#run-a-model-locally)

On a Mac, open **Start Handy Bridge.command** and enter one of the displayed model names. Press Return to keep plain Whisper transcription. From a terminal, list the model names and pass your choice to the bridge.

```shell
python3 bridge.py --list-cleanup-models
python3 bridge.py --host 192.168.1.42 --model "/path/to/ggml-small.bin" --cleanup-model "qwen3.5:9b-q4_K_M"
```

Enable transcript cleanup in the iPhone app and select laptop processing. The bridge corrects capitalization and punctuation, removes speech fillers, and formats spoken numbers. It asks the model to preserve the source language and meaning, including when the speaker dictates a question.

To reuse your desktop prompt, copy the prompt text to a UTF-8 file and add `--cleanup-prompt-file "/path/to/my-prompt.txt"` to the command above. The bridge recognizes Handy’s `${output}` placeholder and supplies each transcript separately in the user message. Only the selected file is read. To preselect these options for the Mac launcher, set `HANDY_CLEANUP_MODEL` and optionally `HANDY_CLEANUP_PROMPT_FILE` in its environment.

The authenticated `POST /v1/cleanup` endpoint accepts `application/json`, for example `{"text":"um can we meet on friday question mark","language":"en-US"}`. A successful response contains `{"text":"Can we meet on Friday?"}`. The transcript limit is 8 KiB of UTF-8. Omitting `language` uses automatic language handling. HTTP 501 with `cleanup_unavailable` means to start Ollama and choose a model from the list. The two endpoints share one inference slot, so HTTP 503 with `laptop_busy` means a recording or cleanup is already processing.

## Verify the bridge

From the root of the source checkout, run these checks. The protocol suite exercises pinned HTTPS, invalid pairing, malformed clips, length and load limits, inference timeout and empty transcripts.

```shell
python3 -m unittest discover -s companion/bridge -v
```

To also exercise the actual launch command and recognizer, download the upstream speech sample and set these paths before running the same suite. The live check posts the recording over TLS and checks for “your country” in the returned text. [whisper.cpp JFK recording](https://github.com/ggml-org/whisper.cpp/blob/master/samples/jfk.wav)

```shell
HANDY_VERIFY_MODEL=/path/to/ggml-tiny.en.bin HANDY_VERIFY_WAV=/path/to/jfk.wav python3 -m unittest discover -s companion/bridge -v
```

Set `HANDY_VERIFY_CLEANUP_MODEL` to one of the installed local chat models in the same command to exercise the real cleanup route. The test starts the bridge and sends a synthetic question over pinned TLS, then checks that the model removed the filler, capitalized Friday, formatted 10%, and kept the question.
