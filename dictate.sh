#!/bin/bash
# @raycast.schemaVersion 1
# @raycast.title Dictate
# @raycast.mode silent
# @raycast.packageName Voice Tools
# @raycast.description Whisper dictation

set -euo pipefail

BASE_DIR="$(cd "$(dirname "$0")" && pwd)"
MODEL="$BASE_DIR/models/ggml-medium-q5_0.bin"
AUDIO="$BASE_DIR/temp.wav"
RESULT="$BASE_DIR/result"

REC="/opt/homebrew/bin/rec"
WHISPER="/opt/homebrew/bin/whisper-cli"
PBCOPY="/usr/bin/pbcopy"
OSA="/usr/bin/osascript"
AFPLAY="/usr/bin/afplay"

PID_FILE="/tmp/dictate_rec.pid"
LOG="/tmp/raycast_dictate.log"
exec >>"$LOG" 2>&1

notify () {
  local msg="$1"
  "$OSA" -e "display notification \"${msg}\" with title \"Dictate\""
}

beep () {
  "$AFPLAY" "/System/Library/Sounds/Pop.aiff" >/dev/null 2>&1 || true
}

start_rec () {
  rm -f "$AUDIO" "$RESULT.txt"
  notify "録音開始（もう一度で停止）"
  beep
  "$REC" -q -r 16000 -c 1 "$AUDIO" &
  echo $! > "$PID_FILE"
}

stop_and_transcribe () {
  local pid
  pid="$(cat "$PID_FILE" 2>/dev/null || true)"

  if [[ -z "${pid}" ]] || ! kill -0 "$pid" 2>/dev/null; then
    rm -f "$PID_FILE"
    notify "録音プロセスが見つからない（再開します）"
    start_rec
    exit 0
  fi

  notify "録音停止 → 文字起こし中…"
  beep
  kill -INT "$pid" 2>/dev/null || true
  rm -f "$PID_FILE"
  sleep 0.2

  [[ -x "$WHISPER" ]] || { notify "whisper-cli が見つからない"; exit 1; }
  [[ -f "$MODEL" ]] || { notify "モデルが見つからない"; exit 1; }
  [[ -f "$AUDIO" ]] || { notify "録音ファイルが無い"; exit 1; }

  "$WHISPER" -m "$MODEL" -l ja -f "$AUDIO" -otxt -of "$RESULT" >/dev/null 2>&1
  cat "$RESULT.txt" | "$PBCOPY"

  notify "完了：クリップボードにコピー"
  beep
}

if [[ -f "$PID_FILE" ]]; then
  stop_and_transcribe
else
  start_rec
fi
