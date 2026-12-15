# BootBreaker Test Log

<!-- Owner: Eusef · Reviewer: Yuan.
     One row per emulator run. Objective 6: a 5-minute session with no crash
     on QEMU and on one other emulator (Bochs or VirtualBox). -->

| Date | Commit | Emulator + version | What was tested | Duration | Result | Notes |
|---|---|---|---|---|---|---|
| 2026-11-28 | `d9886ec` | QEMU 11.1.3 (SeaBIOS 1.17.0) | `test_print` | < 1 min | Pass | `print_str ok`, 0, 1234, 65535 on their own lines; X at row 10, col 20 |
| 2026-11-28 | `d9886ec` | QEMU 11.1.3 (SeaBIOS 1.17.0) | `test_input` | < 1 min | Pass | 18 ticks elapsed; idle dots while polling; LEFT 75, RIGHT 77, ESC 1 |
| 2026-11-29 | `ddbca10` | QEMU 11.1.3 (SeaBIOS 1.17.0) | `test_graphics` | < 1 min | Pass | Blue screen, 4 white corners, 16-colour strip, "edges ok", square animates |
| 2026-12-11 | `eadeb1b` | QEMU 11.1.0 (SeaBIOS 1.17.0) | full game, debug build, autopilot (`T`) | 5 min 30 s | Pass | 48/50 bricks, score 480, lives 3 throughout; screen still updating at every 30 s sample |
| 2026-12-12 | `eadeb1b` | Bochs 3.1 (`clock: sync=realtime`) | full game, debug build, autopilot (`T`) | 5 min | Pass | 47/50 bricks, score 470, lives 3 throughout; normal speed (ball crosses the screen in ~5 s, as 18.2 Hz pacing predicts); no panics or errors in `bochsout.txt` |
