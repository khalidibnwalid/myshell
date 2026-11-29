# Ideas

A fresh list: none of these repeat the first 100 ideas or what the shell already does.

## Quality of life

### Bar and panels

1. [ ] Hover the clock for a small calendar with today's events; scroll it to page months.
2. [ ] A "now playing" strip in the bar (title scrolling, cover on hover) that hides when nothing plays.
3. [ ] Hover the battery for time left, power draw in watts and the profile in use.
4. [ ] Hover the Wi-Fi icon for the network name, signal and IP; click to copy the IP.
5. [ ] A small CPU/RAM sparkline in the bar that only appears when usage stays high.
6. [ ] Temperature warning badge when the CPU or GPU runs hot for a while.
7. [ ] Bar auto-hide per workspace (e.g. hidden on the gaming workspace).
8. [ ] A "focus" indicator when Do Not Disturb or a Timer focus session is on.
9. [ ] Tray icons: hide chosen ones behind an overflow arrow.
10. [ ] Middle-click the volume icon to mute, scroll it to change volume in 2% steps.
11. [ ] Scroll the brightness from a bar icon on laptops.
12. [ ] A world clock row in Quick Settings for chosen cities.

### Windows and workspaces

13. [ ] Drag a file onto a workspace dot in the bar to open it there.
14. [ ] Remember each app's last floating size and position.
15. [ ] Group windows of the same app into tabs (Hyprland groups) from a right-click.
16. [ ] "Send to other screen" in a window menu, keeping its size.
17. [ ] An empty-workspace screen with quick-launch buttons for your most used apps.
18. [ ] Auto-name a workspace after the app that fills it.
19. [ ] Window "always on top" toggle with a pin badge in the overview.
20. [ ] Dim inactive windows a little (a setting with a strength slider).
21. [ ] Highlight the focused window's border colour from the wallpaper.
22. [ ] Swap two workspaces by dragging one onto another in the overview.
23. [ ] Close all windows of a workspace from the overview.
24. [ ] A "peek desktop" key that slides windows away while held.

### Launcher

