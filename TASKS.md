# Tasks

Status as of v0.5.26 (2026-12-23). Project context and conventions are in [CLAUDE.md](CLAUDE.md); release history is in [CHANGELOG.md](CHANGELOG.md).

## Done

**Capture**
- [x] Area, window, full screen, timed (5 s) and OCR capture through `/usr/sbin/screencapture`; Copy Text also reads QR codes and barcodes; links and email addresses get an Open Link prompt
- [x] Scrolling capture (macOS 14+): select, scroll or Auto-scroll, stitched by row fingerprints; fixed headers/footers once
- [x] Quick Access overlay: thumbnail sized to the capture; hover shows close/pin/save/annotate (GIF/edit for recordings) in the corners and Copy in the middle; drag out
- [x] Annotation editor: arrows, shapes, pen, highlight, text (plain or on a box), numbered steps, pixelate, crop, spotlight, magnifier; backgrounds (gradients, colors, wallpaper; padding, corners, shadow, shape); also for image files (Open With, Annotate with Marquee service, Dock drop, Annotate Image… ⇧⌘O), saving an edited copy
- [x] Pin screenshots above all windows
- [x] All-in-One (⌥⇧⌘A): toolbar first; editable selection (redraw, move, resize, nudge, ⌫ for whole screen); Screenshot and Record repeat the last target, with an inline Area / Full Screen / Window / Scrolling picker; Copy (⌘C/⌃C), Copy Text, Pin, Color, Settings; keys ↩ F W S R ⇧F ⇧W T P C ,
- [x] WindowPicker: hover-highlight a window and click to record it
- [x] Capture library (last 300 captures) in the Marquee window, searchable by the text and QR codes in screenshots (Vision, read in the background)

**Record**
- [x] Area / full screen / window to MP4 (H.264, 30/60 fps), optional cursor
- [x] Microphone (any input, live level meter) and desktop audio, mixed into one track; optional separate voice .m4a
- [x] Camera bubble: any connected camera (built-in, USB, capture card, virtual, iPhone, Desk View); shape, size, corner, border with glows, mirror; draggable; follows plug/unplug
- [x] Video editor: trim (AVPlayerView trim bar), mute, copy, export MP4 original/1080p/720p or GIF; recording resolution Original/1080p/720p
- [x] Recording toolbar; instant start or 3/5/10 s countdown; blinking menu-bar timer; GIF export

**Tools**
- [x] Measure (macOS 14+): distances, snap to element, keep, copy, capture; points/pixels; guides (H/V, snap, drag, arrow-key nudging, gaps); every display at once
- [x] Color picker: HEX / RGB / HSL / SwiftUI, 48-color history; activates Marquee first so clicks and Esc work

**Clipboard**
- [x] History of text, links, images, files with source app; search, filters, pins, direct paste; pause
- [x] Privacy: skips concealed/transient items; ignores password managers and Keychain by default; user ignore list
- [x] Categories with colors; link previews (Open Graph, never local addresses); image/video previews for copied files; color swatches; cards tinted by source app
- [x] ⇧⌘V panel attached to the bottom edge (click to paste, closes on Esc/paste/outside click, catches all scrolls) and a full Clipboard page

**App**
- [x] Marquee window: Home, Library, Clipboard, Colors, Permissions, Settings, QuitX (More apps); shows in the Dock while open
- [x] Liquid Glass on the functional layer only (page header controls, toolbars, HUDs, panels, toasts); content cards, tiles and clipboard cards use `contentSurface` (`UI/Glass.swift`), per Apple's HIG (reviewed with the apple-design skill's references in 0.5.21)
- [x] Onboarding (welcome, permissions, record shortcuts, launch at login)
- [x] Menu-bar menu with a choice of 24 icons or your own image; standard main menu (Edit commands work in text fields)
- [x] Shortcuts grouped by category; only All-in-One and Clipboard History have defaults
- [x] Copy and paste sounds (any app, choice of macOS sounds); light and dark Icon Composer app icon
- [x] In-app updates from GitHub Releases: verified signature; installs into Applications when the running copy can't be replaced (admin prompt if needed); closes other running copies
- [x] Stable self-signed release signing (from 0.5.5) so permissions survive updates; Permissions page with Fix Permissions (tccutil reset) and Restart Marquee
- [x] Release workflow, universal DMG + zip, CI with tests

