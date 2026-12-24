# PascalABC.NET — установка в Linux одной командой

[![Package & Test](https://github.com/vex-ru/pascalabc-install/actions/workflows/build-release.yml/badge.svg)](https://github.com/vex-ru/pascalabc-install/actions/workflows/build-release.yml)
[![GitHub Release](https://img.shields.io/github/v/release/vex-ru/pascalabc-install?label=%D0%A0%D0%B5%D0%BB%D0%B8%D0%B7)](https://github.com/vex-ru/pascalabc-install/releases/latest)
[![Лицензия скриптов: MIT](https://img.shields.io/badge/%D0%A1%D0%BA%D1%80%D0%B8%D0%BF%D1%82%D1%8B-MIT-blue.svg)](LICENSE)
[![Лицензия PascalABC.NET: LGPLv3](https://img.shields.io/badge/PascalABC.NET-LGPLv3-green.svg)](https://github.com/pascalabcnet/pascalabcnet/blob/master/LICENSE)
![Совместимость](https://img.shields.io/badge/OS-Ubuntu%2022%20%7C%2024%20%7C%2026%20%7C%20Zorin%20OS%20%7C%20Astra%20Linux-brightgreen)

**PascalABC Install** — автоматическая упаковка официальной Linux/Mono-сборки [**PascalABC.NET**](https://pascalabc.net/install-linux-mono/) в нативный `.deb`-пакет и простая установка в одну команду.

> ⚡️ **Установите PascalABC.NET одной командой в терминале Linux:**
> ```bash
> curl -fsSL https://raw.githubusercontent.com/vex-ru/pascalabc.net-install/main/install.sh | bash
> ```

---

## ✨ Возможности

- ✅ **Официальная сборка без перекомпиляции**: пакет собирается напрямую из [`PascalABCNETLinux.zip`](https://pascalabc.net/downloads/PascalABCNETLinux.zip) и еженедельно проверяется на обновления.
- ✅ **Настроено «из коробки»**: уже прописаны `MONO_IOMAP=all`, пользовательский реестр `MONO_REGISTRY_PATH` (без ошибок прав доступа) и кодировки Mono.
- ✅ **Работает на всех новых версиях ОС**: учтён переход на `mono-libraries` в **Ubuntu 26.04** (вместо удалённого `mono-complete`), а каждый релиз тестируется в CI на 5 дистрибутивах.
- ✅ **Интеграция с системой**: иконка и ярлык «PascalABC.NET» в меню приложений, ассоциация файлов `.pas`, а также консольный компилятор `pabcnetc`.

---

## 🐧 Поддерживаемые операционные системы

| Дистрибутив | Версии | Архитектура | Статус тестирования в CI |
|---|---|---|---|
| **Ubuntu** | 22.04 LTS, 24.04 LTS, 26.04 LTS | `amd64`, `arm64` | ✅ Автотест в Docker |
| **Zorin OS** | 17, 18 | `amd64` | ✅ Совместим (база Ubuntu 22/24) |
| **Astra Linux** | 1.7 (Debian 10), 1.8 (Debian 12) | `amd64`, `arm64` | ✅ Автотест в Docker |
| **Debian / Linux Mint / Pop!_OS** | Debian 10–12, Mint 21–22 | `amd64`, `arm64` | ✅ Поддерживается |

---

## 📦 Установка, запуск и удаление

### Способ 1: Установка одной командой (рекомендуется)

```bash
curl -fsSL https://raw.githubusercontent.com/vex-ru/pascalabc-install/main/install.sh | bash
```

Если хотите установить напрямую с `pascalabc.net` в обход GitHub Releases:
```bash
curl -fsSL https://raw.githubusercontent.com/vex-ru/pascalabc-install/main/install.sh | bash -s -- --direct
```

### Способ 2: Ручная установка `.deb`-пакета

1. Скачайте файл `pascalabcnet_*_all.deb` из раздела [Releases](https://github.com/vex-ru/pascalabc-install/releases/latest).
2. Установите через `apt` (подтянет Mono и `libgdiplus` автоматически):
   ```bash
   sudo apt update
   sudo apt install ./pascalabcnet_*_all.deb
   ```

### Запуск

- **Графическая среда (IDE)**: нажмите на «PascalABC.NET» в меню приложений или выполните:
  ```bash
  pascalabcnet
  ```
- **Консольный компилятор**:
  ```bash
  pabcnetc hello.pas
  mono hello.exe
  ```

### Удаление

```bash
sudo apt remove pascalabcnet
```
Или через скрипт:
```bash
curl -fsSL https://raw.githubusercontent.com/vex-ru/pascalabc-install/main/install.sh | bash -s -- --uninstall
```

---

## 🔧 Примечания и советы

### Встроенная справка (F1)
Для просмотра `.chm`-справки по клавише `F1` можно установить `kchmviewer` (опционально):
```bash
sudo apt install kchmviewer
```

### Графические модули под Linux
Под Mono в Linux работает стандартный графический модуль **`GraphABC`**, консольные программы и модули проверки заданий (`LightPT`). Модули на базе Windows WPF (`GraphWPF` / `Graph3D`) требуют Windows Presentation Foundation и в Linux нативно не поддерживаются.

---

## 📜 Лицензия

- **PascalABC.NET**: [LGPLv3](https://github.com/pascalabcnet/pascalabcnet/blob/master/LICENSE).
- **Скрипты упаковки и установки**: [MIT](LICENSE).
```

---

### Быстрое создание репозитория у себя на ПК

```bash
mkdir -p pascalabc-install/.github/workflows pascalabc-install/scripts
cd pascalabc-install
git init -b main

# Сохраните файлы:
# - .github/workflows/build-release.yml
# - scripts/build-deb.sh
# - install.sh
# - README.md

chmod +x install.sh scripts/build-deb.sh
git add .
git commit -m "feat: add PascalABC.NET Linux/Mono .deb packager, CI smoke tests and one-line installer"

# Создайте пустой репозиторий pascalabc-install на GitHub и запушьте:
git remote add origin https://github.com/vex-ru/pascalabc-install.git
git push -u origin main
