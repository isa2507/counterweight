#!/bin/bash
# Выложить собранное pc/build.sh: pc/release.sh "что нового". Ветка pc хранит только последнюю сборку, прежняя заменяется,
# поэтому хранилище не растёт. Отсюда качают pc/mac.sh, ссылка на Windows и сама игра, когда обновляется.
set -e
cd "$(dirname "$0")/.."
n=$(sed -n 's/^config\/version="\([0-9]*\)"$/\1/p' project.godot)
grep -q "\"build\": $n," build/pc/version.json || { echo "Сначала pc/build.sh: собрана другая версия"; exit 1; }
[ "$(python3 -c "import hashlib,sys;print(hashlib.sha256(open(sys.argv[1],'rb').read()).hexdigest())" build/pc/game-$n.pck)" = "$(sed -n 's/.*"sha256": "\([0-9a-f]*\)".*/\1/p' build/pc/version.json)" ] || { echo "version.json не от этого файла, собери заново"; exit 1; }
pc/check_update.sh
(cd build/pc && rm -f Counterweight-Mac.zip.? && split -b 80M -a 1 -d Counterweight-Mac.zip Counterweight-Mac.zip.)      # GitHub не берёт файл от 100 МБ: Mac едет двумя кусками, pc/mac.sh их склеит
tree=$(for f in Counterweight-Mac.zip.0 Counterweight-Mac.zip.1 Counterweight-Windows.zip game-$n.pck version.json; do printf '100644 blob %s\t%s\n' "$(git hash-object -w "build/pc/$f")" "$f"; done | git mktree)
was=$(git ls-remote origin refs/heads/pc | cut -f1)
new=$(printf 'Версия %s для Mac и Windows\n\n%s\n' "$n" "$1" | git commit-tree "$tree")
git push --force-with-lease="refs/heads/pc:$was" origin "$new:refs/heads/pc"
