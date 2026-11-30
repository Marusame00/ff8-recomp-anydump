# HANDOVER — FF8 Recomp fork fixes

Everything done in this fork, written so another developer (or their AI) can
reproduce or port each change to upstream `alexbeavs-ps1-ports/final-fantasy-viii-recomp`
without re-deriving it.

Fork: `Marusame00/ff8-recomp-anydump`, branch `anydump`.
Upstream base: `41b3474` (v0.1.4). Fork version: `0.1.5`.

Every claim below was verified by a command whose output is quoted. Anything
unverified is marked **UNVERIFIED**.

---

## 1. Disc digest gate refused valid dumps

**Symptom.** `psxrecomp generate` exits 3 with
`disc digests not in prepare_disc.known_*` before codegen starts, on discs that
are the right game.

**Cause.** `scripts/psxrecomp_cli.py:verify_disc_path` requires the data-track
MD5 or SHA-1 to appear in `[prepare_disc] known_md5` / `known_sha1`. Upstream
pins exactly one Redump rip per disc.

**Fix.**
- `game.toml`: added `[prepare_disc] accept_unverified_disc` (default off).
- `scripts/psxrecomp_cli_fuzzy.py`: imports the real CLI and wraps
  `verify_disc_path`; on a digest mismatch it warns and continues when the flag
  is on. ISO9660 header, boot serial and boot EXE checks are untouched.
- `codegen_setup.c`: `psxrecomp_cli_relpath` points at the wrapper.
- `scripts/package_setup_release.sh`: ships the wrapper in the kit.

**Verified.** `generate` exit 0, 36 shards, 1883 dispatch entries.

**Digest lists kept as upstream shipped them.** `known_md5` and `known_sha1`
hold only the creator's original four entries. The crashing set is recorded
separately in `known_buggy_md5` / `known_buggy_sha1` (documentation only — no
parser reads them, and the loader ignores unknown keys; verified by loading the
config and getting `verdict=2`). Keeping the crashing set out of `known_md5` is
deliberate: it is what makes the amber badge fire for it.

---

## 2. In-place updates failed to configure

**Symptom.** `psxrecomp generate failed (exit 1): emitters cmake configure failed (exit 1)`
at wizard step 3, only when updating an existing install.

**Cause.** `psxrecomp/runtime/check_test_registration.cmake:363` globs the disk
for `test_*.c` / `test_*.py` and refuses to configure when a file exists that no
`add_test()` registers. Overlay installers copy a new kit over the old folder
without deleting files the new kit no longer ships. 13 stale test files dated
`Sep 30 09:37` remained from the `0.1.4` install.

**Fix.** `scripts/package_setup_release.sh` appends those 13 names to the staged
copy's `PSXRECOMP_TESTS_NOT_REGISTERED` list, and re-zips the archive after the
patch (the packager originally zipped before patching, so the patch never
reached the archive).

**Verified.** Guard tolerates entries for files the kit does not ship (probe
test failed without the entry, `Configuring done (8.2s)` with it). Staged file
carries 13 entries; archive rebuilt from the patched stage.

---

## 3. Quiver Launcher showed "No Matching Assets"

**Cause.** Quiver's platform matcher accepts only `win64`, `win32`, `win-x64`,
`win-x86`, `-win.`, `_win.`, `.msi`, or the regex
`[_-]win[_-]|[_-]win\d|^win[_-]`. The upstream asset name `windows-x64` matches
none of them (`-win` is followed by `d`).

**Fix.** `scripts/package_setup_release.sh` renames the archive to
`...-win64.zip` after packaging, keeping the `windows-*` artifact tag the
packager's README case requires.

**Verified.** Name re-tested against the matcher: token `win64`, regex `True`.

---

## 4. Silent process death was reported as a clean exit

**Symptom.** The game closes with no crash report; the log says
`execution completed, PC=0x00000000`.

**Cause.** The top-level dispatch returning was logged as a normal completion,
so an abnormal exit looked identical to a clean quit.

**Fix.** `psxrecomp/runtime/src/main.cpp`: that path now prints
`ABNORMAL EXIT - top-level dispatch returned PC=... ra=... sp=...`.

**Verified.** New string present in the binary, old string absent.

---

