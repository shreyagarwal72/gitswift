#!/usr/bin/env bash
# Fails when a file that is not on the allowlist imports Material again.
cd "$(dirname "$0")/.."
new=$(grep -rlE "package:flutter/(material|cupertino).dart" lib test | sort | comm -23 - <(sort scripts/material_allowlist.txt))
if [ -n "$new" ]; then
  echo "New Material imports:"; echo "$new"; exit 1
fi
