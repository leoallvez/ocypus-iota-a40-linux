#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "[1/4] Installing driver to ~/.local/bin/ocypus-display..."
mkdir -p "$HOME/.local/bin"
install -m 0755 "$SCRIPT_DIR/scripts/ocypus-display" "$HOME/.local/bin/ocypus-display"

echo "[2/4] Installing systemd user service..."
mkdir -p "$HOME/.config/systemd/user"
install -m 0644 "$SCRIPT_DIR/systemd/ocypus-display.service" "$HOME/.config/systemd/user/ocypus-display.service"
systemctl --user daemon-reload
systemctl --user enable ocypus-display.service

echo "[3/4] Installing udev rule to /etc/udev/rules.d/99-ocypus.rules (requires sudo)..."
sudo install -m 0644 "$SCRIPT_DIR/udev/99-ocypus.rules" /etc/udev/rules.d/99-ocypus.rules
sudo udevadm control --reload-rules
sudo udevadm trigger --subsystem-match=hidraw

echo "[4/4] Starting ocypus-display.service..."
systemctl --user restart ocypus-display.service

echo ""
echo "Installation complete! Verifying status:"
"$HOME/.local/bin/ocypus-display" status
systemctl --user status ocypus-display.service --no-pager -l
