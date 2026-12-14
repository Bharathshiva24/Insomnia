#!/bin/bash
# Insomnia for macOS: turn off and put normal sleep back.
# Run:  curl -fsSL https://raw.githubusercontent.com/Bharathshiva24/Insomnia/main/scripts/mac-off.sh | bash

DIR="$HOME/.insomnia"
rm -f "$DIR/on"
pkill -f "$DIR/menubar.js" 2>/dev/null || true
echo "  Enter your Mac password to restore normal sleep:"
sudo /usr/bin/pmset -a disablesleep 0 < /dev/tty
echo "  ✓ Insomnia is off. Your Mac sleeps normally again."
