#!/bin/bash
# Собирает «Противовес» и ставит на подключённый iPhone. Запуск на Mac: bash postavit-na-iphone.sh [папка проекта]
# Нужны Xcode, добавленный в него Apple ID и iPhone на кабеле. Файлы игры не меняет.
here=$(cd "$(dirname "$0")" && pwd)
[ -d "$here/Counterweight.xcodeproj" ] || here=$HOME/Downloads/Counterweight-iPhone
dir=${1:-$here}
app=com.protivoves.counterweight
out=$HOME/Library/Developer/Xcode/DerivedData/Counterweight-iPhone
log=$out/build.log
stop() { echo; echo "СТОП: $1"; shift; for line in "$@"; do echo "  $line"; done; exit 1; }

dev_mode() {
  stop "на iPhone выключен режим разработчика" "На телефоне: Настройки, Конфиденциальность и безопасность, в самом низу «Режим разработчика»: включи." \
    "Телефон перезагрузится. Разблокируй его, нажми «Включить» и введи код-пароль телефона." "Потом запусти скрипт снова."
}

[ -d "$dir/Counterweight.xcodeproj" ] || stop "не нашёл проект в $dir" "Распакуй архив двойным нажатием в «Загрузках» и запусти снова."
cd "$dir" || exit 1
mkdir -p "$out"

echo "1/5 Ищу телефон"
phone=$(xcrun devicectl list devices 2>/dev/null | grep iPhone | grep -v unavailable | grep -oE '[0-9A-F]{8}-[0-9A-F]{16}' | head -1)
[ -n "$phone" ] || stop "iPhone не виден" "Подключи кабель, разблокируй телефон и нажми на нём «Доверять»."
xcrun devicectl device info details --device "$phone" 2>/dev/null | grep -iE 'developer ?mode' | grep -qi disabled && dev_mode

echo "2/5 Ищу твою команду в Xcode"
team=$(defaults read com.apple.dt.Xcode 2>/dev/null | grep -oE 'teamID = "?[A-Z0-9]{10}' | grep -oE '[A-Z0-9]{10}$' | sort -u | head -1)
[ -n "$team" ] || team=$(security find-certificate -c "Apple Development" -p 2>/dev/null | openssl x509 -noout -subject 2>/dev/null | grep -oE 'OU ?= ?[A-Z0-9]{10}' | grep -oE '[A-Z0-9]{10}$' | head -1)
[ -n "$team" ] || { open -a Xcode; stop "в Xcode не добавлен Apple ID" "Я открыл Xcode. Меню Xcode, Settings, Accounts, «+», Apple Account: войди своим Apple ID." "Потом запусти скрипт снова."; }

echo "3/5 Собираю игру. Это несколько минут, телефон держи разблокированным"
echo "    Если Mac спросит пароль для связки ключей, введи пароль от Mac и нажми «Разрешать всегда»"
xcodebuild -project Counterweight.xcodeproj -scheme Counterweight -configuration Release \
  -destination "id=$phone" -destination-timeout 60 -derivedDataPath "$out" \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
  DEVELOPMENT_TEAM="$team" build >"$log" 2>&1 &
pid=$!
trap 'kill $pid 2>/dev/null; echo; exit 1' INT TERM
t=0
while kill -0 $pid 2>/dev/null; do                      # чтобы было видно, что дело идёт
  case "$(grep -oE '^(Compile|Swift|Process|Copy|CpResource|Ld|CodeSign)' "$log" | tail -1)" in
    "") now="жду телефон, он должен быть разблокирован" ;;
    Ld) now="склеиваю игру" ;;
    CodeSign) now="подписываю. Если надолго, поищи на Mac окно с паролем" ;;
    *) now="собираю" ;;
  esac
  printf '\r    %d:%02d  %s\033[K' $((t / 60)) $((t % 60)) "$now"
  sleep 1; t=$((t + 1))
done
echo
if ! wait $pid; then
  grep -q 'Developer Mode disabled' "$log" && dev_mode
  echo; echo "СТОП: сборка не прошла. Скопируй в чат всё, что ниже:"
  grep -E 'error:|not installed' "$log" | sort -u | head -15 | grep . || tail -25 "$log"
  exit 1
fi
trap - INT TERM

echo "4/5 Ставлю на телефон"
game=$out/Build/Products/Release-iphoneos/Counterweight.app
if ! said=$(xcrun devicectl device install app --device "$phone" "$game" 2>&1); then
  echo; echo "СТОП: собралось, но не установилось. Скопируй в чат всё, что ниже:"; echo "$said" | tail -20; exit 1
fi

echo "5/5 Запускаю"
if xcrun devicectl device process launch --device "$phone" $app >/dev/null 2>&1; then
  echo; echo "ГОТОВО: игра открыта на телефоне. Дальше запускай её по иконке."
else
  echo; echo "ГОТОВО: игра на телефоне. Осталось один раз ей доверять:"
  echo "  Настройки, Основные, VPN и управление устройством, твой Apple ID, «Доверять»."
  echo "  Потом открой «Противовес» по иконке."
fi
