# Panel Maker

A small app for making comic panels and comic pages with little clay-style characters, on an Android phone or tablet, or a PC. Made with [Godot](https://godotengine.org) 4.8.

- Bring in up to six characters, and give each one a pose, a face and a mood (Joking, Every day, Boss fight).
- Move and turn them on a small map seen from above.
- Pick a place and a light, set the camera, add speech balloons.
- Clone a character: new colors, a new name.
- Put saved panels together on a comic page, with many layouts and frame edges.

## The characters
The app has no characters inside it. They are separate `.glb` files made for Panel Maker: get them from [the characters release](https://github.com/ronmurphy/PanelMaker/releases/tag/characters), unzip them into a folder, and use **Import a folder** in the app to bring them in.

## Run it
    godot --path app

## Build it for Android
    mkdir -p build
    godot --headless --path app --export-debug Phones ../build/PanelMaker-phones.apk

"Phones" is for real phones and tablets (arm64). "Android" also works on emulators, and is about twice as big.
