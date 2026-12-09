#!/bin/zsh
# Regenerates one ALIBI art sheet with Nano Banana 3.
#   scripts/alibi-art.sh floors|walls|furniture|people
#   scripts/alibi-art.sh <theme> floors|walls|furniture|people
# Prompts live in studio/alibi/sheets[/<theme>]/<sheet>-hd.txt.
set -eu
root=$(git rev-parse --show-toplevel)
if [[ $# -eq 1 ]]; then
  exec python3 "$root/scripts/alibi-art-nb3.py" --theme classic --sheets "$1"
elif [[ $# -eq 2 ]]; then
  exec python3 "$root/scripts/alibi-art-nb3.py" --theme "$1" --sheets "$2"
else
  print -u2 "usage: scripts/alibi-art.sh [theme] floors|walls|furniture|people"
  exit 2
fi
