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
- [x] **Overworld lag / battle slowdown — root cause found and fixed in the
      packager.** The game ran almost entirely in the dirty-RAM interpreter,
      not the recompiled native code. From `psx_last_run_report.json` after a
      32,696-frame session: `interpreter/insns_run = 1,932,325,354` against only
      `native_handoffs = 78,501`, with `text_guard/native_blocked = 51,524,532`
      and `text_guard/diverged_pages = 37`. Mechanism: overlays load into the
      text region, those pages diverge from the disc image, and
      `dirty_ram_text_native_ok()` (`memory.c:816`) returns 0 for every dispatch
      into them, so each one falls back to the interpreter. `cache/` was empty
      because the released kit shipped no `overlay_toolchain/`, so the runtime's
      `tk_present` gate stayed false and autocompile was never configured.
      `psxrecomp/tools/package_setup_host.sh` now stages the toolchain (minus the
      build machine's `compiler.txt`). See HANDOVER section 12.
      Re-tested on the fixed kit (playtest 2026-11-30): the cache fills and
      overlays do go native, but the first entry into each new overlay is still
      slow, and it clears for good after a battle reloads the field overlay.
      Cause: the guest runs an overlay in the interpreter until its DLL is
      published, and the compile is the window. Measured on this machine with
      the bundled clang, FF8's 10.6 MB region C: 46 s at `-O2`, 1.8 s at `-O0`.
      `compile_overlays.py` now compiles shards at or above
      `LARGE_SHARD_O0_BYTES` (2 MB) at `-O0` unless the caller asks otherwise.
      Still to do: re-test overworld and battle with the `-O0` shards.
- [ ] **Crunchy audio in battles with several enemies, worse with more.**
      Same class as the lag: more enemies means more interpreted overlay code
      and longer frames, and `[audio] buffer_ms = 60` leaves too little slack,
      so the SPU underruns. Expected to improve once the `-O0` shards land;
      if it survives that, raise `buffer_ms` before touching the mixer.
- [ ] **Draw crashed rendering the "????" battle window — non-canonical dump
      only.** With no magic in stock, Draw opens a window of `????` entries and
      the process died while rendering it, before any draw resolved. On the
      canonical dump Draw works. Same class as the `0x800DB6AC` fault: avoided
      by the canonical set, root cause not fixed.
- [ ] **High-pitched / wrong sound effects at times.**
- [ ] **~100 ms audio latency.** `[audio] buffer_ms` lowered 180 -> 60 in
      `game.toml`; needs re-testing to confirm it helped.

## Notes

- CHD cannot be used for `generate`: `verify_disc_path` reports the libchdr
  reader is not built for this kit. Runtime `iso_reader.cpp` can read CHD.
- Canonical disc set: `I:\roms\psx\FF8 Internet Archive cue extract`.
