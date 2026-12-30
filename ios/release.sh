#!/bin/bash
# Новая версия для уже установленных приложений: ios/release.sh. Потом app/ отправить в хранилище (git push).
# Номер берётся из project.godot (config/version) и должен совпасть с VERSION в weight/menu.gd.
# BASE=12 ios/release.sh: самая старая установка кабелем, которой подходит эта версия (другой движок или boot.gd - новая установка).
set -e
cd "$(dirname "$0")/.."
n=$(sed -n 's/^config\/version="\([0-9]*\)"$/\1/p' project.godot)
grep -q "^const VERSION := \"$n\"" weight/menu.gd || { echo "Номер версии в project.godot ($n) и weight/menu.gd разный"; exit 1; }
rm -rf build/app && mkdir -p build/app app
godot --headless --export-pack iOS "$PWD/build/app/game-$n.pck" </dev/null >build/app/export.log 2>&1 || { grep -A3 ERROR build/app/export.log; exit 1; }
# выпускаем только то, что запускается: сама игра из этого файла должна открыться без единой ошибки
XDG_DATA_HOME="$PWD/build/app/home" timeout 60 godot --headless --main-pack "$PWD/build/app/game-$n.pck" --fixed-fps 60 --quit-after 600 -- --mode=1 --auto --feed= </dev/null >build/app/run.log 2>&1 || true
if grep -qE "SCRIPT ERROR|Parse Error|Failed to load|Cannot open" build/app/run.log; then grep -E -A2 "ERROR|Error" build/app/run.log | head; exit 1; fi
rm -f app/*.pck
cp "build/app/game-$n.pck" app/
printf '{"build": %s, "base": %s, "file": "game-%s.pck", "size": %s, "sha256": "%s"}\n' "$n" "${BASE:-12}" "$n" "$(stat -c %s app/game-$n.pck 2>/dev/null || stat -f %z app/game-$n.pck)" "$(python3 -c "import hashlib,sys;print(hashlib.sha256(open(sys.argv[1],'rb').read()).hexdigest())" app/game-$n.pck)" > app/version.json
cat app/version.json
