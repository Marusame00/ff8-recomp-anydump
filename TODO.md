# FF8 Recomp fork — TODO

## Requested by Marusame00

- [ ] **Delete & rebuild from the launcher UI.** The launcher has no way to wipe
      the generated tree and rebuild from scratch; today that means deleting
      `generated/` and `build-*/` by hand and re-running the CLI. People will
      want a button. Needs `recomp-ui` forked as well, since the wizard lives in
      `recomp-ui/src/common/backends/imgui/launcher_imgui.cpp`.

## Open bugs (playtest 2026-11-29)

- [x] **Draw crash — resolved by using the canonical dump.** With the Internet
      Archive canonical rip, Draw does not crash. With a different rip of the
      same game it crashed at `0x800DB6AC` (invalid primary opcode `0x15`),
      `ra=0x800DB598`. Generated shards and dispatch table are byte-identical
      between both rips, so the difference is the disc data the runtime reads
      for overlays, not the recompiled code. Launcher now shows an amber
      "Disc verified (warnings)" badge plus a "Disc is not the canonical dump"
      notice for non-canonical rips, and still allows play.
- [ ] **Overworld lag.** Overlay at `0x800D0000` is not registered with the
      loader; likely the same root cause as the Draw fault.
- [ ] **High-pitched / wrong sound effects at times.**
- [ ] **~100 ms audio latency.** `[audio] buffer_ms` lowered 180 -> 60 in
      `game.toml`; needs re-testing to confirm it helped.

## Notes

- CHD cannot be used for `generate`: `verify_disc_path` reports the libchdr
  reader is not built for this kit. Runtime `iso_reader.cpp` can read CHD.
- Canonical disc set: `I:\roms\psx\FF8 Internet Archive cue extract`.
