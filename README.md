# Quickshell configuration

A Quickshell desktop shell configuration for Hyprland.

## Dependencies

The package names below are for Arch Linux and CachyOS.

### Required packages

Required packages:

- `quickshell` — runs the QML shell and brings in its Qt 6 and Wayland modules.
- `hyprland` — provides the compositor and `hyprctl` commands used for workspaces, keyboard layouts, and window focus. The Hyprland page reads every option from `hyprctl descriptions`, so use a version that has it (0.50 or newer). Both the hyprlang (`.conf`) and the Lua (`hyprland.lua`, 0.55 and newer) formats are supported.
- `networkmanager` — provides `nmcli` for Wi-Fi controls.
- `bluez` — provides Bluetooth support. `busctl` from `systemd` reads Bluetooth signal strength, and `udevadm` from `systemd` reports the camera switch.
- `pipewire`, `pipewire-audio`, and `wireplumber` — provide audio devices and routing. Add `pipewire-pulse` for PulseAudio compatibility with other applications.
- `upower` — provides battery and power-profile information.
- `swaybg` — applies the shared desktop and lock screen wallpaper.
- `procps-ng` — provides `pkill` so wallpaper changes replace the previous `swaybg` process.
- `brightnessctl` — controls display backlight brightness.
- `howdy` (optional, `howdy-next` from the AUR) — face unlock on the lock screen with an IR camera. See "Face unlock" below.
- `xdg-utils` — provides `xdg-open` for opening files and web links, and `xdg-mime` and `xdg-settings` for the default apps.
- `glib2` — provides `gio`, which reads the default apps and the thumbnails shown in launcher results.
- `bc` — provides calculator results in the launcher.
- `wl-clipboard` and `cliphist` — record the clipboard history shown by the clipboard menu.
- `slurp` and `grim` — select an area and take the screenshot.
- `wl-screenrec` or `wf-recorder` — records the selected area (`wl-screenrec` is used when both are installed; `wf-recorder` is in the official repos).
- `hyprpicker` — picks a colour from the screen.
- `libnotify` — provides `notify-send` for the capture notifications.
- `wtype` — pastes the picked clipboard item into the focused window.
- `ttf-material-symbols-variable` — provides the interface icon font.
- `adwaita-fonts` — provides the configured text font.
- `adwaita-icon-theme` — supplies application and system icons.

The standard Arch base packages provide shell tools used by the configuration, including `sh`, `awk` (`gawk`), `cat`, `df` (`coreutils`), `find` (`findutils`), `head`, `sed`, `sleep`, `lscpu` (`util-linux`), and `systemctl`/`busctl` (`systemd`).

### Optional system information tools

These optional packages enable additional hardware readings on the System Info page. Without them, those readings are unavailable.

- `lm_sensors` — provides `sensors` for temperature readings. Support depends on the hardware and sensor configuration.
- `pciutils` — provides `lspci` for graphics-device identification.

### Optional launcher tools

- `python` — installs the desktop entries of the apps from their `app.json`, and runs the launcher sources for recent files, editor projects, Obsidian notes and browser history (standard library only).
- `ffmpeg` (with `ffprobe`) — the Audio player reads tags and makes covers with it. `go` builds the small helper that lets it appear as an MPRIS player, and the pixel engine of Paint.
- `mpv` — the Audio player plays sound with it (without a window).
- `ffmpegthumbnailer` — makes album covers and video frames for file previews in the launcher.
- `systemd` — `busctl` asks apps that offer their own results (GNOME search providers, installed by apps such as Files, Calculator and Firefox).
- `gtk3` — `gtk-update-icon-cache` refreshes the icon cache so the Settings window's gear icon shows.

### Optional hardware pages

Pages for hardware or tools that are missing are hidden.

- `cups` — Settings → Printers (queues, default printer, test page). Add `sane` for scanners.
- `udisks2` — Settings → Storage mounts, unmounts and ejects drives. `smartmontools` adds drive health, which needs administrator rights.
- `nvidia-utils` — GPU details (usage, memory, power) for NVIDIA cards, in Settings → System → Detailed.
- `chwd` (CachyOS) — shows the installed hardware profile in Settings → System → Detailed.
- `brightnessctl` — also drives the keyboard backlight, when the laptop has one.

### Optional capture tools

- `tesseract` and `tesseract-data-eng` — "Extract text" in the screenshot selector reads the words in the chosen area. Add `tesseract-data-ara` or another language package for more languages, then set them in Settings → Clipboard & capture (for example `eng+ara`).
- `zbar` — provides `zbarimg`, which reads QR codes for the QR option of the screenshot selector.
- `qrencode` — draws the QR code for sharing the Wi-Fi network.

### Screenshot editor

