# Ocypus Iota A40 — Linux Dot Matrix Temperature Display

Zero-dependency Linux daemon (`systemd --user` + `udev` + Python 3 stdlib) for driving the USB HID dot-matrix CPU temperature display on the **Ocypus Iota A40** air cooler (`1a2c:434d`).

## Quick Install

```bash
git clone git@github.com:leoallvez/ocypus-iota-a40-linux.git
cd ocypus-iota-a40-linux
./install.sh
```

See [AGENTS.md](./AGENTS.md) for the complete technical guide, USB HID protocol details, manual installation steps, verification checklist, and troubleshooting.
