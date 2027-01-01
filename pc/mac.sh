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
echo "Скачиваю игру (около 110 МБ)..."
get() { curl -fL --retry 3 --progress-bar "$1" -o "$2" || { echo "Не скачалось. Проверь интернет и запусти команду ещё раз."; exit 1; }; }
if [ "${URL#*.zip}" != "$URL" ] && curl -fsIL "$URL.0" >/dev/null 2>&1; then      # большой архив лежит двумя кусками
  get "$URL.0" "$TMP/0"; get "$URL.1" "$TMP/1"; cat "$TMP/0" "$TMP/1" > "$TMP/game.zip"; rm "$TMP/0" "$TMP/1"
else get "$URL" "$TMP/game.zip"; fi
ditto -x -k "$TMP/game.zip" "$TMP/app"
[ -d "$TMP/app/Counterweight.app" ] || { echo "Архив повреждён, запусти команду ещё раз."; exit 1; }
mkdir -p "$TO"
if [ -d "$TO/Counterweight.app" ]; then rm -rf "$TO/Counterweight.app"; fi      # прежняя версия игры; прогресс лежит отдельно
ditto "$TMP/app/Counterweight.app" "$TO/Counterweight.app"
echo "Готово: игра в папке «Программы» твоего пользователя ($TO). Открываю."
open "$TO/Counterweight.app"
