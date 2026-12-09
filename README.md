# Shadows of Middle-earth (Godot 4.7 Edition)

An HD-2D isometric *Lord of the Rings* action roguelike built in **Godot Engine 4.7**, inspired by the original HTML5/JS prototype.

## Quick Commands

```bash
# Open in Godot Editor
godot -e --path .

# Run game directly
godot --path .

# Run headless verification check
godot --headless --path . --quit

# Export single-threaded Web build (Safari / Chrome / Firefox compatible)
mkdir -p builds/web
godot --headless --path . --export-release "Web" builds/web/index.html

# Export macOS build
mkdir -p builds/macos
godot --headless --path . --export-release "macOS" builds/macos/ShadowsOfMiddleEarth.zip
```
