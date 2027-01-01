#!/bin/bash
# Сборки для компьютера: pc/build.sh. Нужны шаблоны экспорта Windows и macOS. Готовое ложится в build/pc, выкладывает pc/release.sh.
# Файлы больше 100 МБ GitHub не берёт, поэтому Windows-версия идёт архивом.
# BASE=19 pc/build.sh: самая старая установка, которая может обновиться до этой версии сама (другой движок или boot.gd - ставить заново).
set -e
cd "$(dirname "$0")/.."
n=$(sed -n 's/^config\/version="\([0-9]*\)"$/\1/p' project.godot)
sed -i.bak -E "/^\[preset\.2/,\$ s/^(application\/(file|product)_version=\").*/\1$n.0.0.0\"/; /^\[preset\.3/,\$ s/^(application\/(short_)?version=\").*/\1$n\"/" export_presets.cfg && rm -f export_presets.cfg.bak
grep -q "^const VERSION := \"$n\"" weight/menu.gd || { echo "Номер версии в project.godot ($n) и weight/menu.gd разный"; exit 1; }
mkdir -p build/pc/Counterweight
touch build/.gdignore
godot --headless --export-release Windows "$PWD/build/pc/Counterweight/Counterweight.exe" </dev/null >build/pc/win.log 2>&1
godot --headless --export-release macOS "$PWD/build/pc/Counterweight-Mac.zip" </dev/null >build/pc/mac.log 2>&1
if grep -E "ERROR|WARNING" build/pc/win.log build/pc/mac.log; then exit 1; fi
python3 pc/pack.py build/pc/Counterweight-Mac.zip
# выпускаем только то, что запускается
XDG_DATA_HOME="$PWD/build/pc/home" timeout 60 godot --headless --main-pack "$PWD/build/pc/Counterweight/Counterweight.exe" --fixed-fps 60 --quit-after 900 -- --mode=1 --auto --feed= --say </dev/null >build/pc/run.log 2>&1 || true
grep -q "ИГРАЕТ ВЕРСИЯ $n .*экран компьютера" build/pc/run.log && ! grep -E "SCRIPT ERROR|Parse Error|Failed to load" build/pc/run.log || { head -20 build/pc/run.log; exit 1; }
cp pc/windows.txt "build/pc/Counterweight/Как запустить.txt"
(cd build/pc && python3 -c "import shutil; shutil.make_archive('Counterweight-Windows','zip','.','Counterweight')")
# та же игра одним файлом: установленная программа при запуске читает version.json и обновляется сама
rm -f build/pc/game-*.pck
godot --headless --export-pack Windows "$PWD/build/pc/game-$n.pck" </dev/null >build/pc/pack.log 2>&1
printf '{"build": %s, "base": %s, "file": "game-%s.pck", "size": %s, "sha256": "%s"}\n' "$n" "${BASE:-19}" "$n" "$(wc -c < build/pc/game-$n.pck | tr -d ' ')" "$(python3 -c "import hashlib,sys;print(hashlib.sha256(open(sys.argv[1],'rb').read()).hexdigest())" build/pc/game-$n.pck)" > build/pc/version.json
cat build/pc/version.json
ls -la build/pc/*.zip build/pc/*.pck
