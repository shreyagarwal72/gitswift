#!/usr/bin/env bash
# Fails when any file in lib or test imports Material or Cupertino.
cd "$(dirname "$0")/.."
found=$(grep -rnE "package:flutter/(material|cupertino)\.dart" lib test)
if [ -n "$found" ]; then
  echo "Material or Cupertino imports are not allowed:"
  echo "$found"
  exit 1
fi
echo "No Material or Cupertino imports in lib or test."
