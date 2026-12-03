# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Label Maker is a small SwiftUI macOS app (macOS 13+, SwiftPM, no Xcode project, no dependencies). It takes one label image (PNG/JPG) and tiles it into every label slot of an OnlineLabels sheet template PDF, producing a print-ready PDF. Built-in templates: OL5030 (8 rounded rectangles) and OL5375 (20 circles).

## Commands

```sh
swift build                 # debug build
swift run                   # run the app from source (no install)
./build-app.sh              # release build -> LabelMaker.app, then QUITS any running copy and installs to /Applications
```

There are no tests and no linter. Verify changes through the headless CLI mode of the same binary, then render the PDF to look at it:

```sh
swift run LabelMaker --cli IMAGE --template OL5375 -o /tmp/out.pdf   # prints label count, size, corner radius
sips -s format png /tmp/out.pdf --out /tmp/out.png                    # inspect the result visually
```

Use a fully opaque test image when checking clipping: images with transparent corners hide whether the round/rounded clip works.

Launching the GUI with `LabelMaker IMAGE --template NAME` opens the window preloaded, which is how the README screenshots in `docs/` are made (window capture with `screencapture -l <windowID>`).

## Architecture

- **One binary, two modes** (`LabelMakerApp.swift`): `Main.main()` runs `runCLI` when the first argument is `--cli`; otherwise it starts the SwiftUI app.
- **`LabelTemplate`** finds label slots by scanning the template's first page content stream with `CGPDFScanner` (`PathCollector`), tracking the CTM and recording the bounding box of each painted path. It drops shapes larger than half the page or under 0.5 in, then keeps the most common size (±1 pt) as the labels. The corner radius comes from the first curve segment of a slot's outline, so circles come out as `radius == width / 2` (`isRound`). Coordinates are PDF points, origin bottom-left; `labels` are sorted top-to-bottom, then left-to-right.
- **`LabelRenderer`** draws the image into each slot on a blank page of the template's size, clipped to `CGPath(roundedRect:)`. The template's outlines are never drawn. `FitMode.stretch` (default) resizes to the slot's exact shape; `.contain` keeps the aspect ratio and leaves white margins.
- **`AppModel`** (`@MainActor`, `AppModel.shared`) holds the image, template, fit mode and the generated PDF data. Every input change calls `regenerate()`. Printing uses `pageScaleNone` with zero margins so labels line up; the paper size is taken from the template.
- **Opening files**: `main()` sets `NSTreatUnknownArgumentsAsOpen = false` before starting the app, because otherwise AppKit turns argv paths into open-file events and SwiftUI then skips creating the window. The app delegate parses argv itself (`applyLaunchArguments`). Dock drops and "Open With" arrive through `.onOpenURL` on the `WindowGroup` (with `handlesExternalEvents(matching: ["*"])`), not through `application(_:open:)`. That is why the model is a shared singleton.

## Templates and bundle resources

A template's name is its PDF filename without extension. Built-in templates are loaded through `Bundle.main` (the `.app`, where `build-app.sh` copies `Resources/*.pdf`) with a fallback to `Bundle.module` (for `swift run`). To add one:

1. Put `OLxxxx.pdf` in `Sources/LabelMaker/Resources/`.
2. Add it to `resources` in `Package.swift`.
3. Add the name to `LabelTemplate.bundledNames`. The first name is the default; the UI picker, CLI `--template` and launch arguments all resolve names through `LabelTemplate.resolve`.

`Info.plist`, including the image `CFBundleDocumentTypes` needed for Dock/Open With, is written inline by `build-app.sh`. There is no plist file in the repo. The app icon is drawn by `Icon/make-icon.swift`, which only runs if `Icon/icon-1024.png` is missing.

## Public repo

This repo is meant to be public. Keep the user's own label artwork, business or brand names, and personal details out of committed files, including screenshots and sample images. Use generic sample labels instead. The README's disclaimer says the project is not affiliated with OnlineLabels; keep that wording when editing.
