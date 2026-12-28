#!/bin/zsh
# Compila e crea Meda.app in questa cartella.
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
codesign --force --sign - $app
echo "Pronta: $PWD/$app"
