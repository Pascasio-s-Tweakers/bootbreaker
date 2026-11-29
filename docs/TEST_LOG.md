# BootBreaker Test Log

<!-- Owner: Eusef · Reviewer: Yuan.
     One row per emulator run. Objective 6: a 5-minute session with no crash
     on QEMU and on one other emulator (Bochs or VirtualBox). -->

| Date | Commit | Emulator + version | What was tested | Duration | Result | Notes |
|---|---|---|---|---|---|---|
| 2026-11-28 | `d9886ec` | QEMU 11.1.3 (SeaBIOS 1.17.0) | `test_print` | < 1 min | Pass | `print_str ok`, 0, 1234, 65535 on their own lines; X at row 10, col 20 |
| 2026-11-28 | `d9886ec` | QEMU 11.1.3 (SeaBIOS 1.17.0) | `test_input` | < 1 min | Pass | 18 ticks elapsed; idle dots while polling; LEFT 75, RIGHT 77, ESC 1 |
| 2026-11-29 | `ddbca10` | QEMU 11.1.3 (SeaBIOS 1.17.0) | `test_graphics` | < 1 min | Pass | Blue screen, 4 white corners, 16-colour strip, "edges ok", square animates |
