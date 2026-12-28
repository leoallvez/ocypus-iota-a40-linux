#!/usr/bin/env bash
set -euo pipefail

echo "[1/3] Stopping and disabling systemd user service..."
systemctl --user disable --now ocypus-display.service 2>/dev/null || true
rm -f "$HOME/.config/systemd/user/ocypus-display.service"
systemctl --user daemon-reload

echo "[2/3] Removing driver from ~/.local/bin/ocypus-display..."
rm -f "$HOME/.local/bin/ocypus-display"

echo "[3/3] Removing udev rule from /etc/udev/rules.d/99-ocypus.rules (requires sudo)..."
if [ -f /etc/udev/rules.d/99-ocypus.rules ]; then
    sudo rm -f /etc/udev/rules.d/99-ocypus.rules
    sudo udevadm control --reload-rules
    sudo udevadm trigger --subsystem-match=hidraw
fi

echo "Uninstall complete."
