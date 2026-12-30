#!/bin/zsh
# Crea appcast.xml, il file che annuncia la versione nuova alle app installate.
# Va caricato in ogni release insieme a Meda.dmg, altrimenti il controllo non trova niente.
# Uso: ./annuncio.sh note.md   (dopo ./costruisci.sh; serve la chiave di firma "meda" nel Portachiavi)
set -e
note=${1:A}
cd "${0:A:h}"
versione=$(defaults read $PWD/Meda.app/Contents/Info CFBundleShortVersionString)
prova=$(mktemp -d)
cp Meda.dmg $prova/
cp $note $prova/Meda.md
.build/artifacts/sparkle/Sparkle/bin/generate_appcast --account meda --embed-release-notes --maximum-deltas 0 \
  --download-url-prefix "https://github.com/MEPoss/meda/releases/download/v$versione/" \
  --link https://meda-landing.vercel.app $prova
cp $prova/appcast.xml .
echo "Creato: $PWD/appcast.xml per la $versione"