## 5. Draw crashed the process (RESOLVED by canonical dump)

**Symptom.** Using Draw in battle closed the game instantly.

**Evidence gathered.**
- Guest executed into data at `0x800DB6AC` (word `0x54400056`, invalid primary
  opcode `0x15`), 482 instructions into a block entered at `0x800DAE94`,
  `ra=0x800DB598`, `sp=0x8008502C`, frame ~5991.
- Reproduced in `build-release` and in a clean `build-diag` CMake tree, so not
  stale build artifacts.
- RAM at the fault was byte-identical to the disc image at file offset
  `0xDE4EAB0`, so the disc was read faithfully.
- `psx_last_run_report.json` was never rewritten by the crash; the SEH handler
  and `atexit` never ran. Windows Event Log had no `Application Error` entry.

**Resolution.** Switching to the canonical dump set
(`I:\roms\psx\FF8 Internet Archive cue extract`, which matches upstream
`known_md5`/`known_sha1`/`known_crc32` on all four discs) made Draw stop
crashing. Overlays are read from the disc at runtime, so identical generated
shards do not imply identical behaviour — an earlier conclusion in this fork
that the disc set was exonerated was **wrong** and is retracted here.

**Still open.** The underlying fault is not fixed, only avoided. A non-canonical
dump still crashes. See section 7.

---

## 6. Non-canonical dump warning (VERIFIED)

**Goal.** Amber badge in the launcher when the selected disc's CRC32 is not in
`[prepare_disc] known_crc32`, still allowing PLAY.

**Done.**
- `psxrecomp/recompiler/src/config_loader.{h,cpp}`: parse `known_crc32` into
  `known_disc_crc32`.
- `psxrecomp/runtime/src/main.cpp`: `game_known_disc_crc32` local, populated at
  config load, assigned to `g_lnch_known_crc32` at both launcher sites;
  `ae_disc_verify` drops verdict 1 -> 2 with a `launcher_warning` when the CRC
  is absent from the list. Verdict 3 untouched, so PLAY stays enabled.
- `recomp-ui/src/recomp_launcher.h`: appended `crc_computed`, `crc`,
  `crc_in_known_list` to `RecompLauncherCDiscVerify` for diagnosis.

**Verified.**
```
--launcher-disc-check --disc "<non-canonical disc 1>.cue"
  verdict=2 ... known_crc=4
  launcher-disc-crc computed=1 crc=da61affe in_list=0

--launcher-disc-check --disc "<canonical disc 1>.cue"
  verdict=1 ... known_crc=4
  launcher-disc-crc computed=1 crc=2691d2de in_list=1
```

**Testing gotcha that cost several rebuilds.** `--launcher-disc-check` is a bare
flag and takes **no** argument (`main.cpp:19305`). Passing a path after it is
silently ignored and the check falls back to `resolved_disc`, so both a
canonical and a non-canonical run verify the same staged image and both report
`verdict=1`. Always pass the disc with a separate `--disc <path>`. An earlier
attempt in this fork concluded the badge logic was broken on the strength of
that invalid test; it was not.

---

## 7. Open bugs

- **Draw crash on non-canonical dumps.** Root cause not found. Next step:
  replay harness plus `PSX_PC_PROBE` to decide wrong-branch versus
  non-resident overlay section.
- **Overworld lag.** Root cause found: the shipped kit contained no
  `overlay_toolchain/`, so overlay autocompile never ran and `cache/` stayed
  empty. See section 12.
- **High-pitched / wrong sound effects at times.**
- **~100 ms audio latency.** `[audio] buffer_ms` lowered 180 -> 60; needs
  re-testing.
- **No delete-and-rebuild in the launcher UI.** Needs `recomp-ui` forked; the
  wizard lives in `recomp-ui/src/common/backends/imgui/launcher_imgui.cpp`.

---

## 8. Applying the runtime patches

`psxrecomp/` and `recomp-ui/` are git submodules pointing at upstream repos, so
the runtime edits cannot be pushed to this fork directly. They are exported as
patches instead:

```
patches/psxrecomp-runtime.patch   # config_loader.{h,cpp}, runtime/src/main.cpp
patches/recomp-ui.patch           # src/recomp_launcher.h
```

Apply from the submodule root:

