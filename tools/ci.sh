#!/bin/bash
# ci.sh : все проверки на копии текущего кода, итог в build/work/ci.txt (последняя строка «код 0»). Запускать в фоне.
. "$(dirname "$0")/env.sh"; mkdir -p "$W/ci"
tar --exclude=./build --exclude=./.git -cf - . | tar -C "$W/ci" -xf - || exit 1
cd "$W/ci" && tests/run.sh > "$W/ci.txt" 2>&1; echo "код $?" >> "$W/ci.txt"; tail -n 3 "$W/ci.txt"; grep -A3 НЕТ "$W/ci.txt" || true
