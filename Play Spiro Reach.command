#!/bin/zsh
set -e
cd "${0:A:h}/reach"
godot=/Applications/Godot.app/Contents/MacOS/Godot
if [[ ! -x "$godot" ]]; then
  echo 'Install Godot 4.7 in Applications first.'
  exit 1
fi
"$godot" --headless --import
exec "$godot"
