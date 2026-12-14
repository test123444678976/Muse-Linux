#!/bin/bash
# Muse Linux 1.0 - Inspire Edition
# Build Script - Debian 13 Trixie Base
set -Eeuo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ $EUID -eq 0 ]]; then
  SUDO=""
else
  command -v sudo >/dev/null 2>&1 || { echo "Este script precisa de privilégios de administrador." >&2; exit 1; }
  SUDO="sudo"
fi

if [[ -r /etc/os-release ]]; then
  # shellcheck source=/dev/null
  . /etc/os-release
fi

if [[ "${ID:-}" != "debian" || "${VERSION_CODENAME:-}" != "trixie" ]]; then
  echo "Erro: a build deve ser executada numa máquina ou contentor Debian 13 (Trixie)." >&2
  exit 1
fi

echo "💜 A construir Muse Linux 1.0..."

# 1. Dependências
$SUDO apt-get update
$SUDO apt-get install -y live-build debootstrap squashfs-tools xorriso isolinux curl ca-certificates python3

# 2. Limpar build anterior
rm -rf "$ROOT_DIR/build"
mkdir -p "$ROOT_DIR/build"
cd "$ROOT_DIR/build"

# 3. Configuração do Live-Build
lb config \
  --distribution trixie \
  --architectures amd64 \
  --binary-images iso-hybrid \
  --archive-areas "main contrib non-free non-free-firmware" \
  --debian-installer live \
  --iso-volume "MUSE_LINUX_1.0" \
  --iso-application "Muse Linux" \
  --iso-preparer "Muse Team" \
  --iso-publisher "Muse Linux - https://github.com/test123444678976/Muse-Linux" \
  --bootappend-live "boot=live quiet splash plymouth.ignore-serial-consoles" \
  --memtest none \
  --win32-loader false \
  --apt-indices false \
  --apt-recommends true \
  --security true \
  --firmware-chroot false \
  --firmware-binary false

# 4. Configuração extra do boot
mkdir -p config/bootloaders/isolinux
cat > config/bootloaders/isolinux/isolinux.cfg << 'EOF'
DEFAULT muse
LABEL muse
  MENU LABEL ^Muse Linux 1.0
  KERNEL /live/vmlinuz
  APPEND boot=live quiet splash plymouth.ignore-serial-consoles

LABEL muse-safe
  MENU LABEL Muse Linux (Safe Mode)
  KERNEL /live/vmlinuz
  APPEND boot=live nomodeset quiet splash plymouth.ignore-serial-consoles

LABEL install
  MENU LABEL ^Install Muse Linux
  KERNEL /install/vmlinuz
  APPEND vga=788 --- quiet 
EOF

# 5. Copiar a tua config (packages, branding, hooks)
echo "📦 A copiar config..."
cp -r ../config/* config/

# 6. Fetch VS Code for installation in the chroot hook
mkdir -p config/includes.chroot/tmp
if ! curl --fail --location --silent --show-error --retry 5 --retry-delay 3 \
  "https://code.visualstudio.com/sha/download?build=stable&os=linux-deb-x64" \
  --output config/includes.chroot/tmp/vscode.deb; then
  rm -f config/includes.chroot/tmp/vscode.deb
  echo "⚠️ VS Code não pôde ser descarregado neste momento; a ISO continuará sem o pacote."
fi

chmod +x config/hooks/normal/*.hook.chroot

# Muse branding assets used by Plymouth and LightDM.
mkdir -p \
  config/includes.chroot/usr/share/muse \
  config/includes.chroot/usr/share/plymouth/themes/muse

python3 - <<'PY'
from pathlib import Path
import struct
import zlib
import binascii

root = Path("config/includes.chroot/usr/share")

def png(path: Path, rgb: tuple[int, int, int], width: int = 64, height: int = 64) -> None:
    raw = b"".join(
        b"\x00" + bytes(rgb) * width for _ in range(height)
    )

    def chunk(kind: bytes, payload: bytes) -> bytes:
        return (
            struct.pack(">I", len(payload))
            + kind
            + payload
            + struct.pack(">I", binascii.crc32(kind + payload) & 0xffffffff)
        )

    data = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(raw))
        + chunk(b"IEND", b"")
    )

    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)

png(root / "muse/logo.png", (109, 40, 217))
png(root / "muse/wallpaper.png", (23, 5, 51), 1280, 720)

theme = root / "plymouth/themes/muse"
png(theme / "logo.png", (167, 139, 250))
png(theme / "progress_box.png", (90, 45, 130), 320, 20)
png(theme / "progress_bar.png", (167, 139, 250), 320, 20)
PY

# 7. Branding extra
echo "muse" > config/includes.chroot/etc/hostname
echo "Muse Linux 1.0 - Inspire Edition" > config/includes.chroot/etc/muse-version
echo "127.0.0.1 localhost muse" > config/includes.chroot/etc/hosts

# 8. Build!
echo "🔨 A compilar ISO... isto pode demorar 10-20 min"
$SUDO lb build

# 9. Mover ISO final
mkdir -p ../iso
mv live-image-amd64.hybrid.iso ../iso/muse-linux-1.0-amd64.iso

echo ""
echo "✅ PRONTO!"
echo "📁 ISO em: iso/muse-linux-1.0-amd64.iso"
echo "💜 Muse Linux 1.0 criado com sucesso!"
ls -lh ../iso/

