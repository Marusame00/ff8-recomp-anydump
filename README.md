<p align="center"><a href="https://alexbeavs-ps1-ports.github.io/psxrecomp-ports/"><img src="https://raw.githubusercontent.com/alexbeavs-ps1-ports/psxrecomp-ports/main/docs/assets/alexbeav-ps1-recomps-banner.png" alt="Alexbeav's PS1 Recomps" width="100%"></a></p>

# Final Fantasy VIII Recompiled — anydump fork

> **This is a fork.** Upstream is [alexbeavs-ps1-ports/final-fantasy-viii-recomp](https://github.com/alexbeavs-ps1-ports/final-fantasy-viii-recomp), which is where the recompilation itself comes from. This fork exists for one reason: upstream setup refuses any disc dump whose data-track digests are not the single rip the kit pins, and that stops most people before codegen even starts. Everything else is upstream's work.

You must supply your own SLUS-00892 game disc and SCPH-1001 (USA) BIOS.
The package contains no game disc, retail BIOS, generated retail game code, or saved game.

<!-- release-standard:bios -->
**BIOS:** SCPH-1001 (USA) retail BIOS, 524288 bytes, SHA-256 `71af94d1e47a68c11e8fdb9f8368040601514a42a5a399cda48c7d3bff1e99d3`. Supply your own dump; releases do not use OpenBIOS.
<!-- /release-standard:bios -->

## What this fork changes

> ### Warning: use a canonical dump
>
> Setup accepts any working dump of the USA release, but **only the canonical
> dumps are known to be safe**. On a non-canonical rip, overlay-heavy scenes —
> notably **Draw in battle** — can crash the game outright. The launcher shows
> an amber "Disc verified (warnings)" badge and a "Disc is not the canonical
> dump" notice when your disc is not one of the dumps this build was made for.
> It still lets you play; it does not refuse.
>
> The canonical set is the Internet Archive rip, whose four discs match
> `[prepare_disc] known_md5` / `known_sha1` / `known_crc32` in `game.toml`
> exactly. Verified 2026-11-29: with the canonical discs, Draw does not crash;
> with a different rip of the same game, it does.

**The disc check accepts any working dump of the USA release.** Upstream `verify_disc_path` raises `disc digests not in prepare_disc.known_*` and exits 3 unless the data track's MD5 or SHA-1 appears in `[prepare_disc] known_md5` / `known_sha1`, which lists exactly one Redump rip per disc. A different rip of the same game — same boot EXE, same sizes — was refused. This fork:

- adds `[prepare_disc] accept_unverified_disc` (default off) to `game.toml`;
- routes the setup host through `scripts/psxrecomp_cli_fuzzy.py`, which wraps `verify_disc_path` and downgrades that one refusal to a warning when the flag is on;
- appends a second widely circulated four-disc dump set's MD5/SHA-1 to `known_md5` / `known_sha1`, so those verify normally rather than taking the relaxed path.

The ISO9660 header, boot serial and boot EXE checks are untouched. A disc that is not this game is still refused. This relaxes digest matching, not identity.

**The Windows kit installs and updates through Quiver Launcher.** The asset is named `...-win64.zip` because Quiver's platform matcher only recognises `win64`, `win32`, `win-x64`, `win-x86`, `-win.`, `_win.`, `.msi`, or the regex `[_-]win[_-]|[_-]win\d|^win[_-]`. Upstream's `windows-x64` name matches none of them.

**In-place updates over an old install folder configure cleanly.** Overlay installers copy a new kit over the old folder without deleting files the new kit no longer ships. Leftover `test_*.c` / `test_*.py` files then trip `runtime/check_test_registration.cmake`, which globs the disk and refuses to configure, so setup died at step 3 with `emitters cmake configure failed`. The packager now excuses the known stale names in the staged copy.

## Status

Latest release: v0.1.5, built on upstream v0.1.4 (psxrecomp pin I 0.1.23).

- Windows x64 only. Linux x64 and macOS kits are not produced by this fork.
- **Non-canonical dumps can crash in Draw.** The relaxed disc path lets you
  play, but overlay-heavy scenes are only known-good on the canonical set.
- Verified on Windows x64 with the `cmake-clang-v1` toolchain: `generate` exit 0 (36 shards, 1,883 dispatch entries), `rebuild` exit 0, launcher reports "Disc verified" with serial `SLUS-00892`, and PLAY boots BIOS LLE `SCPH-1001` through to `game_entry` with the intro rendering.
- Not claimed: full-game completion, audio fidelity or multiplayer. Upstream's replay check compares memory, not the picture, and is not a play test.

Known issues for the current version are in its [release notes](https://github.com/Marusame00/ff8-recomp-anydump/releases/tag/v0.1.5).

## Setup

1. Extract the complete setup ZIP into a writable folder. **Use an empty folder** — see the update warning below.
2. Start `Final_Fantasy_VIII_Recompiled` (`.exe` on Windows).
3. Select your CUE file and the required BIOS in the setup wizard.
4. Run Generate & rebuild and wait for the game to start.

On Windows, the setup wizard can download the portable build tools.
Keep the CUE and all files it references together.
The BIOS must be 524288 bytes with SHA-256 `71af94d1e47a68c11e8fdb9f8368040601514a42a5a399cda48c7d3bff1e99d3`.

### Updating an existing install

If you already have an older kit, delete the app folder (or install to a new one) before extracting. Overlay installers leave stale files behind, and stale test files make CMake refuse to configure. v0.1.5 excuses the known stale names, but a clean folder is still the reliable path.

### Quiver Launcher

Set the repository for the Final Fantasy VIII entry to `Marusame00/ff8-recomp-anydump`. The release asset name and version are chosen to match Quiver's platform matcher and to outrank an installed `0.1.4`.

## About this project

The recompilation, framework and launcher are upstream's work, developed with AI assistance; Alex tests the game and makes upstream release decisions. This fork only changes the disc check, the packaging and this README, and its validation claims describe only the tests actually performed here.

## Credits and licenses

Upstream: [alexbeavs-ps1-ports/final-fantasy-viii-recomp](https://github.com/alexbeavs-ps1-ports/final-fantasy-viii-recomp).
Framework: [PSXRecomp](https://github.com/mstan/psxrecomp).
Launcher: [recomp-ui](https://github.com/mstan/recomp-ui).
Their licenses and dependency notices remain in the corresponding source directories.
This fork keeps upstream's PolyForm Noncommercial 1.0.0 license.
The original game and its trademarks belong to their respective owners.
