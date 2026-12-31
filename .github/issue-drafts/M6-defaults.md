# M6 — Desktop defaults drafts

## Start pipewire and wireplumber out of the box

- **Labels:** `bug`, `help wanted`
- **Roadmap milestone:** M6; gap D1
- **Suggested priority:** High
- **Dependencies:** Choose user-session autostart in niri or dynamod units;
  verify in QEMU/desktop.
- **Evidence:** `pipewire` and `wireplumber` are installed, but nothing starts
  them in `config/skel/.config/niri/autostart.sh` or as dynamod units.
- **Scope:** Start the audio stack with the desktop session and verify volume
  controls/playback.
- **Acceptance criteria:**
  - [ ] New session has working PipeWire audio without manual commands.
  - [ ] `wpctl status`/pactl shows devices; Waybar/playerctl integration works.
  - [ ] Session autostart or units fail cleanly if audio is absent.
- **Testing:** QEMU or hardware session; check audio devices and playback.

## Remove unused greetd/tuigreet or wire them properly

- **Labels:** `good first issue`, `enhancement`
- **Roadmap milestone:** M6; gap D2
- **Suggested priority:** Medium
- **Dependencies:** Maintainer decision: remove or reinstate.
- **Evidence:** `greetd`/`tuigreet` are installed and `/etc/greetd/config.toml`
  plus a wayland-session entry are written, but no unit starts greetd.
- **Scope:** Remove packages/config if unused, or add a working unit and test
  it. Do not leave a dead config.
- **Acceptance criteria:**
  - [ ] Either greetd is wired and verified, or packages/config/session file
    are removed.
  - [ ] Docs and tests reflect the choice.
  - [ ] QEMU boot/desktop login path still works.
- **Testing:** `make iso`; QEMU boot/login checks.

## Purge personal tmux session scripts from skel

- **Labels:** `good first issue`, `enhancement`
- **Roadmap milestone:** M6; gap D3
- **Suggested priority:** Medium
- **Dependencies:** None.
- **Evidence:** `config/skel/.config/tmux/sessions/` contains personal session
  scripts (`Masters-Thesis.sh`, `DawnCraft-Server.sh`, `AgriApp.sh`,
  `Advance-Guidance-AID.sh`, `Rust-freelist.sh`, `nvim-nordic.sh`).
- **Scope:** Remove the personal scripts and add one neutral example or drop
  the directory; check tmux config references.
- **Acceptance criteria:**
  - [ ] No personal/thesis-related files remain in `config/skel/`.
  - [ ] tmux still starts/works in a fresh user session.
  - [ ] Search docs/scripts for references.
- **Testing:** Build rootfs or grep check; open tmux in QEMU/manual test.

## Stop tracking fish_variables

- **Labels:** `good first issue`, `enhancement`
- **Roadmap milestone:** M6; gap D4
- **Suggested priority:** Low
- **Dependencies:** None.
- **Evidence:** `config/skel/.config/fish/fish_variables` is tracked machine
  state.
- **Scope:** Remove it from git and let fish generate it; check `.gitignore` if
  useful.
- **Acceptance criteria:**
  - [ ] File is no longer tracked nor copied to skel.
  - [ ] Fish starts normally for a new user.
- **Testing:** Build rootfs; check `/etc/skel`; fish startup.

## Start nm-applet from niri autostart or drop it

- **Labels:** `good first issue`, `enhancement`
- **Roadmap milestone:** M6; gap D5
- **Suggested priority:** Low
- **Dependencies:** None.
- **Evidence:** `network-manager-applet` is installed but `nm-applet` is never
  started, so Waybar's tray has no network companion.
- **Scope:** Start `nm-applet` in autostart or remove the package and adjust
  Waybar expectations.
- **Acceptance criteria:**
  - [ ] Autostart starts the tray applet or package is removed with docs
    updated.
  - [ ] Session tray works in QEMU/manual test.
- **Testing:** QEMU/manual desktop session.

## Delete unused wallpaper-test.jpg

- **Labels:** `good first issue`, `enhancement`
- **Roadmap milestone:** M6; gap D6
- **Suggested priority:** Low
- **Dependencies:** None.
- **Evidence:** `wallpaper-test.jpg` (223 KB) sits at repo root and is
  referenced only by `.dockerignore`.
- **Scope:** Delete the file and its `.dockerignore` entry if unused.
- **Acceptance criteria:**
  - [ ] File removed; no broken references.
- **Testing:** `grep` repository for references; Markdown/file check.

## Install wlogout icons once

- **Labels:** `good first issue`, `enhancement`
- **Roadmap milestone:** M6; gap D7
- **Suggested priority:** Low
- **Dependencies:** None.
- **Evidence:** wlogout icons are copied to
  `/usr/share/eclipse/wlogout/icons/` and also shipped through `config/skel`
  into every home directory.
- **Scope:** Keep one installation and point the skel config at the system
  path.
- **Acceptance criteria:**
  - [ ] Icons exist in one location only.
  - [ ] wlogout renders icons in a fresh user session.
- **Testing:** Manual wlogout check; file layout check in rootfs.

## Add a first-boot welcome or post-install checklist

- **Labels:** `enhancement`, `help wanted`
- **Roadmap milestone:** M6; gap D8
- **Suggested priority:** Medium
- **Dependencies:** Docs/commands stable; no GUI toolkit required (terminal
  welcome acceptable).
- **Evidence:** No welcome app, post-install checklist, or discovery of
  `dynamodctl` outside the README.
- **Scope:** Add a minimal first-boot experience that points at `dynamodctl`,
  log locations, and docs; keep it non-blocking and offline.
- **Acceptance criteria:**
  - [ ] New installs show/offer a welcome checklist once.
  - [ ] It references real commands and paths.
  - [ ] Opt-out documented.
- **Testing:** QEMU install and first boot.
