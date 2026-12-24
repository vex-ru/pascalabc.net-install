#!/usr/bin/env bash
set -euo pipefail

REPO_SLUG="vex-ru/pascalabc.net-install"
DIRECT_URL="https://pascalabc.net/downloads/PascalABCNETLinux.zip"

_CLEANUP_DIR=""
cleanup() {
  if [ -n "${_CLEANUP_DIR:-}" ] && [ -d "$_CLEANUP_DIR" ]; then
    rm -rf "$_CLEANUP_DIR"
  fi
}
trap cleanup EXIT

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

info() { echo -e "${BLUE}[INFO]${NC} $*"; }
ok()   { echo -e "${GREEN}[OK]${NC} $*"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $*"; }
err()  { echo -e "${RED}[ERR]${NC} $*" >&2; }

run_root() {
  if [ "${EUID:-$(id -u)}" -eq 0 ]; then
    "$@"
  elif command -v sudo >/dev/null 2>&1; then
    sudo "$@"
  else
    err "Требуются права суперпользователя (root / sudo)."
    exit 1
  fi
}

usage() {
  cat <<EOF
Установщик PascalABC.NET (Linux/Mono) — https://github.com/${REPO_SLUG}

Использование:
  bash install.sh [опции]

Опции:
  --direct      Установить напрямую из официального архива pascalabc.net (минуя GitHub Releases)
  --uninstall   Удалить установленный PascalABC.NET
  -h, --help    Показать эту справку
EOF
}

uninstall_pabc() {
  info "Удаление PascalABC.NET..."
  if dpkg -s pascalabcnet >/dev/null 2>&1; then
    run_root apt-get remove -y pascalabcnet
  else
    run_root rm -rf /usr/lib/pascalabcnet \
      /usr/bin/pascalabcnet /usr/bin/PascalABCNETLinux \
      /usr/bin/pabcnetc /usr/bin/pabcnetcclear \
      /usr/share/applications/pascalabcnet.desktop \
      /usr/share/mime/packages/pascalabcnet.xml
  fi
  ok "PascalABC.NET удалён."
}

install_direct() {
  info "Прямая установка из официального архива ${DIRECT_URL}..."
  run_root apt-get update
  if apt-cache show mono-libraries >/dev/null 2>&1; then
    run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y \
      curl unzip ca-certificates mono-runtime mono-libraries libgdiplus xdg-utils shared-mime-info desktop-file-utils
  else
    run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y \
      curl unzip ca-certificates mono-runtime mono-complete libgdiplus xdg-utils shared-mime-info desktop-file-utils
  fi

  _CLEANUP_DIR=$(mktemp -d /tmp/pabc-direct.XXXXXX)
  local tmp_dir="$_CLEANUP_DIR"
  local exe_path src_root

  curl -fL --progress-bar "$DIRECT_URL" -o "$tmp_dir/PascalABCNETLinux.zip"
  unzip -q "$tmp_dir/PascalABCNETLinux.zip" -d "$tmp_dir/unzip"

  exe_path=$(find "$tmp_dir/unzip" -maxdepth 3 -iname 'PascalABCNETLinux.exe' | head -n1 || true)
  if [ -z "$exe_path" ]; then
    err "Не найден PascalABCNETLinux.exe в архиве!"
    exit 1
  fi
  src_root=$(dirname "$exe_path")

  run_root rm -rf /usr/lib/pascalabcnet
  run_root mkdir -p /usr/lib/pascalabcnet
  run_root cp -a "$src_root"/. /usr/lib/pascalabcnet/

  run_root tee /usr/bin/pascalabcnet >/dev/null <<'EOF'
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
  run_root chmod 0755 /usr/bin/pascalabcnet
  run_root ln -sf pascalabcnet /usr/bin/PascalABCNETLinux

  if [ -f /usr/lib/pascalabcnet/pabcnetc.exe ]; then
    run_root tee /usr/bin/pabcnetc >/dev/null <<'EOF'
#!/usr/bin/env bash
export MONO_IOMAP=all
exec mono /usr/lib/pascalabcnet/pabcnetc.exe "$@"
EOF
    run_root chmod 0755 /usr/bin/pabcnetc
  fi

  run_root tee /usr/share/applications/pascalabcnet.desktop >/dev/null <<'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=PascalABC.NET
Comment=Среда программирования PascalABC.NET (Mono)
Exec=pascalabcnet %f
Categories=Development;IDE;Education;
MimeType=text/x-pascal;
Terminal=false
StartupNotify=true
EOF
  run_root update-desktop-database -q /usr/share/applications || true
  ok "PascalABC.NET установлен напрямую!"
}

install_from_release() {
  if ! command -v dpkg >/dev/null 2>&1 || ! command -v apt-get >/dev/null 2>&1; then
    err "Этот скрипт предназначен для Debian/Ubuntu-совместимых систем (apt/dpkg)."
    exit 1
  fi

  if ! command -v curl >/dev/null 2>&1; then
    info "Установка curl..."
    run_root apt-get update
    run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y curl ca-certificates
  fi

  local api_url="https://api.github.com/repos/${REPO_SLUG}/releases/latest"
  info "Поиск последнего релиза в ${REPO_SLUG}..."

  local release_json deb_url sums_url
  release_json=$(curl -fsSL "$api_url" || true)

  deb_url=$(printf '%s\n' "$release_json" \
    | grep -oE '"browser_download_url": *"[^"]+"' \
    | cut -d'"' -f4 \
    | grep -E '_all\.deb$' \
    | head -n1 || true)

  sums_url=$(printf '%s\n' "$release_json" \
    | grep -oE '"browser_download_url": *"[^"]+"' \
    | cut -d'"' -f4 \
    | grep -E 'SHA256SUMS\.txt$' \
    | head -n1 || true)

  if [ -z "$deb_url" ]; then
    warn "Готовый релиз не найден (или недоступен GitHub API). Переключаемся на прямую установку с pascalabc.net..."
    install_direct
    return
  fi

  _CLEANUP_DIR=$(mktemp -d /tmp/pabc-install.XXXXXX)
  local tmp_dir="$_CLEANUP_DIR"
  local deb_file="$tmp_dir/$(basename "$deb_url")"

  info "Скачивание $(basename "$deb_url")..."
  curl -fL --progress-bar "$deb_url" -o "$deb_file"

  if [ -n "$sums_url" ] && command -v sha256sum >/dev/null 2>&1; then
    info "Проверка контрольной суммы SHA256..."
    curl -fsSL "$sums_url" -o "$tmp_dir/SHA256SUMS.txt"
    (
      cd "$tmp_dir"
      grep "$(basename "$deb_file")" SHA256SUMS.txt | sha256sum -c -
    )
  fi

  info "Установка PascalABC.NET и среды Mono..."
  run_root apt-get update
  run_root env DEBIAN_FRONTEND=noninteractive apt-get install -y "$deb_file"

  ok "PascalABC.NET успешно установлен!"
  echo -e "Запуск среды (IDE): ${GREEN}pascalabcnet${NC} или из меню приложений («PascalABC.NET»)."
  if command -v pabcnetc >/dev/null 2>&1; then
    echo -e "Консольный компилятор: ${GREEN}pabcnetc program.pas${NC}"
  fi
}

main() {
  local mode="install"
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --direct)    mode="direct" ;;
      --uninstall) mode="uninstall" ;;
      -h|--help)   usage; exit 0 ;;
      *) err "Неизвестный аргумент: $1"; usage; exit 1 ;;
    esac
    shift
  done

  case "$mode" in
    uninstall) uninstall_pabc ;;
    direct)    install_direct ;;
    install)   install_from_release ;;
  esac
}

main "$@"