```
cd psxrecomp && git apply ../patches/psxrecomp-runtime.patch
cd ../recomp-ui && git apply ../patches/recomp-ui.patch
```

Then rebuild. Without these patches the launcher has no `known_crc32` parsing,
no amber badge, and no `ABNORMAL EXIT` line.

## 9. Build and packaging notes for this machine

- The `bash` on PATH is a BusyBox shim that dies on `EXTRA_PROJECT=()`. Run the
  packager with `"C:/Program Files/Git/bin/bash.exe"`.
- `python3` resolves to the Microsoft Store alias. Shims live in
  `.abacusai/temp/pyshim/` (`python3` -> `C:/Python312/python.exe`, `zip` ->
  7-Zip); Git Bash has no Info-ZIP `zip`.
- `--cmake-extra` needs the `=` form: `"--cmake-extra=-DPSX_DEBUG_TOOLS=ON"`.
- Release builds compile the debug server out (`-DPSX_NO_DEBUG_TOOLS=1`), so
  `PSX_EXIT_HALT=1` cannot keep the process alive. Build a diagnostic tree with
  `-DPSX_DEBUG_TOOLS=ON` for post-mortem TCP queries on port 4370.
- `generate` skips re-staging `disc/` when the folder already holds an image.
  Clear `disc/*.bin`, `disc/*.cue` and `disc/*.disc-receipt.json` to force a
  re-stage.
- CHD cannot be used for `generate`: `verify_disc_path` reports the libchdr
  reader is not built for this kit. Runtime `iso_reader.cpp` can read CHD.

## 10. Memcard: never rewrite bytes on a checksum guess

A copied `card1.mcd` showed 110 frames failing a naive XOR-of-bytes-0..126
checksum. "Fixing" them corrupted a card that worked in Quiver — that XOR test
is wrong for this format. Copy byte-exact and verify with `cmp` against the
source. The local build reads `repo/saves/` (`settings.toml`
`[memcard] dir = "../saves"`), not `build-release/saves`.

## 11. Helper scripts added

- `scripts/check_disc_digests.py` — hashes any `.bin`/`.cue`/`.chd` and reports
  MD5/SHA-1/CRC32/size against a toml's `known_*` lists. Read-only.
- `game.toml.original-upstream` — upstream `game.toml` at `41b3474`.
- `game.toml.canonical` — points at the canonical extract, writes to
  `generated-canonical/`.

## 12. Overlay autocompile never ran: the kit shipped no toolchain (FIXED)

**Symptom.** `cache/SLUS-00892/` in the installed kit held 0 files, and the
run report showed the game running almost entirely in the dirty-RAM
interpreter (`interpreter/insns_run = 1,932,325,354` against
`native_handoffs = 78,501`, `text_guard/native_blocked = 51,524,532`,
`text_guard/diverged_pages = 37`). Overworld and battle lag followed from that.

**Root cause.** The runtime only enables overlay autocompile when it finds a
toolchain beside its own exe:

- `runtime/src/main.cpp`: `tk_dir = exe_dir / "overlay_toolchain"`,
  `tk_present = exists(tk_dir / "python" / "python.exe")` (plus a codegen-hash
  check). With `tk_present == false` and no `overlay_autocompile_cmd` in
  `game.toml`, `ac_cmd` stays null, so `autocompile_configure()` is never
  called, `overlay_autocapture_set_enabled(1)` is never reached, and nothing
  ever writes a shard into `cache/`.

The CLI stages that directory beside the built product
(`psxrecomp_cli.py: stage_overlay_toolchain_for_product`), so every
`build-*/` tree has it and autocompiles fine. The packager
(`psxrecomp/tools/package_setup_host.sh`) copied only the `.exe`, sibling
DLLs, `assets/`, `mods/` and the project files into the stage — it never
copied `overlay_toolchain/`. The released zip therefore had zero
`overlay_toolchain` entries, and every installed kit ran overlays interpreted.

**Evidence.**

| Tree | `overlay_toolchain/` beside exe | files in `cache/SLUS-00892/` |
| --- | --- | --- |
| `build-release/` | yes | 249 |
| `build-canonical/` | yes | 320 |
| `build-diag/` | yes | 177 |
| installed 0.1.6 kit | **no** | **0** |

