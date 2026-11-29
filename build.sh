#!/bin/zsh
# Gera Pulso.app nesta pasta. Uso: ./build.sh
set -e
cd "$(dirname "$0")"
APP=Pulso.app
rm -rf $APP
mkdir -p $APP/Contents/MacOS $APP/Contents/Resources

swiftc -O -swift-version 5 -parse-as-library \
  -target arm64-apple-macos13.0 \
  Sources/*.swift -o $APP/Contents/MacOS/Pulso

# Ícone: gera o .icns a partir de Recursos/Pulso.png
ICONSET=$(mktemp -d)/Pulso.iconset; mkdir -p $ICONSET
for t in 16 32 128 256 512; do
  sips -z $t $t Recursos/Pulso.png --out $ICONSET/icon_${t}x${t}.png >/dev/null
  sips -z $((t*2)) $((t*2)) Recursos/Pulso.png --out $ICONSET/icon_${t}x${t}@2x.png >/dev/null
done
iconutil -c icns $ICONSET -o $APP/Contents/Resources/Pulso.icns

cat > $APP/Contents/Info.plist <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Pulso</string>
  <key>CFBundleDisplayName</key><string>Pulso</string>
  <key>CFBundleIdentifier</key><string>io.github.pulso</string>
  <key>CFBundleIconFile</key><string>Pulso</string>
  <key>CFBundleExecutable</key><string>Pulso</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.2</string>
  <key>CFBundleVersion</key><string>3</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
EOF

# Assina com um certificado fixo, se houver um no Acesso às Chaves, para o macOS manter a
# permissão de Acessibilidade entre versões. Sem ele, usa a assinatura provisória (ad-hoc).
IDENTIDADE="${PULSO_SIGN_IDENTITY:-Pulso Local Signing}"
if security find-certificate -c "$IDENTIDADE" >/dev/null 2>&1; then
  codesign --force --sign "$IDENTIDADE" $APP
else
  codesign --force --sign - $APP
fi
echo "Pronto: $(pwd)/$APP"
