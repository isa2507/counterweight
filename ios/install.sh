#!/bin/bash
# Скачивает и собирает «Противовес», ставит на все подключённые iPhone и iPad. Запуск на Mac:
#   bash <(curl -fsSL https://raw.githubusercontent.com/isa2507/counterweight/main/ios/install.sh)
# Из папки с проектом: bash postavit-na-iphone.sh [папка проекта]. Тогда ничего не скачивает.
# Нужны Xcode, добавленный в него Apple ID и телефон или планшет на кабеле. Файлы игры не меняет.
n=12                                    # номер установки: растёт, только когда меняется движок или weight/boot.gd
zip=https://github.com/isa2507/counterweight/releases/download/ios-$n/Counterweight-iPhone.zip
here=$(cd "$(dirname "$0")" 2>/dev/null && pwd)
net=
[ -d "$here/Counterweight.xcodeproj" ] || { net=1; here=$HOME/Library/Caches/Counterweight/ios-$n/Counterweight-iPhone; }
dir=${1:-$here}
app=com.protivoves.counterweight
out=$HOME/Library/Developer/Xcode/DerivedData/Counterweight-iPhone-$n
log=$out/build.log
stop() { echo; echo "СТОП: $1"; shift; for line in "$@"; do echo "  $line"; done; exit 1; }

dev_mode() {
  stop "на $name выключен режим разработчика" "На нём: Настройки, Конфиденциальность и безопасность, в самом низу «Режим разработчика»: включи." \
    "$name перезагрузится. Разблокируй его, нажми «Включить» и введи код-пароль." "Потом запусти скрипт снова."
}

if [ -n "$net" ] && [ -z "$1" ] && [ ! -d "$dir/Counterweight.xcodeproj" ]; then
  echo "0/5 Скачиваю игру, около 60 МБ. Это один раз"
  box=$(dirname "$dir")
  mkdir -p "$box"
  curl -fL --retry 3 --progress-bar -o "$box/game.zip" "$zip" || stop "не скачалось" "Проверь интернет и запусти снова."
  rm -rf "$box/new"; unzip -q "$box/game.zip" -d "$box/new" && mv "$box/new/Counterweight-iPhone" "$dir" || stop "архив не распаковался" "Запусти снова."
  rm -rf "$box/new" "$box/game.zip"
fi
[ -d "$dir/Counterweight.xcodeproj" ] || stop "не нашёл проект в $dir"
cd "$dir" || exit 1
mkdir -p "$out"

echo "1/5 Ищу iPhone и iPad"
seen=$(xcrun devicectl list devices 2>/dev/null | grep -E 'iPhone|iPad' | grep -v unavailable)
devices=$(echo "$seen" | grep -oE '[0-9A-F]{8}-[0-9A-F]{16}|[0-9a-f]{40}')
[ -n "$devices" ] || stop "ни iPhone, ни iPad не видно" "Подключи кабель, разблокируй устройство и нажми на нём «Доверять»."

echo "2/5 Ищу твою команду в Xcode"
team=$(defaults read com.apple.dt.Xcode 2>/dev/null | grep -oE 'teamID = "?[A-Z0-9]{10}' | grep -oE '[A-Z0-9]{10}$' | sort -u | head -1)
[ -n "$team" ] || team=$(security find-certificate -c "Apple Development" -p 2>/dev/null | openssl x509 -noout -subject 2>/dev/null | grep -oE 'OU ?= ?[A-Z0-9]{10}' | grep -oE '[A-Z0-9]{10}$' | head -1)
[ -n "$team" ] || { open -a Xcode; stop "в Xcode не добавлен Apple ID" "Я открыл Xcode. Меню Xcode, Settings, Accounts, «+», Apple Account: войди своим Apple ID." "Потом запусти скрипт снова."; }

put_on() {
phone=$1
name=iPhone
echo "$seen" | grep "$phone" | grep -q iPad && name=iPad
echo "3/5 Собираю игру для $name. Это несколько минут, держи его разблокированным"
echo "    Если Mac спросит пароль для связки ключей, введи пароль от Mac и нажми «Разрешать всегда»"
xcrun devicectl device info details --device "$phone" 2>/dev/null | grep -iE 'developer ?mode' | grep -qi disabled && dev_mode
xcodebuild -project Counterweight.xcodeproj -scheme Counterweight -configuration Release \
  -destination "id=$phone" -destination-timeout 60 -derivedDataPath "$out" \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
  DEVELOPMENT_TEAM="$team" build >"$log" 2>&1 &
pid=$!
trap 'kill $pid 2>/dev/null; echo; exit 1' INT TERM
t=0
while kill -0 $pid 2>/dev/null; do                      # чтобы было видно, что дело идёт
  case "$(grep -oE '^(Compile|Swift|Process|Copy|CpResource|Ld|CodeSign)' "$log" | tail -1)" in
    "") now="жду $name, он должен быть разблокирован" ;;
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

echo "4/5 Ставлю на $name"
game=$out/Build/Products/Release-iphoneos/Counterweight.app
if ! said=$(xcrun devicectl device install app --device "$phone" "$game" 2>&1); then
  echo; echo "СТОП: собралось, но не установилось. Скопируй в чат всё, что ниже:"; echo "$said" | tail -20; exit 1
fi

echo "5/5 Запускаю"
if xcrun devicectl device process launch --device "$phone" $app >/dev/null 2>&1; then
  echo; echo "ГОТОВО: игра открыта на $name. Дальше запускай её по иконке."
else
  echo; echo "ГОТОВО: игра на $name. Осталось один раз ей доверять:"
  echo "  Настройки, Основные, VPN и управление устройством, твой Apple ID, «Доверять»."
  echo "  Потом открой «Противовес» по иконке."
fi
}

bad=0
for d in $devices; do ( put_on "$d" ) || bad=1; done      # не вышло на одном, второе всё равно ставим
exit $bad