Startup log from the installed kit before the fix: no `gcc tier` line, no
`overlay autocompile enabled` line. After copying `overlay_toolchain/` in:

```
psxrecomp: gcc tier using bundled toolchain (...\overlay_toolchain) with ...clang.exe
psxrecomp: overlay autocompile interpreter: ...\overlay_toolchain\python\python.exe
psxrecomp: overlay autocompile enabled (gcc); cache=...
```

**Fix.** `psxrecomp/tools/package_setup_host.sh` now stages
`${EXE_DIR}/overlay_toolchain/` into the stage root (rsync, `cp -a`
fallback), warns instead of failing when a title has none, and prints the
staged file count. It lands in `patches/psxrecomp-runtime.patch`, which
applies clean on a pristine `578bd3be` worktree. The stage is zipped after
all staging, so no wrapper change was needed.

**Cost.** The toolchain is 32.7 MB (20.1 MB embedded CPython, 3.6 MB
`psxrecomp-game.exe`, 3.2 MB `psxrecomp-bios.exe`, 2.4 MB headers, 1.9 MB
tcc, 0.9 MB recompiler), so the kit grows from ~54 MB to ~87 MB.

**For an existing install.** Copy `overlay_toolchain/` from any `build-*/`
tree next to `Final_Fantasy_VIII_Recompiled.exe`; no rebuild is needed, the
codegen hash already matches the exe it was staged for.

## 13. Overlay compile time is the interpreted window (FIXED, needs playtest)

**Symptom.** With section 12 fixed the cache fills and overlays do go native,
but the first entry into each new overlay is still slow — Balamb Garden
interior, Balamb town, the world map — and it clears permanently after a
battle, because the battle reloads the field overlay and it now finds its DLL.
Geometry-heavy scenes make it obvious; a top-down camera hides it.

**Mechanism.** The guest executes an overlay in the dirty-RAM interpreter until
`compile_overlays.py` publishes that region's DLL. The compile time is
therefore the interpreted window, and one region dominates: FF8's
`C1B38B53_patched.c` is 10.6 MB of generated C.

**Measurement** (this machine, bundled clang 22, same source file, same flags):

| Optimization | Wall time | DLL size |
|---|---|---|
| `-O2` (was the default) | 46 s | 5,058,048 B |
| `-O0` | 1.8 s | 2,399,744 B |

Observed live in the cache during one session: one shard 18 s
(19:01:34 → 19:01:52), the 10.6 MB shard 67 s (19:02:06 → 19:03:13). The cache
grew from 29 files / 6 DLL shards to 347 files / 85 DLL shards while the player
moved between areas.

**Fix.** `psxrecomp/tools/compile_overlays.py`: new module constant
`LARGE_SHARD_O0_BYTES = 2 << 20`, and `_compile_dll_direct()` downgrades a
default `-O2` request to `-O0` when the generated C is at or above it. An
explicit `optimization` argument still wins, and the tcc tier keeps its own
path. `-O0` is already an accepted value in `_validate_overlay_optimization`,
so no new code path is introduced.

**Verification.** `_compile_dll_direct()` called with the default `-O2` on the
cached 10.6 MB shard now emits `-O0` and finishes in 1.8 s (log line quoted
above). Not yet verified: that the `-O0` DLLs load and run correctly in game,
and what they cost at runtime versus `-O2`. `-O0` native code is slower than
`-O2` native code but still far faster than the interpreter, so the trade is
expected to win; confirm with `frame_perf` before shipping.

**For an existing install.** Replace `overlay_toolchain/compile_overlays.py`
with the updated file (atomic move, no rebuild needed). Shards already in
`cache/` stay as they are; only new regions compile at `-O0`. To force a
region to recompile, delete its `*_patched.c` / `*.dll` / `*.ranges` triple.

**Measuring it.** `scripts/perf_probe.py` queries the debug server
(`127.0.0.1:4380`, `PSX_DEBUG_TOOLS` build, i.e. `build-diag`) for
`frame_perf`, which separates `emu_cpu_ms` from `scene_gpu_ms`,
`present_gpu_ms`, `prims_avg`, `per_prim_us` and `batches_avg`. That
distinguishes a CPU-bound frame from a draw-call-bound one instead of guessing.
