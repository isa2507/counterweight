#!/bin/bash
# Ставит COUNTERWEIGHT на Mac одной командой:
# bash <(curl -fsSL https://raw.githubusercontent.com/isa2507/counterweight/main/pc/mac.sh)
# Программа не подписана у Apple. Скачанная браузером, она вызовет предупреждение, а скачанная этой командой откроется сразу.
set -e
URL="${CW_URL:-https://raw.githubusercontent.com/isa2507/counterweight/pc/Counterweight-Mac.zip}"
[ "$(uname)" = Darwin ] || { echo "Эта команда для Mac"; exit 1; }
TO="$HOME/Applications"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
echo "Скачиваю игру (около 65 МБ)..."
curl -fL --retry 3 --progress-bar "$URL" -o "$TMP/game.zip" || { echo "Не скачалось. Проверь интернет и запусти команду ещё раз."; exit 1; }
ditto -x -k "$TMP/game.zip" "$TMP/app"
[ -d "$TMP/app/Counterweight.app" ] || { echo "Архив повреждён, запусти команду ещё раз."; exit 1; }
mkdir -p "$TO"
if [ -d "$TO/Counterweight.app" ]; then rm -rf "$TO/Counterweight.app"; fi      # прежняя версия игры; прогресс лежит отдельно
ditto "$TMP/app/Counterweight.app" "$TO/Counterweight.app"
echo "Готово: игра в папке «Программы» твоего пользователя ($TO). Открываю."
open "$TO/Counterweight.app"
