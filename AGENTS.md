# Working on Piccolo

Piccolo is a native Swift/AppKit app built with the macOS Command Line Tools.

- Run `./test.sh` for the regression suite and `./build.sh` to build the app bundle. Build output is ignored by Git.
- Window setup, file-open events, keyboard navigation and slideshow state live in `main.swift`. Folder collection and Image I/O decoding live in `Images.swift`. `PhotoView.swift` draws the fitted image.
- Preserve the single-window workflow. Keep file enumeration and decoding off the main thread, and check the request generation before displaying an asynchronous result.
- Keep the full image visible at every window size. Exercise portrait, landscape and panorama cases when changing rendering.
- The welcome screen and generated app icon share `Artwork/Slide.swift`. Preserve the existing bundle identifier when renaming the app so existing macOS associations can follow it.