25. [ ] `!` prefixes listed with their icons when you type `!` alone.
26. [ ] Run a launcher result as administrator (pkexec) with Shift + Enter.
27. [ ] `#` to search inside Notepad notes.
28. [ ] `$` to search Audio's library and play a track.
29. [ ] Spell check: "did you mean" when nothing matches.
30. [ ] Show a result's keyboard shortcut if it has one.
31. [ ] Copy a result's path or command with Ctrl + C.
32. [ ] Open a file's folder with Ctrl + Enter.
33. [ ] Dictionary definitions for "define word".
34. [ ] Time zones: "time in tokyo".
35. [ ] Date math: "days until 1 jan", "today + 45 days".
36. [ ] Colour codes typed (#ff8800, rgb()) shown as a swatch with conversions.
37. [ ] Recently closed windows, to reopen an app you closed by mistake.

### Notifications

38. [ ] Show only the latest notification of a chat app, with "+5 more".
39. [ ] Priority apps that pierce Do Not Disturb.
40. [ ] A notification summary after Do Not Disturb ends ("12 while you were away").
41. [ ] Click a link in a notification body to open it.
42. [ ] Show progress bars for notifications that send a value hint (downloads, copies).
43. [ ] Mute all notifications while a fullscreen game or video runs.
44. [ ] Notification sounds follow the system volume and mute.

### Audio and media

45. [ ] Per-app output device (send music to headphones, calls to speakers).
46. [ ] An equalizer preset switcher (PipeWire filter chain).
47. [ ] Volume limiter for headphones (never above 70%).
48. [ ] Media keys control the player you used last, not the first one found.
49. [ ] Show the song in a toast when it changes (off by default).
50. [ ] Noise suppression toggle for the microphone (RNNoise filter).
51. [ ] Push-to-talk key that unmutes the mic while held.
52. [ ] Bluetooth headset battery level in the bar and Quick Settings.

### Screen and capture

53. [ ] Scrolling screenshot of a long page.
54. [ ] Screenshot of the whole screen with one key, no selection.
55. [ ] Record the screen with the mic and system sound mixed.
56. [ ] Trim the start and end of a recording before saving.
57. [ ] Colour picker history with copy as hex, rgb or hsl.
58. [ ] A ruler / pixel measure tool on screen.
59. [ ] Magnifier lens following the pointer.
60. [ ] Upload a screenshot and copy the link (to a service you choose).
61. [ ] Screen annotation mode: draw over the live screen during a presentation.

### Files and clipboard

62. [ ] Drop zone: drag files onto a bar shelf to keep them for later.
63. [ ] Clipboard sync between screenshots and files (paste an image as a file in a file dialog).
64. [ ] Merge several clipboard items into one paste.
65. [ ] Text transforms in the clipboard menu: UPPER, lower, trim, sort lines.
66. [ ] Paste the last 3 items in order with one shortcut.
67. [ ] File dialog bookmarks shared with Nautilus.
68. [ ] Recent downloads in Quick Settings, with open and show-in-folder.
69. [ ] Trash size and an empty-trash button in Storage.

### Network and devices

70. [ ] Wi-Fi QR code to share the current network.
71. [ ] Speed test from Quick Settings.
72. [ ] Data usage per network (metered warning).
73. [ ] Connect a phone with KDE Connect: notifications, files, battery.
74. [ ] Show which app keeps a disk busy before ejecting.
75. [ ] Printer queue with cancel in Quick Settings.
76. [ ] A "nearby Bluetooth devices" scan with one-click pairing.

### Lock, login and power

77. [ ] A message on the lock screen ("If found, call ...").
78. [ ] Show the weather and next event on the lock screen.
79. [ ] Lock automatically when the laptop lid closes on battery.
80. [ ] Hibernate when battery is critical, if swap allows.
81. [ ] Scheduled shutdown or suspend ("in 1 h", "at 23:00").
82. [ ] Wake-up alarm that resumes from suspend (rtcwake).
83. [ ] Power profile follows the charger automatically.

### Look and feel

84. [ ] Theme colours picked from the wallpaper (Material You style).
85. [ ] Light / dark wallpaper pairs that switch with the theme.
86. [ ] Per-workspace wallpapers.
87. [ ] Animated wallpapers (video) that pause on battery or when covered.
88. [ ] Corner radius and blur strength sliders for every panel at once.
89. [ ] A font picker for the whole shell.
90. [ ] Icon pack switcher with a preview.
91. [ ] Cursor theme and size in Settings.

### Settings and maintenance

92. [ ] Backup settings to a git repo or folder on a schedule.
93. [ ] A first-run tour that explains the main shortcuts.
94. [ ] Show the keys of every Settings action in tooltips.
95. [ ] Profiles: Work, Gaming, Presentation, each a set of settings switched at once.
96. [ ] Reset a single Settings page to defaults.
97. [ ] A changelog page reading the commits since the last update.
98. [ ] Update the shell from Settings (git pull with a diff preview).
99. [ ] Log viewer page for the shell, filterable by module.
100. [ ] Report a problem: copy system info, versions and the last errors in one click.

## New app ideas

Small apps of the shell's own, built like Notepad and Timer (a folder under `apps/`, an `app.json`, light when closed).

1. [ ] **Calculator**: a real calculator window with history, units and a programmer mode.
2. [ ] **Calendar**: month and week views, local and `.ics` / Google calendars, reminders through notifications.
3. [ ] **Weather**: forecast for chosen places (Open-Meteo), hourly graph, rain alerts.
4. [ ] **Todo**: lists with due dates, reminders, and a bar badge for today's tasks.
5. [ ] **Pomodoro / Focus**: work and break cycles that turn on Do Not Disturb, with daily stats.
6. [ ] **Image viewer**: fast viewer for folders, zoom, rotate, open in Paint or the screenshot editor.
7. [ ] **Video player**: a small mpv front end like Audio, with subtitles and resume.
8. [ ] **File manager**: a light two-pane manager using the shell's file dialog parts.
9. [ ] **Archive manager**: open, extract and create zip / tar / 7z.
10. [ ] **Disk usage**: a sunburst or treemap of what fills the disk, with delete to trash.
11. [ ] **System monitor graphs**: CPU, GPU, RAM, network and temperatures over time (beyond Processes).
12. [ ] **Password generator and vault viewer**: generate passwords and read your keyring entries.
13. [ ] **Authenticator**: TOTP codes (2FA) stored in the keyring, copy with a click.
14. [ ] **Translator**: Arabic ↔ English and more, with OCR from a screen area.
15. [ ] **Dictionary**: offline word lookup (dictd / WordNet), Arabic too.
16. [ ] **Prayer times**: times for your city, adhan notification, Qibla direction, Hijri date.
17. [ ] **Quran reader**: text and recitation, bookmarks and last-read position.
18. [ ] **Clipboard manager window**: a full window for history, pinned items and snippets.
19. [ ] **Color tool**: picker, palettes from images, contrast checker, exports for CSS / QML.
20. [ ] **Screen recorder window**: choose area, sound, format and quality, with a list of past recordings.
21. [ ] **Font viewer**: browse installed fonts, compare, type a sample, install new ones.
22. [ ] **Emoji / Unicode browser**: a full window for the picker, with favourites and skin tones.
23. [ ] **Markdown journal**: one note per day, calendar navigation, search.
24. [ ] **Habit tracker**: daily checkboxes with streaks, a small desktop widget.
25. [ ] **Expense tracker**: quick entries, categories, monthly totals and a chart.
26. [ ] **RSS reader**: feeds with unread counts and a bar badge.
27. [ ] **Podcast player**: subscriptions and downloads, built on Audio's engine.
28. [ ] **Webcam app**: preview, photos and short clips, mirror and timer.
29. [ ] **Sound recorder**: record the mic with a level meter, trim, save as opus or wav.
30. [ ] **Network tools**: ping, traceroute, DNS lookup, open ports, in one window.
31. [ ] **Log viewer**: journalctl with filters by unit, priority and time.
32. [ ] **Package updates**: list pacman / AUR / flatpak updates, update with one button, show news.
33. [ ] **Startup timer**: what slowed the last boot (systemd-analyze), as a chart.
34. [ ] **Hyprland keybind editor**: list, search, add and change binds with a key recorder.
35. [ ] **Window rules editor**: pick a window, choose float / size / workspace, write the rule.
36. [ ] **Phone link**: KDE Connect front end for files, SMS and notifications.
37. [ ] **Stopwatch board / world clocks**: big clocks for several cities side by side.
38. [ ] **Whiteboard**: a quick sketch canvas for diagrams, sharing Paint's engine.
39. [ ] **Snippet runner**: saved shell commands with names, run in Alacritty or quietly.
40. [ ] **Game launcher**: Steam, Lutris and Heroic games in one grid, with a gaming mode toggle.
