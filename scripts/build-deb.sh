#!/usr/bin/env bash
set -euo pipefail

# Использование: ./scripts/build-deb.sh <out_dir> [override_version]
OUT_DIR="${1:-/work/dist}"
OVERRIDE_VERSION="${2:-}"
DOWNLOAD_URL="https://pascalabc.net/downloads/PascalABCNETLinux.zip"

export DEBIAN_FRONTEND=noninteractive

echo "=== Установка инструментов упаковки ==="
apt-get update
apt-get install -y --no-install-recommends \
  ca-certificates \
  curl \
  unzip \
  dpkg-dev \
  fakeroot \
  mono-utils \
  icoutils

WORKDIR="/tmp/pabc-pkg"
UNZIP_DIR="$WORKDIR/unzip"
PKG_DIR="$WORKDIR/pkg"

rm -rf "$WORKDIR"
mkdir -p "$UNZIP_DIR" "$PKG_DIR" "$OUT_DIR"

echo "=== Скачивание официального архива PascalABCNETLinux.zip ==="
curl -fL --retry 3 "$DOWNLOAD_URL" -o "$WORKDIR/PascalABCNETLinux.zip"

echo "=== Распаковка архива ==="
unzip -q "$WORKDIR/PascalABCNETLinux.zip" -d "$UNZIP_DIR"

# Поддержка как архива с корневой папкой PascalABCNETLinux/, так и плоского архива
MAIN_EXE=$(find "$UNZIP_DIR" -maxdepth 3 -iname 'PascalABCNETLinux.exe' | head -n1 || true)
if [ -z "$MAIN_EXE" ]; then
  echo "Ошибка: не найден PascalABCNETLinux.exe внутри архива!" >&2
  exit 1
fi
SRC_ROOT=$(dirname "$MAIN_EXE")

# Определяем версию напрямую из метаданных .NET-сборки
if [ -n "$OVERRIDE_VERSION" ]; then
  PKG_VERSION="$OVERRIDE_VERSION"
