#!/bin/zsh
# Regenerates one ALIBI art sheet with Codex image generation.
#   scripts/alibi-art.sh floors|walls|furniture|people
# The prompt is studio/alibi/sheets/<sheet>.txt; Codex writes <sheet>.png next
# to it. A new sheet changes the look of every board: check the studio after.
set -eu
sheet=$1
dir=$(git rev-parse --show-toplevel)/studio/alibi/sheets
[[ -f $dir/$sheet.txt ]] || { print -u2 "no prompt: $dir/$sheet.txt"; exit 2; }
codex exec --skip-git-repo-check -s workspace-write -C $dir - < $dir/$sheet.txt
