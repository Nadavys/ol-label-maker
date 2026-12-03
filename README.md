# Label Maker

**The easy way to print your own designs on OnlineLabels sticker sheets.** A simple macOS desktop app.

Design one label wherever you like (an AI image generator, Canva, Figma, Photoshop), export it as a PNG or JPG, and drop it into Label Maker. It places your image into every label on the sheet, clipped to each label's exact shape, and gives you a print-ready PDF. No lining things up by hand in the template.

![Label Maker filling an OL5375 sheet of 20 round labels](docs/screenshot-ol5375.png)

## Supported sheets

| Template | Labels per sheet | Label size | Image shape to export |
|---|---|---|---|
| **OL5030** | 8 rectangles | 3.375 × 2.3125 in | 3:2 (e.g. 1020 × 680 px) |
| **OL5375** | 20 circles | 2 in round | 1:1 square (e.g. 800 × 800 px) |

You can also try **Choose PDF…** with another template PDF. The app looks for the most common shape on the page and uses it as the label. This works for sheets with many identical rectangles, rounded rectangles or circles, but it has only been tested with the two sheets above.

![Label Maker filling an OL5030 sheet of 8 rectangular labels](docs/screenshot-ol5030.png)

## How to use it

1. **Design your label** in any tool and export it as PNG or JPG, ideally in the shape from the table above. Around 300 dpi at label size prints sharply (about 1000 px wide for OL5030, 600 px or more for OL5375).
2. **Load it**: paste (⌘V), drag it onto the window, use **Open…**, or drop it on the app's Dock icon.
3. **Pick the sheet**: OL5030 or OL5375.
4. **Print…**, or **Save PDF…** to print later.

If the image is a different shape from the label, the app still resizes it to fit:

- **Stretch to fill** (default) resizes the image to the label's exact shape. A wrong shape will look stretched, and the app warns you.
- **Keep proportions** fits the whole image inside the label with white margins instead.

### Printing tips

- Print at **Actual size / 100%**, never "Fit to page", or the images will drift off the labels.
- Do a test print on plain paper first and hold it against a label sheet in front of a window to check the alignment.
- Only your images are printed. The template's outlines are not.

## Install

Requires macOS 13 or later and the Swift toolchain (Xcode or the Command Line Tools: `xcode-select --install`).

```sh
./build-app.sh
```

This builds `LabelMaker.app` in the project folder and installs it as **Label Maker** in `/Applications`. The app is ad-hoc signed for your own Mac, so it is not notarized for distribution.

To run it from source without installing:

```sh
swift run
```

## Command line

The same binary can make the PDF without opening a window:

```sh
swift run LabelMaker --cli my-label.png --template OL5375 -o sheet.pdf
# or, once installed:
"/Applications/Label Maker.app/Contents/MacOS/LabelMaker" --cli my-label.png --template OL5375
```

| Option | Meaning |
|---|---|
| `--template NAME\|PATH` | `OL5030` (default), `OL5375`, or a path to a template PDF |
| `-o OUT.pdf` | Output file (default: `<template>-<image>.pdf`) |
| `--contain` | Keep proportions instead of stretching |

Launching the app with an image path (and optionally `--template`) opens the window with them already loaded.

## Adding another built-in template

1. Put the template PDF in `Sources/LabelMaker/Resources/`, e.g. `OL1234.pdf`.
2. Add it to `resources` in `Package.swift`.
3. Add `"OL1234"` to `LabelTemplate.bundledNames` in `Sources/LabelMaker/LabelTemplate.swift`.
4. Run `./build-app.sh`.

## How it works

`LabelTemplate` scans the first page of the template PDF for painted vector shapes, ignores the page border and small marks, and keeps the most common shape size: those are the label slots. Their corner radius comes from the first curve of the outline, so circles and rounded rectangles are clipped correctly. `LabelRenderer` then draws your image into each slot on a blank page the same size as the template.

## Disclaimer

This is an independent project. It is not affiliated with or endorsed by OnlineLabels. "OnlineLabels" and the OL template names belong to their owner and are used here only to say which label sheets the app supports. The template PDFs included in this repo are OnlineLabels' own blank templates, used to find where the labels are on the sheet.
