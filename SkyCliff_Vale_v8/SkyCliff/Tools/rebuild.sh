#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
godot --headless --import
godot --headless --script res://Tools/export.gd
cd Tools
g++ -std=c++17 -O3 fuse.cpp -o fuse
./fuse <limbs.tmp >surface.tmp
python3 split.py
python3 caves.py
g++ -std=c++17 -O3 cavern.cpp -o cavern
./cavern <cave0.tmp >cave0.bin
./cavern <cave1.tmp >cave1.bin
cd ..
godot --headless --script res://Tools/mesh.gd
godot --headless --script res://Tools/carve.gd
