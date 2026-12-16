# Piccolo

<img src="Artwork/piccolo.png" width="220" alt="An illustrated blackwood piccolo with silver keys">

*Piccolo* means “small” or “little” in Italian. I wanted a tiny Mac app that did one job well: open a photo and show me the whole thing.

I built it after Preview froze my old MacBook Pro so badly I had to restart it. The same photo opened fine in Chrome. I figured if my browser could open it, a little photo viewer ought to manage it too.

Drop a folder into Piccolo, use the arrow keys to flip through the photos, or hit Space for a slideshow.

<img src="Artwork/screenshot.png" width="600" alt="Piccolo's empty window, inviting you to drop photos or a folder">

## Download

[Download Piccolo.zip](https://github.com/jee1mr/Piccolo/releases/latest/download/Piccolo.zip) for Intel and Apple silicon Macs running macOS 13 or later. Unzip it and drag Piccolo into Applications. The release build is ad-hoc signed. macOS may ask you to approve it on first launch.

Each push to `main` that passes the tests and packaging checks gets its own [GitHub release](https://github.com/jee1mr/Piccolo/releases).

## Build and run

On macOS with the Xcode Command Line Tools installed, run these commands from the project directory. The app has been tested on macOS Ventura 13.7.8.

```sh
./build.sh
open Piccolo.app
```

The build produces a locally signed app for your Mac. It uses Swift, AppKit and Image I/O, with no third-party packages.

To add Piccolo to Launchpad, copy the built `Piccolo.app` into **Applications** in Finder and open that copy.

## Browse photos

- Press **⌘O** or drop files and folders into the window. Opening another selection adds it to the current list.
- Press **←** or **→** to browse. Press **Space** to play or pause the three-second slideshow. Exiting full screen pauses on the current photo. Press **Space** to continue.
- Resize the window or enter full screen to fit the entire photo. Piccolo respects image orientation and caps previews at 3,072 pixels on the longest edge.
- Press **⌘W** to close the window, **⌘M** to minimize, **⌘H** to hide Piccolo, or **⌃⌘F** to toggle full screen.
- Choose **File → Clear Photos** to empty the list.

Piccolo opens common formats including JPEG, PNG, HEIC, TIFF and WebP. Additional format support depends on the Image I/O decoders installed with macOS. A folder contributes images from its immediate contents, in natural filename order.

To make Piccolo the default viewer for supported image types, keep the built app beside **set-default-image-viewer.command** and double-click the command in Finder. It prints the associations macOS confirms.

## Investigating a freeze

Choose **Help → Show Diagnostic Logs**. Piccolo writes timestamped events to `~/Library/Logs/Piccolo/Piccolo.log` and keeps one previous log. Each file is limited to 512 KiB. The logs stay on your Mac and use photo numbers instead of names or paths.

If browsing or fullscreen stalls, note the time and whether you were pressing an arrow key, playing a slideshow, or resizing. After recovery or relaunch, share the lines around that time from either log. Each preview request has an ID connecting its source dimensions and compressed size to decode time, resident process memory, and the wait before display. Fullscreen transitions, slow draws and delayed main-thread responses are also recorded.

If the app stays frozen and the rest of the Mac responds, select Piccolo in Activity Monitor, choose **Sample Process** from its actions menu, and save the sample before quitting Piccolo. A sample can show where the main thread was blocked.

## Tests

Run `./test.sh` on macOS. The tests generate temporary fixtures and exercise folder collection, preview decoding and fit-to-window rendering.
