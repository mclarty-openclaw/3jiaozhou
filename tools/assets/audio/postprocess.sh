#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 3 ]]; then
  echo "usage: postprocess.sh <input> <output.ogg> <sfx|ambience|music>" >&2
  exit 2
fi

input=$1
output=$2
kind=$3

case "$kind" in
  sfx)
    channels=1
    loudness=-18
    ;;
  ambience|music)
    channels=2
    loudness=-20
    ;;
  *)
    echo "unknown audio kind: $kind" >&2
    exit 2
    ;;
esac

ffmpeg -y -i "$input" -af "silenceremove=start_periods=1:start_duration=0.02:start_threshold=-55dB,loudnorm=I=${loudness}:TP=-1.5:LRA=11" -ar 44100 -ac "$channels" -c:a libvorbis -q:a 5 "$output"
ffprobe -v error -show_entries format=duration,size -of json "$output"
