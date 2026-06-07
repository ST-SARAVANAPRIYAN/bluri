#!/usr/bin/env bash
# niri-blur-ctrl: Universal Installer

PROJECT_DIR=$(pwd)
BIN_DIR="$HOME/.local/bin"
SYSTEMD_DIR="$HOME/.config/systemd/user"

echo "Installing niri-blur-ctrl..."

# 1. Symlink binary
ln -sf "$PROJECT_DIR/niri-blur-ctrl.sh" "$BIN_DIR/niri-blur-ctrl"
ln -sf "$PROJECT_DIR/niri-blur-ctrl.sh" "$BIN_DIR/blur"

# 2. Install Systemd Services
mkdir -p "$SYSTEMD_DIR"
cp "$PROJECT_DIR/assets/niri-blur-sync.service" "$SYSTEMD_DIR/"
cp "$PROJECT_DIR/assets/niri-blur-sync.timer" "$SYSTEMD_DIR/"

systemctl --user daemon-reload
systemctl --user enable --now niri-blur-sync.timer

echo "Done! Command 'blur' is now available."
echo "Note: To enable instant power-sync, run: sudo cp assets/98-niri-blur.rules /etc/udev/rules.d/ && sudo udevadm control --reload"
