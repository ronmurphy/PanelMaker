# Panel Maker

[![The clay characters waving under the words "Panel Maker: Make your own comics!" Tap to watch the video.](https://ronmurphy.github.io/PanelMaker/play.jpg)](https://ronmurphy.github.io/PanelMaker/)

Tap the picture to watch the video, or [watch it on YouTube](https://youtu.be/Bkxkb3NlyQg).

A small app for making comic panels and comic pages with little clay-style characters, on an Android phone or tablet, or a PC. Made with [Godot](https://godotengine.org) 4.8.

- Bring in up to six characters, or twelve in a gatefold twice as wide, and give each one a pose, a face and a mood (Joking, Every day, Boss fight).
- Saver Mode for phones, tablets and computers with little memory: it makes the characters lighter, and they look almost the same. With about 4 GB or less it turns itself on at the first start; the switch is on Add, behind the three dots.
- Move and turn them on a small map seen from above. They stop at each other, at objects and at walls.
- Let them leap, or jump back in fright, and lift them up with the slider beside the picture: they can stand on a table, or fly over somebody's head.
- Put objects into the picture: a campfire that glows at night, a chest, a table, a bed, a tent and more, or get others with a tap: a throne to sit on, a cannon, a snowman, a pumpkin lantern. Characters can sit on the chairs and sleep in the beds.
- Pick a place and a light, set the camera, add speech balloons. Seven places are in the app, and eight more can be got with a tap: a forest, a throne room, a ship, a wizard's library, a dragon's gold, a market, a graveyard and a snowy mountain.
- Clone a character, the elves too: new colors, a new name.
- Find what you want with a tap: heroes, monsters and animals, or objects for indoors, outdoors, adventures and parties. Pull the small bar under the picture up to see more at once.
- Bring in your own characters, objects and places: any 3D model saved as a `.glb` file.
- Put saved panels together on a comic page, with many layouts and frame edges. Three of them show a whole gatefold, and "Show all" fits a whole scene into any frame.
- Make a comic from a game night, one page or many: Panel Maker reads a night saved by the Character Companion app, only when you ask, and picks its best moments, or takes all of them. The people stand in the night's own place, built from its map, walls and doors, or in any other place you pick.

## Get it
On an Android phone or tablet, open [the newest version](https://github.com/ronmurphy/PanelMaker/releases/latest) and tap `PanelMaker.apk`. Android asks whether the browser may install apps: that is a setting for a grown-up. After that the app tells you itself when there is a newer version. Google may ask to scan the app before it installs: tap "Scan app".

## The characters
The app has no characters inside it. On the first start it shows who there is: tap a face, and they are downloaded and walk in. They come from [the characters release](https://github.com/ronmurphy/PanelMaker/releases/tag/characters), and can also be unzipped by hand and brought in with **Import a folder**. More places, more objects and two elves wait under **More to get**, on the pages Place and Add ([their release](https://github.com/ronmurphy/PanelMaker/releases/tag/more)). **Remove downloads**, behind the three dots on those pages, takes away what you don't need; you can get it again. For grown-ups: the zombie has a torn shirt with a few ribs showing.

The app sends nothing about you anywhere. It reads three small lists from this page when it opens or when you come back to it, and downloads what you tap.

## Your own models
Tap **Copy for Panel Maker** under the model your AI chat made. In Panel Maker tap **Add**, **Your Models**, then **Paste one**. Or tap **Bring one in** and pick a file: the web page the chat made (it ends in `.html`), a `.glb` file from any 3D program, or a zip with `.glb` files in it. Give it a name and a size, say whether it is a character, an object or a place, and tap **Keep it**. The pencil on its card changes it later. Your models stay on your device; the app sends them nowhere.

**How to make one** saves two files to your Download folder: a text that tells an AI chat how to make a clay model, and a picture of the style. Characters made with that text get fourteen poses and all the faces. A model from another program takes the poses too when it has a skeleton with Mixamo's bones (Meshy's "Animate" makes one) or bones named like those of Blender, Unreal or VRM. Without a skeleton it stands like a statue: that's fine for objects. The same two files are here: [the text](app/how/how-to-make-a-model.txt) and [the picture](app/how/style.jpg). Many AI chats have an age limit, so children need a grown-up for this step.

The copied text is the page's code, and Panel Maker makes the model from it. If it can't be copied, download the page and bring that in. On Android this happens inside the app, with no internet for the page (Android 8 or newer). On a PC the page opens in your browser: press **Save GLB** there, then bring that file in. The app carries [three.js](https://threejs.org) for this, under the [MIT License](app/page/three-license.txt).

## Run it
    godot --path app

## Build it for Android
    mkdir -p build
    godot --headless --path app --export-debug Phones ../build/PanelMaker-phones.apk

"Phones" is for real phones and tablets (arm64). "Android" also works on emulators, and is about twice as big.
