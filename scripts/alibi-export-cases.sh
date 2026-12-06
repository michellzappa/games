#!/bin/zsh
# Exports ready-made ALIBI cases for the art studio: compiles the app's
# models for macOS and writes studio/alibi/cases.json.
set -eu
root=$(git rev-parse --show-toplevel)
tmp=$(mktemp -d)
trap 'rm -rf $tmp' EXIT
xcrun swiftc -O -parse-as-library -emit-library -emit-module -module-name GridKit \
  -emit-module-path $tmp/GridKit.swiftmodule -o $tmp/libGridKit.dylib \
  $root/Packages/GridKit/Sources/GridKit/SeededGenerator.swift \
  $root/Packages/GridKit/Sources/GridKit/LevelStore.swift
xcrun swiftc -O -I $tmp -L $tmp -lGridKit -Xlinker -rpath -Xlinker $tmp -o $tmp/export \
  $root/scripts/alibi-export/main.swift $root/ALIBI/Models/*.swift
$tmp/export $root/studio/alibi/cases.json
