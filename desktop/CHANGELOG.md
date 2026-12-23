# Marquee for Windows changelog

Early previews of the Windows app. The Release Windows workflow copies a version's section into its pre-release notes.

## 0.5.1

- **Fits a narrow window.** When the Marquee window is narrow, page buttons (Clipboard's **Pause history** and **Clear history**, Colors' **Pick a color**) move under the title instead of running off the edge or breaking over lines, and Home's All-in-One card puts **Start All-in-One** under its description instead of squeezing it. Button labels never wrap, and color values stay on one line.

## 0.5.0

- **Screen recording.** **Record Screen** records the display under the pointer; **Record Area** lets you drag an area or click a window, then records it. Both are on Home and in the tray menu, and you can give them shortcuts in Settings → Shortcuts.
  - A 3-second countdown comes first (Settings → Recording can change it or turn it off).
  - A small toolbar shows the time, with **Pause**, **Discard** (click twice) and **Stop**. Pressing the record shortcut again or choosing **Stop Recording** in the tray menu also stops. The toolbar and the frame around an area are never in the video.
  - Records the sound playing on your PC, and the microphone if you turn it on, in one MP4 (H.264 video, AAC audio) at 30 or 60 frames per second.
  - The recording goes into the Library and shows in Quick Access like a screenshot: **Copy** puts the video file on the clipboard to paste into a chat or folder, **Save** puts it in your save folder.
  - The holiday sound pauses while you record.

## 0.4.8

- **Holiday sound.** Turn on a quiet music-box "Silent Night" that loops in the background while you work, or play your own audio file or a link to an audio file or internet radio stream. It's off unless you turn it on, and has its own volume. Turn it on in Settings → Holiday sound, or with **Holiday sound** in the tray menu. YouTube and music-service links can't be played; use a direct audio link instead.
- **A Christmas icon for the holidays.** The app, tray and installer icon is dressed for the season: candy-cane corners and a present on a snowy green background. The usual icon comes back in January.

## 0.4.7

- **Copy Text.** Drag over any text on screen and Marquee copies it, using Windows' own text recognition (the same as the Snipping Tool's). It reads **QR codes** too: their contents are copied along with any text around them. Start it with a shortcut you set in Settings → Shortcuts, from the tray menu or Home, or press **T** in All-in-One. Space switches to picking a window.
- **Open links you copy.** When the text or a QR code holds a web address or an email address, a small prompt appears near the bottom of the screen: **Open Link** (Enter) opens it in your browser, or **New Email** for an address; several links get a list. **Close** or Esc dismisses it, and it also closes when you click elsewhere or after 15 seconds.
- The All-in-One toolbar shows its other buttons as icons on narrow or highly scaled screens, so it always fits, and Color has an eyedropper icon.

## 0.4.6

- **Color picker.** Pick any color on screen: a magnifier follows the pointer and shows the exact pixel and its value. Click (or press Enter) to copy it; the arrow keys move one pixel at a time (Shift for 10) and Esc cancels. Start it with a shortcut you set in Settings → Shortcuts, from the tray menu or Home, or press **C** (Color) in All-in-One.
- **Colors page.** Your last 48 colors, newest first, with their HEX, RGB and HSL values. Choose whether colors are copied as HEX (`#FFCF1A`), RGB (`rgb(255, 207, 26)`) or HSL (`hsl(47, 100%, 55%)`); click a color to copy it again, or remove it.

## 0.4.5

- **Measure.** A screen ruler for checking sizes and spacing. Set a shortcut for it in Settings → Shortcuts, or start it from the tray menu or Home. The screen freezes and:
  - **Move the pointer** to see the width and height of the area under it, edge to edge.
  - **Drag around an element** and the box shrinks to the element's exact size.
  - **H** and **V** add a horizontal or vertical guide at the pointer that settles on a nearby edge. Drag guides to move them; the arrow keys nudge the selected one (Shift for 10), Tab selects the next, Delete removes it. The space between neighbouring guides is shown as you move.
  - **Space** keeps a measurement on screen, **Ctrl+C** copies the last one (like `200 × 48`), **Ctrl+S** captures the screen with the measurements drawn on it, and **Esc** leaves.
  - Sizes are in the same units as your display scaling (so 100 at 150% scaling is 150 real pixels); hold **Shift** to see real pixels.

