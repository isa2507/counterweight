#!/bin/bash
# Все слои в четыре потока: art/fight/bake.sh [фильтр]
cd "$(dirname "$0")"; mkdir -p ~/.cache/impulse-fight; [ -f ~/.cache/impulse-fight/fig2.png ] || /opt/bl/v/bin/python figure.py ~/.cache/impulse-fight
for i in 0 1 2 3; do /opt/bl/v/bin/python bake.py $i 4 "$1" 2>&1 | grep -E "готово|Error|line" & done; wait