**Project**
- [x] Issue updates bot: progress, fixed and released comments plus labels, driven by commit messages and the Release workflow

**Site and docs**
- [x] Landing page (ruler-yellow design) with the 28-second demo pinned in the hero (re-rendered for the 0.5.14 UI: target picker, scrolling capture, camera bubble, guides, clipboard panel)
- [x] README (What's new per release), CHANGELOG, HOW-IT-WORKS, SIGNING docs

## Releases

Each release adds a "What's new" entry to README.md, a dated CHANGELOG section, and a line here.

- **0.5.26:** fix: page headers move their controls under the title in a narrow window; Settings tab titles don't wrap (icons only when they don't fit); Home All-in-One row, glass button labels, permission badges and Library dates keep to one line
- **0.5.25:** holiday sound (built-in music box, file or link; pauses while recording); Christmas icon via scripts/icon-edition; coral/gold accents; update window shows formatted notes before installing
- **0.5.24:** fix: the recording time cleared from the menu bar when a recording stops
- **0.5.23:** screenshot backgrounds; crop, spotlight, magnifier, boxed text; Library search by text
- **0.5.22:** annotate image files from Finder, the Dock and the menus
- **0.5.21:** Copy Text reads QR codes and barcodes; HIG design pass (glass only on floating controls, content surfaces, color budget, 20 pt targets, Reduce Motion, Increase Contrast, VoiceOver labels)
- **0.5.20:** Copy Text offers to open links and email addresses it finds (glass prompt: Return opens, Esc closes)
- **0.5.19:** Marquee for Windows preview: Home card and one-time notification; website Windows links (Windows previews ship as `windows-vX.Y.Z` pre-releases from the `windows-port` branch)
- **0.5.18:** fixes #10 (washed-out recordings: sRGB + Rec. 709 tags); Annotate min width; Quick Access 20 s auto-hide and tuck to side; clipboard paste moves to top; copy/paste sounds for other apps, single sound, choosable; glass cards and Settings tab bar; QuitX promo card and sidebar page
- **0.5.17:** video editor text drag-anywhere overlays; layers panel (show/hide, reorder, delete) and timeline lanes
- **0.5.16:** video cut sections and text overlays; mute mic / hide camera mid-recording; voice folder; redact styles and Select tool; hourly update checks with red dot and notification; centered windows; icon Stop; fixes #7 (camera bubble) and #8 (copy/paste sound)
- **0.5.15:** video editor (trim, mute, export MP4/GIF); recording resolution; Quick Access hover corners; annotate redesign; About info and Buy Me a Coffee
- **0.5.14:** ignore password managers, Keychain and chosen apps in clipboard history
- **0.5.13:** Liquid Glass design across the whole app
- **0.5.12:** updater installs into Applications from a disk image or protected copy; closes other running copies
- **0.5.11:** All-in-One remembers targets; scrolling capture; camera bubble; separate voice file
- **0.5.10:** clipboard categories, link previews, bottom-edge panel with click-to-paste and scroll fix; 14 more menu-bar icons
- **0.5.9:** Measure guides; measuring on every display
- **0.5.8:** image and video previews for copied files
- **0.5.7:** new Home; menu-bar icon choice; copy/paste sounds; clipboard color swatches and app-tinted cards; color-picker freeze and Restart Marquee fixed (#6)
- **0.5.6:** All-in-One full screen and window targets, ⌘C copy, window recording
- **0.5.5:** stable release signing so permissions survive updates

## Needs checking on a real Mac

Built and passing CI, but not yet tried by hand:

- Narrow Marquee window: Library, Colors and Clipboard headers put their controls on a second row; Settings tabs switch to icons without wrapping; Permissions/QuitX subtitles wrap under the title; Home's All-in-One card at the minimum window width (0.5.26).

- [ ] Holiday sound: built-in loop plays and loops cleanly, volume slider, own file, a radio stream link, YouTube link refused, pauses during a recording and resumes, menu bar toggle in sync with Settings
- [ ] Christmas icon in the Dock, Finder and Launchpad on macOS 26 and on 13–15
- [ ] Update window: formatted notes before install, during download and before restart; notification names the first change
- [ ] Backgrounds: every fill (wallpaper too), sliders, shapes, export size, light and dark mode; crop then background; Spotlight, Magnifier, boxed text; undo of crop
- [ ] Library text search: new captures searchable within seconds, older ones caught up in the background, matching line shown, "still reading" note
- [ ] Annotating image files: Open With, the Quick Action/Service, a Dock drop, Annotate Image… (⇧⌘O); Save suggests "(edited).png" beside the original; closing with unsaved marks asks
- [ ] Copy Text on a QR code (a link, an email, Wi-Fi text) and on text with a QR code beside it
- [ ] The window's new content surfaces in light and dark mode, with Increase Contrast, and on macOS 13–15
- [ ] Copy Text link prompt: one link (Return opens, Esc closes), several links, an email address, closing on an outside click and after 15 s, Reduce Motion
- [ ] All-in-One: no crash when dragging; ⌘C copies the area; F/W/S/⇧F/⇧W; the remembered target and the inline target picker (back with ‹ or Esc)
- [ ] Recording a window with WindowPicker (highlight follows the pointer; multi-display)
- [ ] Permissions persist across an update (install 0.5.14, then update to the next release)
- [ ] Updater from a disk image or a standard account: installs into Applications, asks for a password when needed, closes other copies
- [ ] Fix Permissions / Restart Marquee on the Permissions page
- [ ] Camera bubble: each shape/size/corner/glow, dragging while recording, switching and unplugging cameras, mirror; voice file saved next to the recording
- [ ] Scrolling capture: manual scroll and Auto-scroll on a long web page, a page with a sticky header, and a chat
- [ ] Measure guides (H/V, drag, arrows, Tab, ⌫) and measuring on two displays at once
- [ ] Color picker from the menu bar, a shortcut, Home and All-in-One: clicks and Esc work
- [ ] Video editor: trim, cut sections (I/O, Remove Section), text overlays (drag to place, layers panel show/hide/reorder, export position), mute, copy, export MP4/GIF; recording at 1080p/720p
- [ ] Annotate: redact styles, moving/resizing redactions, Select tool, small images show every control
- [ ] Updates: red dot, menu item and notification when a release appears (hourly check); windows open centered
- [ ] Quick Access hover corners and the new annotate toolbar (color dots show their colors on glass)
- [ ] Clipboard panel: Magic Mouse scrolling over a browser, click to paste, closing rules, categories, link and file previews
- [ ] Ignored apps: copies from Passwords and an added app aren't saved; "Ignore and Delete Its Items"
- [ ] Liquid Glass pages in light and dark mode, and on macOS 13–15 (material fallbacks)

## Next up

- **January: switch back to the usual icon.** Put `standard` in `scripts/icon-edition` (the app icon), point `site/index.html` back to `assets/logo.svg` and `assets/favicon.svg`, take out the holiday ribbon, lights and snow (the "Holidays" CSS block and the `.holiday`, `.lights` and `.snow` elements), then release. The originals (`scripts/make-icon.swift`, `site/assets/logo.svg`) were never changed. The holiday sound can stay as an option.

1. **Custom domain**: point marquee.nahid.bd at GitHub Pages: add `site/CNAME` containing `marquee.nahid.bd`, update links in README / site / `video/demo.html` if the canonical URL changes. Needs a DNS CNAME `marquee → treposting.github.io` at the domain provider.
2. **Social versions of the demo**: square (1080×1080) and vertical (1080×1920) renders. Make `video/demo.html` size-aware or add a layout per format.

## Backlog

- [ ] Rich text (RTF/HTML) in clipboard history
- [ ] Notarized releases (needs an Apple Developer ID, $99/year; removes the right-click → Open step)
- [ ] Windows version: proposed as a separate native C#/.NET app built in phases (capture + clipboard first). Not started; waiting on a go-ahead.

## Notes

- The release signing certificate (`marquee-signing.p12` and its password) lives with the maintainer and in the repo secrets. Losing it means users re-grant permissions once.
- Releases are triggered from Actions, never by pushing tags.