After an area screenshot you can draw on it before you share it: press Edit on the "Screenshot copied" or "Screenshot saved" notification (or turn on Settings → Clipboard & capture → "Open the editor after a screenshot" to go straight there). The editor has arrows, rectangles, a pen, a highlighter, text, pixelate and blur for hiding passwords or names, and crop, with seven colours and three sizes. `Ctrl+Z` and `Ctrl+Y` undo and redo, `Ctrl+C` copies the result, `Ctrl+S` saves it to your screenshot folder as `Screenshot_<date>.png`, and `Esc` closes. The letters A, R, P, H, T, X, B and C pick the tools, and 1, 2 and 3 the size. The image keeps its full resolution, whatever the screen's scale. Open any image in it with `qs ipc call capture edit /path/to/image.png` (`closeEditor` closes it). It floats by a window rule (`title = "^(Screenshot editor)$"` in the Hyprland window rules).

### Optional settings tools

- `hyprsunset` — running in the background, it enables the night light controls in Settings → Display.
- `matugen` — enables "Match the wallpaper" in Settings → Appearance.
- `gnome-control-center` — the "Add or remove accounts" button in Settings → Accounts opens its online accounts window. Existing accounts are listed without it.
- A Secret Service such as `gnome-keyring` — Settings → Passwords & keys lists your keyrings and the passwords apps saved in them: lock, unlock, change a keyring's password, make one the default, add, copy and delete passwords. The page talks to it through a small Go helper (`helpers/keyring`, built on first use, needs `go`) that waits for the keyring's own password prompt. Copy uses `wl-copy --sensitive`, so `cliphist` leaves it out of the history, and the clipboard is cleared after 45 seconds if it still holds the password. The same page has tabs for SSH keys in `~/.ssh` (make an ed25519 key with `ssh-keygen`, copy the public half, move a pair to the trash with `gio trash`) and, when `gpg` is installed, GPG keys (copy a public key; delete keys you only have the public half of).

### Services and hardware

Network, Bluetooth, audio, and power controls require their corresponding system services to be running. On a typical system, enable NetworkManager and BlueZ with:

```sh
sudo systemctl enable --now NetworkManager bluetooth
```

PipeWire, WirePlumber, and UPower should also be available to the user session. Backlight control requires a supported backlight device and suitable permissions. Wi-Fi, Bluetooth, battery, and temperature features naturally depend on compatible hardware.

### Idle lock and wallpaper

The shell includes its own idle monitor and Wayland session lock. It authenticates through the system PAM `login` service and defaults to locking after 5 minutes, with displays turning off after 10 minutes. Configure the timers in Settings → Lock & idle. The Quick Settings footer can pause auto-lock for an hour without changing the saved settings. `Super + L` locks immediately. Locking pauses whatever is playing (every MPRIS player: browsers, mpv, the Audio app). The lock screen has an eye in the password field (shown while the pointer is over it) to show what was typed, and Restart and Shut down buttons at the bottom that need a second click within 4 seconds. Notifications that came in show on the left of the lock screen, newest first; Settings → Lock & idle chooses whether they show the app and title only (the default), their text too, or none. After too many wrong passwords `pam_faillock` locks the account for a while (10 minutes unless `/etc/security/faillock.conf` says otherwise) and refuses even the right password: the lock screen reads that state and shows how long is left instead of "didn't match", and does not send passwords until it is over.

### Assistant

Octo as a small assistant at the top middle of the screen (`modules/Assistant`). It asks with a No and a Yes button; Yes starts "listening", where a ring of sound-wave bars stands around the panel's border. It never takes the keyboard, so it is answered with the mouse. Settings → Assistant picks the look: **Chip** (glass pill, Octo in a round tile), **Island** (black pill) or **Tab** (hangs from the top edge) or **Notch** (the same tab in pitch black). Try it with `qs ipc call assistant ask "Wave hello?"`, `qs ipc call assistant mic`, `qs ipc call assistant say "Done!"`, `qs ipc call assistant style chip|island|tab|notch`, `qs ipc call assistant voice on|off|status` and `qs ipc call assistant dismiss`. The wave is a demo pattern for now (it stops by itself after 20 seconds); a real microphone level can drive `BorderWave.level` later.

#### Voice ("Octo, open Sound settings")

