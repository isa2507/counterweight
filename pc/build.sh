#!/bin/bash
# Сборки для компьютера: pc/build.sh. Нужны шаблоны экспорта Windows и macOS. Готовые архивы ложатся в build/pc,
# выкладываются в ветку pc: файлы больше 100 МБ GitHub не берёт, поэтому Windows-версия идёт архивом.
set -e
cd "$(dirname "$0")/.."
n=$(sed -n 's/^config\/version="\([0-9]*\)"$/\1/p' project.godot)
sed -i.bak -E "/^\[preset\.2/,\$ s/^(application\/(file|product)_version=\").*/\1$n.0.0.0\"/; /^\[preset\.3/,\$ s/^(application\/(short_)?version=\").*/\1$n\"/" export_presets.cfg && rm -f export_presets.cfg.bak
mkdir -p build/pc/Counterweight
godot --headless --export-release Windows "$PWD/build/pc/Counterweight/Counterweight.exe" </dev/null >build/pc/win.log 2>&1
godot --headless --export-release macOS "$PWD/build/pc/Counterweight-Mac.zip" </dev/null >build/pc/mac.log 2>&1
if grep -E "ERROR|WARNING" build/pc/win.log build/pc/mac.log; then exit 1; fi
# выпускаем только то, что запускается
XDG_DATA_HOME="$PWD/build/pc/home" timeout 60 godot --headless --main-pack "$PWD/build/pc/Counterweight/Counterweight.exe" --fixed-fps 60 --quit-after 900 -- --mode=1 --auto --feed= --say </dev/null >build/pc/run.log 2>&1 || true
grep -q "ИГРАЕТ ВЕРСИЯ $n .*экран компьютера" build/pc/run.log && ! grep -E "SCRIPT ERROR|Parse Error|Failed to load" build/pc/run.log || { head -20 build/pc/run.log; exit 1; }
cp pc/windows.txt "build/pc/Counterweight/Как запустить.txt"
(cd build/pc && python3 -c "import shutil; shutil.make_archive('Counterweight-Windows','zip','.','Counterweight')")
ls -la build/pc/*.zip