## 0.4.4

- **Annotate.** Mark up any screenshot with arrows, rectangles, ellipses, the pen, highlights, text, numbered steps and redaction (pixelate, blur, or a solid block that hides it for good). Pick a color and a thickness; hold Shift for straight 45° arrows, squares and circles. Use Select (V) to move a mark, drag its handles to resize it, double-click text to edit it, and press Delete to remove it. Ctrl+Z and Ctrl+Y undo and redo. When you're done, **Copy** (Ctrl+C), **Save** (Ctrl+S, to your folder and the Library) or **Pin** (Ctrl+P). Every tool has a key: V, A, R, E, P, H, T, N, X.
- **Pin to screen.** Keep a screenshot floating above every window. Drag it anywhere, scroll to make it see-through, Ctrl+scroll to zoom, and double-click or press Esc to close it. Right-click for Copy, Save, Annotate, opacity and zoom.
- Open them from **All-in-One** (Annotate, A; Pin, P), from the buttons on a **Quick Access** thumbnail, or from any screenshot in the **Library**.
- The All-in-One toolbar hides its key hints when the screen is narrow, so it always fits.

## 0.4.3

- **Updates.** With Settings → General → Check for updates automatically on, Marquee looks for a new Windows preview shortly after it starts and then every hour. When there is one you get a notification, an "Update to …" item at the top of the tray menu and a badge in the window's sidebar. The update page shows what's new; **Install update** downloads it, checks it against the release's checksum, then closes Marquee, installs the update and opens it again. Settings also has **Check now**. If you installed Marquee from the .msi, it opens the release page instead.

## 0.4.2

- **Capture opens right away.** Area, Window and All-in-One used to take a couple of seconds to show the selection. Marquee now prepares the capture screen, Quick Access and the clipboard panel when it starts, so they appear as soon as you press the shortcut or click.
- **Settings has a gear icon** in the sidebar and the All-in-One toolbar.
- **A cleaner Home.** The tools that work today are larger cards with their shortcuts, and features still on their way to Windows are listed together under "Coming to Windows". The unfinished Colors page is gone until the color picker arrives.
- **Categories for clipboard items.** Right-click any item in the clipboard panel or on the Clipboard page to put it in a category, or type a name to make a new one. Categories appear as filters next to Pinned, and items in one are never removed when history fills up. Rename, recolor or delete them in Settings → Clipboard.
- **Link previews.** Copied links show the page's title and picture, with Settings → Clipboard → Show previews for copied links on. Marquee only asks public websites, never addresses on your own computer or network.
- **Picture previews for copied image files**, and a color swatch for copied colors like `#FFCF1A` or `rgb(0 120 255)`.
- **Ignore an app from its item.** Right-click an item and choose Ignore to stop recording that app and delete everything copied from it.
- The capture hint at the top of the screen disappears once you start selecting, and an empty Library has a button to take your first screenshot.

## 0.4.1

- **Quiet start at sign-in.** With Settings → Launch at login on, Marquee now starts in the tray when you sign in to Windows, instead of opening its window every time. Opening Marquee yourself still shows the window.

## 0.4.0

