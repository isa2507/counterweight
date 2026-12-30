#!/bin/bash
# Проект для Xcode: ios/build.sh. Нужен Godot 4.8 с шаблонами экспорта iOS, macOS не нужен.
# Итог: build/ios/Counterweight-iPhone/ и такой же .zip. Что делать дальше: ios/README.md
set -e
cd "$(dirname "$0")/.."
out=build/ios/Counterweight-iPhone
rm -rf build/ios && mkdir -p $out
godot --headless --export-release iOS $out/Counterweight.ipa </dev/null >build/ios/export.log 2>&1 || { grep -A3 ERROR build/ios/export.log; exit 1; }
python3 - $out <<'P'
import plistlib, re, shutil, sys
from pathlib import Path
out = Path(sys.argv[1])
for d in out.glob('libgodot_camera.*'): shutil.rmtree(d)      # камера не нужна, проект на неё не ссылается
for f in out.glob('*.xcframework/Info.plist'):                 # только сам телефон: библиотеки для симулятора удваивают размер
    p = plistlib.loads(f.read_bytes())
    for lib in list(p['AvailableLibraries']):
        if lib['SupportedPlatform'] != 'ios' or 'SupportedPlatformVariant' in lib:
            p['AvailableLibraries'].remove(lib)
            if (f.parent / lib['LibraryIdentifier']).exists(): shutil.rmtree(f.parent / lib['LibraryIdentifier'])
    assert [(f.parent / l['LibraryIdentifier'] / l['LibraryPath']).exists() for l in p['AvailableLibraries']] == [True], f
    f.write_bytes(plistlib.dumps(p))
f = out / 'Counterweight.xcodeproj/project.pbxproj'
s = f.read_text()
s, n = re.subn(r'DEVELOPMENT_TEAM = ABCDE12345;', 'DEVELOPMENT_TEAM = "";', s)      # команду человек выбирает сам
assert n == 2 and 'Apple Distribution";\n\t\t\t\tCODE_SIGN_STYLE' not in s
f.write_text(s)
P
cp ios/README.md "$out/КАК-УСТАНОВИТЬ.md"
cp ios/install.sh $out/postavit-na-iphone.sh
(cd build/ios && zip -qr9 Counterweight-iPhone.zip Counterweight-iPhone)
du -sh $out build/ios/Counterweight-iPhone.zip
