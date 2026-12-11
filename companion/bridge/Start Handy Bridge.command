#!/bin/bash
# Finder launches .command files with a minimal PATH.
set -eu
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
cd "$(dirname "$0")"

confirm() {
    local reply
    read -r -p "$1 [y/N] " reply
    [[ "$reply" == y || "$reply" == Y ]]
}

if ! command -v whisper-cli >/dev/null || ! command -v qrencode >/dev/null; then
    if ! command -v brew >/dev/null; then
        echo "Install Homebrew from https://brew.sh and open this launcher again."
        exit 1
    fi
    if confirm "Install whisper.cpp and the QR encoder with Homebrew?"; then
        brew install whisper-cpp qrencode
    elif ! command -v whisper-cli >/dev/null; then
        exit 1
    fi
fi

model_dir="$HOME/Library/Application Support/Handy Keyboard"
model="$model_dir/ggml-base.bin"
handy_models="$HOME/Library/Application Support/com.pais.handy/models"
for name in ggml-small.bin whisper-medium-q4_1.bin ggml-large-v3-turbo.bin ggml-large-v3-q5_0.bin; do
    if [[ -r "$handy_models/$name" ]]; then
        model="$handy_models/$name"
        break
    fi
done
if [[ ! -f "$model" ]]; then
    if ! confirm "Download the multilingual Whisper Base model (148 MB) to this Mac?"; then
        exit 1
    fi
    mkdir -p "$model_dir"
    partial="$(mktemp "$model_dir/download.XXXXXX")"
    trap 'rm -f "$partial"' EXIT
    curl --fail --location --retry 2 --output "$partial" https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin
    expected=60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe
    actual="$(shasum -a 256 "$partial" | cut -d ' ' -f 1)"
    if [[ "$actual" != "$expected" ]]; then
        echo "The downloaded model failed its checksum. Open the launcher to try again."
        exit 1
    fi
    mv "$partial" "$model"
    trap - EXIT
fi

interface="$(route -n get default 2>/dev/null | awk '/interface:/ {print $2}')"
address="$(ipconfig getifaddr "$interface" 2>/dev/null || true)"
if [[ -z "$address" ]]; then
    echo "Connect to the same Wi-Fi as your phone and enter the Mac's local IPv4 address."
    read -r address
fi
set -- --host "$address" --model "$model"
cleanup_model="${HANDY_CLEANUP_MODEL:-}"
if [[ -z "$cleanup_model" ]]; then
    installed="$(python3 bridge.py --list-cleanup-models 2>/dev/null || true)"
    if [[ -n "$installed" ]]; then
        echo "Ollama models available on this Mac for transcript cleanup:"
        printf '%s\n' "$installed"
        while true; do
            read -r -p "Enter a model from the list, or press Return to skip cleanup: " cleanup_model
            if [[ -z "$cleanup_model" ]] || printf '%s\n' "$installed" | grep -Fxq -- "$cleanup_model"; then
                break
            fi
            echo "Enter the full model name shown above."
        done
    fi
fi
if [[ -n "$cleanup_model" ]]; then
    set -- "$@" --cleanup-model "$cleanup_model"
    if [[ -n "${HANDY_CLEANUP_PROMPT_FILE:-}" ]]; then
        set -- "$@" --cleanup-prompt-file "$HANDY_CLEANUP_PROMPT_FILE"
    fi
fi
echo "In Handy Keyboard on your phone, choose My laptop and scan the pairing code."
exec python3 bridge.py "$@"