else
  PKG_VERSION=$(monodis --assembly "$MAIN_EXE" 2>/dev/null | awk '/^Version:/ {print $2; exit}' || true)
  if ! [[ "${PKG_VERSION:-}" =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
    PKG_VERSION="4.0.0+$(date -u +%Y%m%d)"
  fi
fi
echo "Определена версия PascalABC.NET: $PKG_VERSION"

# Копируем файлы в /usr/lib/pascalabcnet
mkdir -p "$PKG_DIR/usr/lib/pascalabcnet"
cp -a "$SRC_ROOT"/. "$PKG_DIR/usr/lib/pascalabcnet/"

# Нормализуем права доступа
find "$PKG_DIR/usr/lib/pascalabcnet" -type d -exec chmod 0755 {} +
find "$PKG_DIR/usr/lib/pascalabcnet" -type f -exec chmod 0644 {} +

# Создаём исполняемые обёртки в /usr/bin
mkdir -p "$PKG_DIR/usr/bin"

cat > "$PKG_DIR/usr/bin/pascalabcnet" <<'EOF'
#!/usr/bin/env bash
export MONO_IOMAP=all
export MONO_REGISTRY_PATH="${MONO_REGISTRY_PATH:-$HOME/.config/pascalabcnet/registry}"
export MONO_HELP_VIEWER="${MONO_HELP_VIEWER:-kchmviewer}"
mkdir -p "$MONO_REGISTRY_PATH"
if [ ! -w "$PWD" ]; then
  cd "$HOME" || true
fi
exec mono /usr/lib/pascalabcnet/PascalABCNETLinux.exe "$@"
EOF
chmod 0755 "$PKG_DIR/usr/bin/pascalabcnet"
ln -s pascalabcnet "$PKG_DIR/usr/bin/PascalABCNETLinux"

if [ -f "$PKG_DIR/usr/lib/pascalabcnet/pabcnetc.exe" ]; then
  cat > "$PKG_DIR/usr/bin/pabcnetc" <<'EOF'
#!/usr/bin/env bash
export MONO_IOMAP=all
exec mono /usr/lib/pascalabcnet/pabcnetc.exe "$@"
EOF
  chmod 0755 "$PKG_DIR/usr/bin/pabcnetc"
fi

if [ -f "$PKG_DIR/usr/lib/pascalabcnet/pabcnetcclear.exe" ]; then
  cat > "$PKG_DIR/usr/bin/pabcnetcclear" <<'EOF'
#!/usr/bin/env bash
export MONO_IOMAP=all
exec mono /usr/lib/pascalabcnet/pabcnetcclear.exe "$@"
EOF
  chmod 0755 "$PKG_DIR/usr/bin/pabcnetcclear"
fi

# Извлекаем иконку напрямую из PascalABCNETLinux.exe (с SVG-фоллбэком)
ICON_TMP="$WORKDIR/icons"
mkdir -p "$ICON_TMP"
if wrestool -x -t 14 "$MAIN_EXE" -o "$ICON_TMP/app.ico" 2>/dev/null && [ -s "$ICON_TMP/app.ico" ]; then
  icotool -x "$ICON_TMP/app.ico" -o "$ICON_TMP" 2>/dev/null || true
fi

INSTALLED_ICON=0
for png in "$ICON_TMP"/*.png; do
  [ -f "$png" ] || continue
  dim=$(file -b "$png" | grep -oE '[0-9]+ x [0-9]+' | head -n1 | tr -d ' ')
  w="${dim%x*}"
  if [[ "$w" =~ ^(16|24|32|48|64|128|256)$ ]]; then
    install -D -m 0644 "$png" "$PKG_DIR/usr/share/icons/hicolor/${w}x${w}/apps/pascalabcnet.png"
    INSTALLED_ICON=1
  fi
done

if [ "$INSTALLED_ICON" -eq 0 ]; then
  mkdir -p "$PKG_DIR/usr/share/icons/hicolor/scalable/apps"
  cat > "$PKG_DIR/usr/share/icons/hicolor/scalable/apps/pascalabcnet.svg" <<'EOF'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
  <rect width="64" height="64" rx="12" fill="#1e4e8c"/>
  <text x="32" y="42" font-family="sans-serif" font-size="26" font-weight="bold" fill="#ffffff" text-anchor="middle">P</text>
</svg>
EOF
fi

# Ярлык для меню приложений (.desktop)
mkdir -p "$PKG_DIR/usr/share/applications"
cat > "$PKG_DIR/usr/share/applications/pascalabcnet.desktop" <<'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=PascalABC.NET
Name[ru]=PascalABC.NET
Comment=PascalABC.NET programming environment
Comment[ru]=Среда программирования PascalABC.NET (Mono)
Exec=pascalabcnet %f
Icon=pascalabcnet
Categories=Development;IDE;Education;
Keywords=pascal;pascalabc;programming;паскаль;программирование;
MimeType=text/x-pascal;
Terminal=false
StartupNotify=true
StartupWMClass=PascalABCNETLinux.exe
EOF

# MIME-ассоциация для файлов .pas
mkdir -p "$PKG_DIR/usr/share/mime/packages"
cat > "$PKG_DIR/usr/share/mime/packages/pascalabcnet.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<mime-info xmlns="http://www.freedesktop.org/standards/shared-mime-info">
  <mime-type type="text/x-pascal">
    <comment>Pascal source code</comment>
    <comment xml:lang="ru">Исходный код Pascal</comment>
    <glob pattern="*.pas"/>
  </mime-type>
</mime-info>
EOF

# Зависимости:
# mono-libraries — в Ubuntu 26.04+; mono-complete — в Ubuntu 22.04/24.04, Zorin OS, Astra Linux 1.7/1.8, Debian 10-12
INSTALLED_SIZE=$(du -sk "$PKG_DIR/usr" | awk '{print $1}')
mkdir -p "$PKG_DIR/DEBIAN"

cat > "$PKG_DIR/DEBIAN/control" <<EOF
Package: pascalabcnet
Version: ${PKG_VERSION}
Section: devel
Priority: optional
Architecture: all
Installed-Size: ${INSTALLED_SIZE}
Maintainer: vex-ru <https://github.com/vex-ru/pascalabc-install>
Homepage: https://pascalabc.net/install-linux-mono/
Depends: mono-runtime, mono-libraries | mono-complete, libgdiplus, xdg-utils, shared-mime-info, desktop-file-utils
Recommends: kchmviewer, fonts-dejavu-core
Description: PascalABC.NET programming environment and compiler (Linux/Mono)
 PascalABC.NET is a modern Pascal programming language and IDE running on Mono.
 Packaged from the official Linux/Mono distribution at pascalabc.net.
EOF

cat > "$PKG_DIR/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database -q /usr/share/applications || true
fi
if command -v update-mime-database >/dev/null 2>&1; then
  update-mime-database /usr/share/mime >/dev/null 2>&1 || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor >/dev/null 2>&1 || true
fi
exit 0
EOF

cat > "$PKG_DIR/DEBIAN/postrm" <<'EOF'
#!/bin/sh
set -e
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database -q /usr/share/applications || true
fi
if command -v update-mime-database >/dev/null 2>&1; then
  update-mime-database /usr/share/mime >/dev/null 2>&1 || true
fi
exit 0
EOF

chmod 0755 "$PKG_DIR/DEBIAN/postinst" "$PKG_DIR/DEBIAN/postrm"

DEB_NAME="pascalabcnet_${PKG_VERSION}_all.deb"
echo "=== Сборка пакета $OUT_DIR/$DEB_NAME ==="
fakeroot dpkg-deb --build "$PKG_DIR" "$OUT_DIR/$DEB_NAME"
echo "$PKG_VERSION" > "$OUT_DIR/VERSION"
ls -lh "$OUT_DIR/$DEB_NAME"