#!/bin/zsh
# Compila e crea Meda.app e Meda.dmg in questa cartella.
set -e
cd "${0:A:h}"
swift build -c release --product Meda
app=Meda.app
mkdir -p $app/Contents/MacOS $app/Contents/Resources
cp .build/release/Meda $app/Contents/MacOS/
cp Risorse/Info.plist $app/Contents/
# Percorsi completi: actool condivide un processo con altre compilazioni e sbaglierebbe cartella.
xcrun actool $PWD/Risorse/Meda.icon --compile $PWD/$app/Contents/Resources --app-icon Meda --platform macosx --minimum-deployment-target 26.0 --output-partial-info-plist $PWD/.build/icona.plist --output-format human-readable-text
rsync -a --delete Risorse/exiftool $app/Contents/Resources/
cp Icone/png/icon-*.png Risorse/portfolio.png Risorse/intro.m4a $app/Contents/Resources/
# Sparkle, per gli aggiornamenti: solo Apple Silicon e senza i servizi per le app in sandbox.
fw=$app/Contents/Frameworks/Sparkle.framework
mkdir -p $app/Contents/Frameworks
rm -rf $fw
ditto --arch arm64 .build/artifacts/sparkle/Sparkle/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework $fw
rm -rf $fw/XPCServices $fw/Versions/B/XPCServices
codesign --force --sign - $fw/Versions/B/Autoupdate
codesign --force --sign - $fw/Versions/B/Updater.app
codesign --force --sign - $fw
codesign --force --sign - $app
# Finestra di installazione: sfondo e posizioni stanno in dmg/. dmgbuild si installa da solo in .build.
dmgbuild=.build/dmgbuild/bin/dmgbuild
[[ -x $dmgbuild ]] || { python3 -m venv .build/dmgbuild && .build/dmgbuild/bin/pip install -q dmgbuild==2.0.0 }
$dmgbuild -s dmg/finestra.py -D app=$app -D sfondo=dmg/sfondo.png Meda Meda.dmg >/dev/null
echo "Pronti: $PWD/$app e $PWD/Meda.dmg"