Settings → Assistant → "Say Octo" turns on `scripts/octo-voice/daemon.py`. It reads the microphone with `parec`, finds spoken segments, turns only those into text with an English [Moonshine](https://github.com/moonshine-ai/moonshine) model (Settings → Assistant → "How well it hears": Better = Small Streaming, hears much more and is told "Octo" and your page and app names, about 430 MB of memory; Light = Tiny, about 140 MB), and drops everything that does not start with "Octo" (nothing is stored, logged or sent). After the name it matches [hassil](https://github.com/home-assistant/hassil) sentence templates for four things: open a Settings page, open an app, go to workspace N, next or previous workspace. Say "Octo" alone and it waits 7 seconds for the command. It is off by default, and the shell's usual "Microphone on" message shows while it runs.

One-time setup (about 330 MB: the environment and both models, all in `~/.cache/quickshell/voice`, delete the folder to remove it): `sh ~/.config/quickshell/scripts/octo-voice/setup.sh`. It needs `uv` and `parec`. The wake word is the spoken word "Octo", not a trained wake-word model; if it misfires or misses, `WAKE` in the script holds the spellings it accepts, and an [openWakeWord](https://github.com/dscripka/openWakeWord) model trained on "Octo" can replace it later.

### Face unlock

The lock screen can look for your face first and fall back to the password. It uses Howdy through its own PAM service, so the system `login` stack is untouched. Setup once:

1. Install `howdy-next` (the original `howdy-git` no longer builds; it needs OpenCV 5).
2. `sudo howdy download-models`, then point it at the IR camera: `sudo howdy set device_path /dev/v4l/by-path/<your IR camera>` and check with `sudo howdy test`. If the IR light does not come on by itself, `linux-enable-ir-emitter` may be needed.
3. Enrol: `sudo howdy add`.
4. Create `/etc/pam.d/quickshell-lock`: `auth sufficient pam_howdy.so`, then `auth include login` and `account include login`.

The shell uses that service only when the file exists and Settings → Lock & idle → "Unlock with your face" is on. The scan runs before the password field appears, and Octo (the white octopus mascot, `components/octo`) sits above your picture: it looks around while scanning, jumps and waves when it knows you, and sweats when it does not. Click it after a miss to scan again, or type the password. Settings → Face unlock holds the mascot (live preview, colours, opacity, size, on or off) and the full Howdy configuration, enrolled faces and an on or off switch for Howdy itself; Howdy's files belong to root, so reading and saving ask for your password. Without the file nothing changes.

Choose a wallpaper in Settings → Appearance. The selected image is shared by the desktop and lock screen.

#### Face in administrator prompts

The shell's own password dialog (the polkit agent) can look for your face too. Octo shows in the dialog while Howdy looks; after it knows you the dialog says "It's you. Allow this?" with **Allow** and **Decline**, so a match alone never approves anything. With no match, or when the shell is not running, the password prompt works as before.

PAM can only be changed by root, so this is a one-time step in a terminal: `sudo ~/.config/quickshell/scripts/polkit-face/install.sh` (Settings → Face unlock → Administrator prompts copies the command), then switch the option on. `sudo .../install.sh --remove` puts everything back. It adds two lines before the login stack in `/etc/pam.d/polkit-1` (the original is kept as `polkit-1.quickshell-backup`) and a small root-owned helper in `/usr/local/lib/quickshell-polkit/`; the helper asks the shell through a socket in `/run/quickshell-polkit/` and logs to the journal (`journalctl -t quickshell-polkit`). Keep a terminal with `sudo` open while you test.

This asks for your consent, it does not prove it: anything running as you could answer "allow" while your face is in front of the camera. For prompts you want to be sure of, decline and type the password.

### Administrator prompts (polkit)

The shell is the polkit agent (`modules/Polkit/`, `Quickshell.Services.Polkit`). When a program asks for administrator rights (`pkexec`, Settings pages, disk and printer tools) a glass dialog (`components/GlassDialog.qml`, blurred by the `quickshell-polkit` layer rule) asks for your password; Escape cancels. Only one agent can be registered, so another one (`polkit-gnome`, `lxqt-policykit`, `hyprpolkitagent`) must not be started with the session. To use another agent instead, turn it off in Settings → Lock & idle or set `"polkit": { "enabled": false }` in `config.json` (default: on).

### File dialogs (portal)

Widgets on the desktop (**experimental**: new and only lightly tried, marked as such in Settings; `modules/Widgets/`, `services/DesktopWidgets.qml`): a clock (stacked, one-line or analog), sound waves (bars, vertical or circular, all made of bars) and a calendar, drawn straight on the wallpaper behind the windows, and clicks go through them. Settings → Appearance → Desktop widgets, `qs ipc call widgets edit` or the `widgets-edit` shortcut turn on edit mode: drag to move (it snaps to the edges and middle), the wheel or the − + buttons resize, the sliders button opens the options of that widget (clock type, colours with a reset to the theme's, font with search and the playful ones first, weight, shadow, see-through), the bin removes, the tray at the bottom adds more; Escape or Done leaves it. The sound waves listen to what the speakers play: `pw-record` (PipeWire) feeds `helpers/audio-wave`, a small Go program built on first use, and nothing runs while no waves widget exists. Places are saved in `config.overrides.json` (`widgetItems`).

The open and save dialogs of other apps (VS Code, Firefox, Claude, ...) are drawn by the shell too (`modules/FileChooser/`, in the same glass look). `helpers/portal-filechooser` (Go) is an `xdg-desktop-portal` file chooser backend: it takes the portal's `FileChooser` requests, hands them to the shell, and returns the chosen paths. When the shell starts it writes three small files (`~/.local/share/xdg-desktop-portal/portals/quickshell.portal`, `~/.config/xdg-desktop-portal/<desktop>-portals.conf`, and a D-Bus service file) and restarts `xdg-desktop-portal` once; the GTK portal stays as the fallback, also while the shell is not running. A `<desktop>-portals.conf` that is not ours is never overwritten (the helper tells you what to add). Turn it off in Settings → Default apps → File dialogs or with `"fileChooser": { "enabled": false }` in `config.json` (default: on); that removes the files again. Needs Go (built on first use) and `xdg-desktop-portal`. The dialog works fully from the keyboard: just type to search the folder (Enter opens the first match, Down goes into the list), arrows, Home/End and the page keys move, Enter opens, Backspace or Alt+Up goes up, Ctrl+L edits the path, Ctrl+G switches rows and tiles, Ctrl+H shows hidden files, Ctrl+A selects all files, Escape clears the search and then cancels. Native message boxes of an app (like VS Code's Git "Sync" question) are not portal dialogs and keep their toolkit's look.

### Settings window

Open it from the Quick Settings footer, or bind a key to `qs ipc call settings toggle` (also `open`, `close`, and `page <name>`, e.g. `page appearance`). Changes you make there are kept in `config.overrides.json` (generated and git-ignored), so the hand-written `config.json` stays the base; Settings → About lists any missing command-line tools.

### Health

Settings → Health checks what can go wrong with the shell and shows only the problems, grouped by kind, or "All good". It lists command-line tools that are missing, small helpers that are not built or cannot be built (with Build now, which builds them into `~/.cache/quickshell`), errors in the shell's log since it last loaded and a warning when Quickshell was built for another Qt version, Hyprland config errors and a missing `source`/`dofile` line for the files Settings writes, desktop entries or icons of the shell's apps that are missing (Reinstall runs `scripts/install-app-icons.sh`), and services that get in the way: another notification daemon, a second polkit agent, or the file chooser portal not running. A fix button appears only where the fix is safe; for the rest it tells you what to change, and Copy puts the line or the errors on the clipboard. The checks run when you open the page and when you press Refresh, never in the background.

### Apps and switching them off

The apps of the shell (Processes, Timer, Audio) are folders in `apps/`, each with an `app.json` that says what it is: name, icon, window title and size, the words that find it in the launcher, its IPC target and the file types it opens. `services/Apps.qml` reads them, and the loader in `shell.qml`, the launcher, the dock and the desktop entries (`scripts/install-apps.py`) all follow them, so nothing else names an app.

- Switch an app off with `"apps": { "disabled": ["timer"] }` in `config.json` (ids: `processes`, `timer`, `audio`). It is then not loaded, not found by the launcher and has no desktop entry; an app of its own (Audio) is told to quit. Nothing is switched off by default.
- An app is either `inline` (loaded by the shell) or `process` (a program of its own, started when you open it and quitting when it is not in use; Audio is the one that is). Each app folder is imported once in `shell.qml` so its files see each other; to remove an app for good, delete its folder and that line.
- Window rules are still in your Hyprland config (`title = "^(Timer)$"` …); the size to use is in the app's `app.json`.

### Notepad

A small notes app in `apps/Notepad/`: a list of notes on the left (pinned first, then the latest; drag its edge to change the width, hover a note for an `x` that deletes it, drag a note to put it where you want; pinned notes stay first and new notes start at the top), the editor on the right, a search box, and open, save, copy, pin and delete under the editor. Notes are saved as you type in `~/.local/share/quickshell/notepad/notes.json`; the first line is the title.

- Open it with `qs ipc call notepad toggle` (also `open`, `close`, `create` for a new note, `openFile <path>`), or bind `bind = $mainMod, N, global, quickshell:notepad`. It is also in the launcher and the dock.
- `Ctrl + N` makes a note, `Ctrl + F` searches, `Ctrl + B` folds the list away, `Ctrl + Shift + V` switches between Edit (write) and View (the note shown as Markdown: headings, lists, code, tables, links), `Ctrl + O` opens a text file as a note, `Ctrl + S` saves the note to the file it came from (or asks where), `Ctrl + Shift + S` always asks. Opening a file does not change it until you save.
- It lists itself as an app for plain text and Markdown files, so it appears in Settings → Default apps → Text and code; pick it there to make it the default for text files.
- Opening a file (or the app) while the window is on another workspace brings it to the workspace you are on.
- It opens as a floating window like Settings; the rule for that is in the Hyprland window rules (`class = "dev.noctalia.noctalia-qs", title = "^(Notepad)$"`).

### Camera message

When the laptop's camera switch cuts or restores the camera, the shell shows "Camera on" or "Camera off". The switch disconnects the camera from USB, and `udevadm monitor` (from `systemd`) reports that, so nothing is polled and no key bind is needed.

### Emoji and symbols

The clipboard menu (`Super + V`) has a smiley button next to the search box that switches it to an emoji and symbol picker: tabs for the groups (recent, smileys, people, animals, food, activities, travel, objects, symbols, flags and text symbols such as arrows and Greek letters), a search by name or keyword, and a click or `Enter` pastes the pick into the window you came from (the menu remembers that window and refocuses it, so a click pastes too, as it does for the clipboard items). The arrow keys move over the grid and `Tab` changes the group. To open it directly, bind `bind = $mainMod, semicolon, global, quickshell:emoji`. The list is `assets/emoji.json` (made from the gemoji data, MIT); the recently used ones are in `~/.local/share/quickshell/emoji-recent.json`.

### Processes

A task manager in `apps/Processes/`: every running program with its CPU and memory use (memory is PSS, which splits shared libraries between the programs that use them so the column adds up to what is really used; the resident size `ps` and btop show is in the status line when a row is picked, and is used for processes of other users, whose PSS cannot be read), grouped by program (a browser's many helpers become one row) or listed one by one, only yours or everyone's, a search, and a click on a column title sorts by it. Pick a row and press `Delete` (or the buttons in the title bar) to end it; Force quit stops it at once. The shell itself, Hyprland and the first process cannot be ended from here, and processes of other users need administrator rights. Nothing runs while the window is closed.

- Open it with `qs ipc call processes toggle` (also `open`, `close`), or bind `bind = $mainMod, Escape, global, quickshell:processes`. It is also in the launcher, the dock, and the memory tile of Quick Settings opens it (the processor tile opens Settings → System in its Detailed look, the storage tile Settings → Storage).
- Keys: `Ctrl+F` search, `Down` from the search box or `Tab` to the list, `Up`/`Down`/`Home`/`End`/`PageUp`/`PageDown` pick a program (`Up` on the first goes back to the search), `Delete` ends it, `Shift+Delete` forces it, `Ctrl+1` to `Ctrl+4` sort by name, CPU, memory or PID (again to reverse), `Ctrl+G` programs or processes, `Ctrl+U` yours or everyone's, `Escape` clears the search, then closes.
- It opens as a floating window like Settings (`title = "^(Processes)$"` in the Hyprland window rules).

### Audio

A player in `apps/Audio/`. It indexes the folders you give it (`~/Music` to start; Folders in the sidebar adds or removes more, subfolders included) and shows the tracks, albums and artists, favourites and recently played. Tracks are read once with `ffprobe` (tags, length) and `ffmpeg` (the cover: the picture inside the file, a frame of a video, or `cover.jpg`/`folder.jpg` beside it) and again only when the file changes. The index is in `~/.local/share/quickshell/audio/library.json`, the covers in `~/.cache/quickshell/audio/`, and the queue, the place in the track, volume, shuffle, repeat and speed in `player.json` next to it, so it carries on after a restart. The sound comes from an `mpv` process (no window, driven over its socket), so it plays on while the window is closed.

- A queue you reorder by dragging, shuffle, repeat (off, all, one), speed 0.75 to 2, a sleep timer that fades out, and lyrics shown in time from a `.lrc` file with the same name beside the track (or the lyrics tag of the file); click a line to jump to it.
- It is an MPRIS player (`helpers/audio-mpris`, a small Go program built into `~/.cache/quickshell/audio` on first use, so it needs `go`): Quick Settings' media card, `playerctl` and the media keys show and control it, with the track list, seeking, volume, shuffle and loop. If the helper cannot start the rest still works.
- Audio runs as a program of its own (`audio.qml`, started with `qs -p audio.qml`), not inside the shell: it starts when you open it and quits by itself a minute after the window is closed and the sound is off. A shell reload or restart does not stop the sound, and when Audio is not in use nothing of it is running. `apps/Audio/scripts/ctl.sh` starts it when needed and passes a command on; the shell keeps only the shortcuts and the `audio` IPC target, which call it.
- Open it with `qs ipc call audio toggle` (also `open`, `close`, `playpause`, `play`, `pause`, `next`, `previous`, `stop`, `openFile <path>`, `enqueue <path>`, `volume <0-100>`), or bind `bind = $mainMod, M, global, quickshell:audio`; `audioPlayPause`, `audioNext` and `audioPrevious` are shortcuts too. These start Audio when it is not running (`close`, `pause`, `next` and the like do nothing then). To read what is playing use `qs -p audio.qml ipc call audio status`. It is also in the launcher and the dock, plays files dropped on the window and is offered for audio files (Settings → Default apps).
- Keys: `Space` play/pause, `Left`/`Right` seek 5 s, `Up`/`Down` volume, `Ctrl+Left`/`Ctrl+Right` previous/next, `Ctrl+F` search, `Ctrl+L` lyrics, `Ctrl+J` queue, `Ctrl+B` sidebar, `Ctrl+O` open files, `Ctrl+Shift+S` shuffle, `Ctrl+R` repeat, `Ctrl+1` to `Ctrl+5` the sections of the sidebar. The window opens with the list focused: `Up`/`Down`/`Home`/`End`/`PageUp`/`PageDown` pick a track (the arrows move through an album grid), `Enter` plays it or opens the album or artist, and on a track `Ctrl+Enter` queues it, `Shift+Enter` plays it next and `Ctrl+D` favourites it. `Up` on the first row goes to the search box, `Down` or `Enter` in it goes back to the list. While a list has the focus the arrows are the list's; click outside it and they are the volume and seek keys again.
- It opens as a floating window like Settings (`title = "^(Audio)$"` in the Hyprland window rules).

### Keyboard

Every app can be used without a mouse. `Tab` and `Shift+Tab` move between the controls, an outline shows which one has the focus, `Enter` or `Space` presses a button, `Left`/`Right` change a segmented choice, and a list takes `Up`/`Down`/`Home`/`End`/`PageUp`/`PageDown` and `Enter`. Typing a letter in Audio or Processes, wherever the focus is, goes to the search box. Pressing anywhere with the mouse takes the focus (and so the outline) away. The controls in `components/` (`PillButton`, `IconButton`, `Segmented`, `FocusRing`, `ListNav`, `ClickAway`) do this, so a new app gets it by using them.

### Timer

Countdown timers and a stopwatch in `apps/Timer/`. Pick a time (1 minute to 1 hour) or type one (`5:30`, `90` minutes, `1h 30m`, `45s`) with an optional name; run as many timers as you like, pause, restart or remove each, and a finished one rings with a notification and a sound (`canberra-gtk-play`, or `paplay` as the fallback). Timers are end times kept in `~/.local/share/quickshell/timer/timers.json`, so they go on while the window is closed and across a restart, and nothing is polled. The stopwatch has laps.

- Open it with `qs ipc call timer toggle` (also `open`, `close`, `start 5m "tea"`), or bind `bind = $mainMod, T, global, quickshell:timer`. It is also in the launcher and the dock.
- It opens as a floating window like Settings (`title = "^(Timer)$"` in the Hyprland window rules).

### Paint

An image editor in `apps/Paint/`, in the spirit of Paint.NET. **Experimental**: it is new and has only been tried a little, so a tool may misbehave (the window says so in its title bar); save often, and use `.ora` to keep the layers. The pixels live in a small Go program (`helpers/paint-engine`, standard library only, built into `~/.cache/quickshell/paint` on first use, so it needs `go`) that owns the layers, the selection and the history, does all the drawing and writes what is on screen as 256 px tiles under `$XDG_RUNTIME_DIR/quickshell-paint`; the window is only the screen and the pointer. The document stays when the window is closed.

- **Tools** (the toolbox layout of Paint.NET, with its letters): rectangle, ellipse and lasso select, magic wand (contiguous or global, with tolerance), move selected pixels, move selection, zoom, pan (or hold `Space`), paint bucket, gradient (linear, reflected, diamond, radial, conical), paintbrush (size, hardness, spacing, antialiasing), eraser, pencil, colour picker (layer or image), clone stamp (`Ctrl+click` sets the source), recolor, text, line/curve (drag the dots to bend it) and shapes (rectangle, rounded, ellipse, triangle, diamond, pentagon, hexagon, star; outline, filled or both). A line or shape stays editable until `Enter`, another tool or a new shape. Left button draws with the primary colour, right button with the secondary. Selections take `Ctrl` (add) and `Alt` (subtract), and every drawing tool only paints inside the selection.
- **Layers**: add, duplicate, delete, reorder (drag a layer, or `Ctrl+[` / `Ctrl+]`), merge down, rename (double click or `F2`), hide, opacity and blend mode (multiply, screen, overlay, darken, lighten, add, difference). **Text layers** stay text: click with the Text tool to type (`Ctrl+Enter` or a click elsewhere finishes, `Esc` cancels), click the text again to edit it, change font, size, bold, italic, underline, alignment and colour afterwards, and move it with the Move tool. Anything that needs pixels (an adjustment, flip, rotate, crop) turns text layers into pixels first.
- **History**: every step is listed in the History panel; click one to go there. `Ctrl+Z`, `Ctrl+Y`.
- **Menus**: File (new, open, open as layer, save, save as), Edit (cut, copy, paste as a new layer, erase, fill, select all, deselect, invert), Image (crop to selection, resize, canvas size, flip, rotate, flatten), Layers, Adjustments (invert, black and white, sepia, brightness, contrast, saturation, hue, posterize), Effects (blur, sharpen, pixelate, noise), View (zoom, panels). Adjustments and effects apply to the selection.
- **Files**: `.ora` (OpenRaster) keeps the layers and the text, and opens in Krita and GIMP too; `.png`, `.jpg` and `.gif` are flattened. Opening reads `.ora`, `.png`, `.jpg` and `.gif`. Copy and paste go through the system clipboard with `wl-copy` and `wl-paste` when they are installed (they are optional).
- Open it with `qs ipc call paint toggle` (also `open`, `close`, `openFile /path`, `create 800 600`), or bind `bind = $mainMod, P, global, quickshell:paint`. It is also in the launcher and the dock.
- Not there (yet): selections that follow a curve of anti-aliased edges (selection edges are hard), a live preview in the adjustment dialogs, `.webp` and `.psd`.

### Keyboard layouts

Settings → Keyboard edits the layouts, their variants and the switching shortcut. Apply changes them in the running Hyprland session and writes them to `~/.config/hypr/config/keyboard.conf`; the first Apply also adds `source = ~/.config/hypr/config/keyboard.conf` to `hyprland.conf` (after the window rules) so they are used on the next start. That file is overwritten by Settings, and it takes precedence over `kb_layout`, `kb_variant` and `kb_options` in `input.conf`. On a laptop with a keyboard backlight it also sets the light's level and can turn it off when idle; until you pick a level the laptop's own auto mode is left alone.

### Bar styles

With separate workspaces per screen (Settings → Display), Super + ` (the key left of 1, matched by its key code so it also works in the Arabic layout) then a number 1–N jumps to that workspace of the second screen: with five per screen, Super + ` + 1 is workspace 6. Hold ` and press as many numbers as you like (letting go of ` ends it), or tap ` and press one number; Super can be held or not. Escape or any other key cancels. The binds are written to `~/.config/hypr/config/quickshell.lua` (or `.conf`) as a submap, and take effect after Hyprland reloads its config.

Settings → Appearance → Bar picks the look of the bar: Classic (one strip), Capsule (one rounded shape floating a little off the edge), Islands (workspaces, clock and status each in their own shape) or Inset (a solid bar with the desktop as a rounded sheet beside it). The bar can be on any edge. Every style takes the same room at the screen edge (50 px), so windows never move when the style changes: Capsule and Islands leave a 4 px gap to the screen edge and their shape fills the other 46 px. Settings → Bar → Sound waves (off by default) adds a few small bars above the tray icons that move with the sound that plays and show only while something plays; it listens through the same `pw-record` and `helpers/audio-wave` as the desktop widget (see above), only while it is on. While a screen recording runs, a red capsule with the time shows under the waves in every bar; pointing at it turns the dot into a stop square, and a click (or Enter) stops and saves the recording. A countdown of the Timer app shows the same way, with the time left of the one that ends first (and `+N` for more); a click opens Timer. A microphone shows among the status icons only while an app records from it (orange); a click mutes or unmutes it (grey `mic_off` while muted). Listening to what plays, like the sound waves do, does not count.

### Hyprland

Settings → Hyprland lists every option of the installed Hyprland, with its description, range and choices, taken from `hyprctl descriptions`. Changes apply at once and are written to `~/.config/hypr/config/quickshell.conf` (and `quickshell.lua` for the Lua format); the first change adds `source = ~/.config/hypr/config/quickshell.conf` to `hyprland.conf` (or a `dofile` to `hyprland.lua`), after your own files so the values you change win. Your own files are never edited: reset one value, reset all, or switch the page to read-only to leave Hyprland to them. The active border and the border of grouped windows follow the accent colour (it can be turned off).

### Launcher

Settings → Launcher chooses where results come from (apps, Settings, files, web) and in which order (drag to sort). Settings is an app in the launcher, and its pages and Hyprland options are results. Apps that offer results through the GNOME search-provider interface are asked, and recent files, VS Code projects, browser history, and (when the app is found) Antigravity, Cursor and Windsurf projects and Obsidian notes are built-in sources; "Turn on new histories" decides whether one found later starts on (`search.enableNewHistory`); any command can be added as a source (it gets the typed words as `$1` and prints `title`, a tab, `detail`, a tab, `what to open`). File names are looked up as you type (no index): choose the folders to look in or leave out, hidden files and the depth under Files and folders. Type `>` and a command to run it in Alacritty: it runs in your own shell (`$SHELL`, so fish syntax works), and the terminal stays open on that shell afterwards; `>` alone opens Alacritty. A colour code (`#ff8800`, `rgb(255, 136, 0)`, `hsl(32, 100%, 50%)`) shows the colour and the same colour written as hex, RGB, HSL and `Qt.rgba`; Enter copies the one picked. On a file or folder, `Ctrl + Enter` shows it in its folder in the file manager (selected, through `org.freedesktop.FileManager1`), and the hint on the right says so.

### Notifications, dock and the overview

Drag a notification toward the screen edge the panel is on (right with the bar on the right, left with it on the left) to dismiss it; Clear all slides them out the same way. Notifications show the buttons an app sends (Edit, Save, Reply, ...) right on the pop-up, and a picture sent with one (a screenshot) as a preview. At most three pop-ups show at a time; older ones stay in the panel.

Right-click an app in the dock for its own actions from its desktop entry (Firefox: New Window, New Private Window), next to Open, Pin and Close.

The workspace overview (`Super + A`) shows each workspace's shape from Settings → Bar beside its number, and a window dropped beside another one no longer leaves both previews blank: a preview is made again once the windows have their new size.

Drop files from a file manager on a workspace in the bar to open them there: the workspace is shown and each file opens with its default app.

While something waits to print, a card between the notifications and Quick Settings lists the documents (the one printing, the ones waiting) with a button to cancel each, or all. Share the Wi-Fi you are on as a QR code a phone camera can join with: the QR button in Quick Settings → Wi-Fi (or Share network in the network's menu), or Share in Settings → Network. It needs `qrencode`; the password shows on request and can be copied. A network that signs in with an account (WPA Enterprise) cannot be shared this way.

### Startup and default apps

Settings → Startup apps lists the XDG autostart entries your session starts (`~/.config/autostart` and `/etc/xdg/autostart`, started by uwsm) and switches them on or off the way the autostart specification says, with a `Hidden=true` file of the same name. Added apps are written there too. What Hyprland starts itself (`exec-once`) is listed but not changed. Settings → Default apps reads and sets `mimeapps.list` through `gio` and `xdg-mime`.

### Autocomplete

Settings → Autocomplete (experimental, off by default) turns on word suggestions while typing in any app. The words for the keyboard layout in use show under the pointer, next to the text cursor, or in the corner of the window (your choice); `Tab` and `Shift + Tab` put the next or previous one into the text, `Escape` closes them and restores what was typed.

- A small helper, `helpers/ime/qs-ime.c`, registers as the Wayland input method. It is built into `~/.cache/quickshell/ime` the first time the feature is turned on, which needs a C compiler, `wayland-scanner` and the `wayland`, `libxkbcommon` and `pango` headers (`base-devel`, `wayland`, `libxkbcommon` and `pango` on Arch).
- Only one input method can run at a time, so it does not work next to fcitx5 or ibus.
- Word lists (the 200,000 most frequent words per language, seen at least 15 times, from the FrequencyWords project) are downloaded with `curl` into `~/.local/share/quickshell/autocomplete` the first time a layout's language is used.
- Password fields are never read, and blocked apps (terminals by default) are left alone entirely. Nothing that is typed leaves the computer.
- `qs ipc call autocomplete toggle` (also `enable`, `disable`, `status`) switches it from a key bind.

### Login screen (greetd)

`greeter/` is a separate, self-contained login screen that copies the lock screen's look (blurred wallpaper, large clock, picture and password pill). It is not loaded by the shell and nothing in the shell refers to it. It runs under greetd inside a minimal Hyprland (`greeter/hyprland-greeter.lua`) and uses `Quickshell.Services.Greetd`. The greeter user cannot read `~/.config`, so `install.sh` copies what it needs from your config (`config.overrides.json` first, then `config.json`): the colours and font are written into the installed `Theme.qml` (the values in `greeter/Theme.qml` are only the fallbacks), and the wallpaper is copied to `/etc/greetd/quickshell-greeter/`. If no wallpaper is set, or it is missing or not an image, the greeter shows a plain background in your colours instead. Run the script again after changing the wallpaper or colours.

- Install with `cd ~/.config/quickshell/greeter && sudo ./install.sh <username>`. This installs `greetd` and writes `/etc/greetd/`; then `sudo systemctl enable greetd`.
- The pill at the bottom left picks the session. It lists the `.desktop` files in `/usr/share/wayland-sessions` (`Tab` in the password field also cycles them), and the last one used is remembered in `/var/cache/quickshell-greeter`. The buttons at the bottom right restart and power off.
- Face login: `sudo ./install.sh <username> --face` adds `auth sufficient pam_howdy.so` to `/etc/pam.d/greetd` (the original is kept as `greetd.quickshell-backup`; `--no-face` removes the line). The scan starts when the greeter appears and Octo shows it, using the colours, opacity and size from Settings → Face unlock (copied again each time you run the script). The password always works as well, and clicking Octo after a miss scans again. A face does not unlock the login keyring (gnome-keyring or kwallet): its password is only available when you type yours.
- Keep a spare TTY (`Ctrl + Alt + F3`) open while testing; check `journalctl -u greetd` if the screen does not appear.
