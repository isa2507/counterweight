#!/bin/bash
# Обновится ли выложенная сейчас версия до собранной: pc/check_update.sh. Запускает прежнюю игру с ветки pc дважды и кормит её новой сборкой.
# Без этого выпускать нельзя: сразу после обновления прежний update.gd работает вместе с новой игрой, и обычные проверки такого не видят.
set -e
cd "$(dirname "$0")/.."
n=$(sed -n 's/^config\/version="\([0-9]*\)"$/\1/p' project.godot)
d=$(mktemp -d)
git fetch -q --depth 1 origin pc
was=$(git show FETCH_HEAD:version.json | sed -n 's/.*"file": "\([^"]*\)".*/\1/p')
git show "FETCH_HEAD:$was" > "$d/was.pck"
mkdir "$d/feed" && cp build/pc/version.json "build/pc/game-$n.pck" "$d/feed/"
python3 -m http.server 8941 --bind 127.0.0.1 --directory "$d/feed" >/dev/null 2>&1 & srv=$!
trap 'kill $srv 2>/dev/null; rm -rf "$d"' EXIT
sleep 1
for i in 1 2; do
	XDG_DATA_HOME="$d/home" NO_PROXY=127.0.0.1 no_proxy=127.0.0.1 timeout 60 godot --headless --main-pack "$d/was.pck" --quit-after 900 -- --mode=1 --auto --say --feed=http://127.0.0.1:8941/ </dev/null >"$d/run$i.log" 2>&1 || true
	grep -q "ИГРАЕТ ВЕРСИЯ $n " "$d/run$i.log" && ! grep -qE "SCRIPT ERROR|Parse Error|Failed to load" "$d/run$i.log" || { echo "Запуск $i: $was не обновляется до $n"; grep -E "ERROR|ИГРАЕТ" -A1 "$d/run$i.log" | head -8; exit 1; }
done
echo "$was обновляется до $n: оба запуска чистые"
