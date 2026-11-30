# Colour Notes

A note taking plugin for [KOReader](https://github.com/koreader/koreader), made for colour e-ink readers such as the Kobo Clara Colour. Typed text, checklists and finger sketches live together on coloured cards.

![The board, a note with a sketch and a checklist](screenshots/overview.png)

## Features

| Feature | Description |
| --- | --- |
| A board of colour cards | Every note is a card in one of eight colours. Cards show the start of the text, a checklist preview with a progress bar, and a small copy of any sketch. |
| Text, checklists and sketches in one note | Type with KOReader's keyboard, tick checklist items with a tap, and add a sketch under the text. |
| Checklists | **Add item** keeps the keyboard open for the next item. **Clear ticked** removes the finished ones. |
| Sketch | Draw with a finger. Choose a pen, a marker or an eraser, three widths and nine colours, with undo and redo. The paper can be plain, dotted, lined or squared. |
| Find notes | Filter by colour, search the text, and pin notes to the top. Sort by last edited, created, title or colour. |
| Notes for the book you are reading | Opened from inside a book, a new note is linked to that book and a **This book** filter shows only its notes. |
| Quick actions | Long press a card to change its colour, pin it or delete it. |
| Night mode | In KOReader's night mode the cards keep their colours. |

| | |
| --- | --- |
| ![Typed note](screenshots/note-text.png) | ![Sketch](screenshots/canvas.png) |
| ![Notes for one book](screenshots/book-board.png) | ![Night mode](screenshots/board-night.png) |

## Install

1. Download this repository as a zip file and unpack it.

2. Connect the reader to a computer over USB.

3. Copy the `colournotes.koplugin` folder into KOReader's `plugins` folder. On a Kobo this is `.adds/koreader/plugins/`.

4. Eject the reader, then restart KOReader.

## Use

Open the **Tools** menu (the wrench icon) and tap **Colour Notes**. This works from the file browser and from inside a book. To open it with a gesture, add it in **Gesture manager**.

Tap **+** to start a **Text note**, a **Checklist** or a **Sketch**. Swipe down to go back.

The menu on the board changes the notes folder and the order.

## Note files

Notes are saved in a `Notes` folder at the top of the reader's storage, so they can be copied to a computer and read there.

| File | Holds |
| --- | --- |
| `<name>.md` | The note as Markdown. Title, colour, dates, pin and book link are at the top. Checklist items are written as `- [ ] milk` and `- [x] eggs` |
| `<name>.strokes.json` | The sketch, stroke by stroke, so it stays editable |
| `<name>.png` | A picture of the sketch, for use outside the reader |

Settings are kept in KOReader's own folder (`.adds/koreader` on a Kobo), in `settings/colournotes.lua`.

## Known limits

- A long note is cut off on the note screen with a **More below. Tap to see all.** line. Tapping opens the full text in the editor.
- Sketching uses a fast screen refresh. How smooth it feels varies between readers.

## Status

Version 0.1. Tested on a Kobo Clara Colour with KOReader v2026.07.1.

## Licence

[CC0 1.0](LICENSE). The plugin is dedicated to the public domain. The UI kit in `colournotes.koplugin/cnkit` is part of the same work and carries the same licence.
