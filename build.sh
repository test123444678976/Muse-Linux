#!/bin/bash
# Muse Linux 1.0 - Inspire Edition
# Build Script - Debian 13 Trixie Base
set -e

echo "💜 A construir Muse Linux 1.0..."

# 1. Dependências
sudo apt update
sudo apt install -y live-build debootstrap squashfs-tools xorriso isolinux

# 2. Limpar build anterior
rm -rf build
mkdir -p build
cd build

# 3. Configuração do Live-Build
lb config \
  --distribution trixie \
  --architectures amd64 \
  --archive-areas "main contrib non-free non-free-firmware" \
  --debian-installer live \
  --iso-volume "MUSE_LINUX_1.0" \
  --iso-application "Muse Linux" \
  --iso-preparer "Muse Team" \
  --iso-publisher "Muse Linux - https://github.com/teu-user/muse-linux" \
  --bootappend-live "boot=live quiet splash plymouth.ignore-serial-consoles" \
  --memtest none \
  --win32-loader false \
  --debootstrap-options "--include=apt-transport-https,ca-certificates,gnupg" \
  --apt-indices false \
  --apt-recommends true \
  --security true \
  --updates true

# 4. Copiar a tua config (packages, branding, hooks)
echo "📦 A copiar config..."
cp -r ../config/* config/

# 5. Branding extra
echo "muse" > config/includes.chroot/etc/hostname
echo "Muse Linux 1.0 - Inspire Edition" > config/includes.chroot/etc/muse-version
echo "127.0.0.1 localhost muse" > config/includes.chroot/etc/hosts

# 6. Build!
echo "🔨 A compilar ISO... isto pode demorar 10-20 min"
sudo lb build

# 7. Mover ISO final
mkdir -p ../iso
mv live-image-amd64.hybrid.iso ../iso/muse-linux-1.0-amd64.iso

echo ""
echo "✅ PRONTO!"
echo "📁 ISO em: iso/muse-linux-1.0-amd64.iso"
echo "💜 Muse Linux 1.0 criado com sucesso!"
ls -lh ../iso/
