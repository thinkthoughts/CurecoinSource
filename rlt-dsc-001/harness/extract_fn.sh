#!/usr/bin/env bash
# Extract a top-level C++ function verbatim from an upstream source file:
# from the first line matching SIGNATURE (fixed string) to the next line that is exactly "}".
# Usage: extract_fn.sh FILE SIGNATURE
set -euo pipefail
file="$1"; sig="$2"
start=$(grep -nF -- "$sig" "$file" | head -1 | cut -d: -f1)
[ -n "$start" ] || { echo "signature not found: $sig" >&2; exit 2; }
end=$(awk -v s="$start" 'NR>s && $0=="}" {print NR; exit}' "$file")
[ -n "$end" ] || { echo "end brace not found" >&2; exit 3; }
echo "// extracted verbatim from $file lines $start-$end" 
sed -n "${start},${end}p" "$file"