- **All-in-One** (Ctrl+Alt+Shift+A): the toolbar appears right away, and its actions use the full screen until you select an area. Drag to select, drag inside the selection to move it, drag a handle to resize it, use the arrow keys to nudge it (Shift for 10 pixels) and Delete to go back to the full screen. Then **Screenshot** (Enter), **Copy** (Ctrl+C, straight to the clipboard), **Window** (W, then click one) or **Full Screen** (F). The gear opens Settings and Esc cancels. Recording, Copy Text, Pin and the color picker join the toolbar as they arrive on Windows.
- **Clipboard history.** Marquee remembers the text, links, images and files you copy, with the app each came from. Copying the same thing again moves it to the top instead of adding a duplicate. It keeps up to the number set in Settings → Clipboard; pinned items are always kept.
- **Clipboard History panel** (Ctrl+Alt+Shift+V): opens along the bottom of the screen. Type to search, filter by kind, use the arrow keys to choose, and press Enter (or double-click) to paste into the app you were using. Ctrl+1 to Ctrl+9 paste one of the first nine, Ctrl+P pins, Delete removes, Esc closes. With "Paste into the app you were using" off, the item is copied and you press Ctrl+V yourself.
- **Clipboard page** in the Marquee window: the same history as a grid, with search, filters, Copy, Pin and Delete, plus Pause history and Clear history (pinned items stay).
- **Private copies stay private.** Copies that password managers mark as private (the way Windows' own clipboard history is told to skip them) are never recorded, nor is anything from the apps in Settings → Clipboard → Ignored apps, or anything copied while history is paused.

## 0.3.0

- **Quick Access.** After every screenshot, a thumbnail appears in the bottom-left corner of the screen. Hover it to **Copy** or **Save**, or use the small buttons to open it, show it in its folder or close it. Up to four stack up, newest on top. Each one hides after the time set in Settings (it waits while you hover), and the arrow tucks them against the screen's edge until you want them back.
- **Library.** The Library page keeps your last 300 screenshots, newest first. Copy, save, open, show in folder or delete any of them, or clear the whole library.
- **Settings → After capture** now does what it says: with Quick Access off, you get a notification instead, as before.

## 0.2.2

- **Simpler Capture Area.** Area capture now shows only the dimmed screen and your selection with its size. The crosshair lines and the magnifier are gone; together they looked as if Measure and the color picker had started too.
- **Self-timer countdown.** Capture Full Screen in 5 Seconds now shows a 5, 4, 3, 2, 1 countdown in the middle of the screen. It leaves before the screenshot, so it's never in it, and it doesn't take the keyboard away from the app you're capturing.

## 0.2.1

- **Capture Area.** Drag over any part of the screen. The display freezes first, so you capture exactly what you saw. A size label, crosshair and magnifier help you hit the edges; Esc or a right-click cancels.
- **Pick a window.** Capture Window now lets you click the window you want; windows light up as you hover. In either capture, press Space to switch between dragging an area and picking a window.

## 0.2.0

- **Screenshots.** Capture the full screen (the display under the pointer), the window in front, or the full screen after 5 seconds, from the tray, a shortcut or Home. The window capture skips Marquee itself, the taskbar and minimized windows.
- **After capture**, as set in Settings: copy to the clipboard, save as a PNG named like `Marquee 2026-10-30 at 14.03.22.png`, and play a shutter sound. A notification says what happened. If both copy and save are off, the screenshot is copied so it isn't lost.
- **Save folder**: `Pictures\Marquee` unless you choose another one in Settings → General.
- **Fixed**: an empty "is on its way to Windows" message no longer shows every time the window opens.

## 0.1.1

- **Faster, no more double cursor.** The Marquee window no longer makes the whole system sluggish or leaves a second cursor on screen. Its see-through background and blur were too heavy for some PCs, so the window now uses solid Windows colors.

## 0.1.0

First preview: the groundwork. Captures, recording and clipboard history come in the next previews.

- **Tray icon** with the same menu as the Mac app's menu bar: All-in-One, Capture, Record, Measure, Pick Color, Clipboard History.
- **Global shortcuts**: All-in-One is Ctrl+Alt+Shift+A and Clipboard History is Ctrl+Alt+Shift+V. Set your own for any action in Settings → Shortcuts.
- **The Marquee window** with Mica, Home and Settings: after-capture options, sounds, launch at login, clipboard history size and ignored apps (password managers are ignored from the start).
- Closing the window keeps Marquee in the tray. Opening it again shows the running copy.
