#!/bin/bash
# What the speech pop-up runs: records the microphone until told to stop, and
# has whisper.cpp turn it into text.
#
#   dictate.sh          record, as below
#   dictate.sh setup    download the two models it needs (143 MB), once
#
#   stdin    "stop" ends the recording and transcribes it. Anything else, or
#            the end of stdin, throws it away, so the microphone never stays on
#            after the bar is gone.
#   stdout   recording, transcribing, then one of: text WORDS,
#            cancelled, error missing|microphone|silence|failed
#
# The recording lives in memory (the runtime directory) and is deleted at once.

max_seconds=600 # a forgotten recording stops, and is transcribed, after this

fail() { echo "error $1"; exit 1; }

models=${XDG_DATA_HOME:-$HOME/.local/share}/listen-to-me-man
speech_model=$models/ggml-base.en.bin
voice_model=$models/ggml-silero-v5.1.2.bin

# Downloads to a temporary name, and keeps the file only if it is the one expected.
# curl gives up as soon as more than the expected bytes arrive, when the download
# stalls for 30 seconds, or after 30 minutes.
fetch() {
  local file=$1 bytes=$2 sum=$3 url=$4
  [[ -f $file ]] && return
  echo "Downloading ${file##*/}"
  curl -fL --proto '=https' --proto-redir '=https' --max-filesize "$bytes" \
    --connect-timeout 30 --speed-limit 1024 --speed-time 30 --max-time 1800 \
    --progress-bar -o "$file.part" "$url" &&
    sha256sum --check --quiet <<<"$sum  $file.part" && mv -- "$file.part" "$file" && return
  echo "Could not download ${file##*/}" >&2
  exit 1
}

if [[ ${1:-} == setup ]]; then
  mkdir -p -- "$models" || exit 1
  # However setup ends, no partial download stays behind.
  trap 'rm -f -- "$speech_model.part" "$voice_model.part"' EXIT
  trap 'exit 1' TERM INT HUP
  fetch "$speech_model" 147964211 a03779c86df3323075f5e796cb2ce5029f00ec8869eee3fdfb897afe36c6d002 \
    https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en.bin
  fetch "$voice_model" 885098 29940d98d42b91fbd05ce489f3ecf7c72f0a42f027e4875919a28fb4c04ea2cf \
    https://huggingface.co/ggml-org/whisper-vad/resolve/main/ggml-silero-v5.1.2.bin
  echo "Listen to Me Man is ready."
  exit 0
fi

for tool in whisper-cli pw-record wl-copy; do
  command -v "$tool" >/dev/null || fail missing
done
[[ -f $speech_model && -f $voice_model ]] || fail missing

umask 077
dir=$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/listen-to-me-man.XXXXXX") || fail failed
wav=$dir/speech.wav
recorder=
cleanup() {
  [[ $recorder ]] && kill "$recorder" 2>/dev/null
  rm -rf -- "$dir"
}
trap cleanup EXIT
trap 'exit 1' TERM INT HUP

pw-record --media-category Capture --media-role Communication \
  --rate 16000 --channels 1 --format s16 "$wav" </dev/null >/dev/null 2>&1 &
recorder=$!

# Say "recording" only once sound is arriving, so no first words are lost.
for ((i = 0; i < 150; i++)); do
  size=$(stat -c %s "$wav" 2>/dev/null || echo 0)
  ((size > 44)) && break
  kill -0 "$recorder" 2>/dev/null || fail microphone
  sleep 0.02
done
((size > 44)) || fail microphone
echo recording

word=
deadline=$((SECONDS + max_seconds))
while :; do
  IFS= read -r -t 1 word
  got=$?
  ((got == 0)) && break
  if ((got <= 128)); then word=cancel; break; fi # stdin closed
  kill -0 "$recorder" 2>/dev/null || fail microphone
  if ((SECONDS >= deadline)); then word=stop; break; fi
done

# pw-record finishes the file's header on TERM. Not INT: bash starts background
# jobs with INT ignored.
kill -TERM "$recorder" 2>/dev/null
wait "$recorder" 2>/dev/null
recorder=
[[ $word == stop ]] || { echo cancelled; exit 0; }

echo transcribing
# Everything happens on this computer. The voice model drops silence first:
# without it, Whisper makes up words for a recording with no speech.
threads=$(nproc)
((threads > 8)) && threads=8
# Whisper works through a 30-second window (1500 steps) however short the
# recording is. A window that fits the recording, with 4 seconds spare, takes
# about half the time for a short prompt. 32000 bytes are one second.
window=$((($(stat -c %s "$wav") / 32000 + 4) * 50))
((window < 512)) && window=512
((window > 1500)) && window=0 # the default, for anything longer
raw=$(whisper-cli --model "$speech_model" --file "$wav" --threads "$threads" --audio-ctx "$window" \
  --vad --vad-model "$voice_model" --suppress-nst --no-timestamps --no-prints \
  2>/dev/null </dev/null) || fail failed
# One line per phrase comes out; make it one paragraph.
read -r -d '' -a words <<<"$raw"
text="${words[*]}"
[[ $text =~ [[:alnum:]] ]] || fail silence
printf 'text %s\n' "$text"
