#!/usr/bin/env bash
# Thin wrapper around the shared psxrecomp setup-host packager.
# Autofilled by tools/new_project_layout/setup_project.{sh,ps1}.
#
# Usage:
#   scripts/package_setup_release.sh <build-dir> <artifact-tag> [recompiler-build-dir]
#
# Writes: dist/final-fantasy-viii-<VERSION>-<artifact-tag>.zip
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="${1:-}"
ARTIFACT_TAG="${2:-}"
RECOMPILER_BUILD="${3:-build-recompiler}"

if [[ -z "${BUILD_DIR}" || -z "${ARTIFACT_TAG}" ]]; then
  echo "usage: $0 <build-dir> <artifact-tag> [recompiler-build-dir]" >&2
  exit 2
fi

# The packager's --version-env only exports into that child process, so this
# script reads VERSION itself for the archive name and the Quiver rename.
RELEASE_VERSION="$(tr -d '[:space:]' < "${ROOT}/VERSION")"
if [[ -z "${RELEASE_VERSION}" ]]; then
  echo "error: ${ROOT}/VERSION is empty" >&2
  exit 2
fi

# mods/ is staged by the framework packager by default (catalog next to the
# exe, plus the source catalog for the setup-host rebuild) -- no flag needed.
# --project-dir src ships game-owned trusted-plugin sources; CMakeLists.txt
# references them unconditionally, so the rebuild cannot configure without it.
# copy_proj skips a path that does not exist, so it is inert for titles with
# no src/.
PACKAGER="${ROOT}/psxrecomp/tools/package_setup_host.sh"
if [[ ! -f "${PACKAGER}" ]]; then
  echo "error: missing ${PACKAGER} (psxrecomp submodule)" >&2
  exit 1
fi
chmod +x "${PACKAGER}" 2>/dev/null || true

EXTRA_PROJECT=()
if [[ -f "${ROOT}/catalog_identity.json" ]]; then
  EXTRA_PROJECT+=(--project-file catalog_identity.json)
fi
if [[ -f "${ROOT}/framework_pins.txt" ]]; then
  EXTRA_PROJECT+=(--project-file framework_pins.txt)
fi
# Optional in-game options defaults (titles that POST_BUILD-copy this file).
if [[ -f "${ROOT}/game_options.toml" ]]; then
  EXTRA_PROJECT+=(--project-file game_options.toml)
fi
# Game-owned C that CMakeLists.txt compiles into the runtime — mod activation
# plugins live here (CODEGEN_SETUP_SOURCES "src/<game>_mods.c"). Leaving this
# out ships a CMakeLists that references a file the zip does not contain, so
# the build dies at configure with "Cannot find source file".
if [[ -d "${ROOT}/src" ]]; then
  EXTRA_PROJECT+=(--project-dir src)
fi
# Preloaded mod packages (mods/preloaded/packages/<id>). The activation plugin
# above is compiled in, but selects itself through these marker files; without
# them the mod is built and never enabled.
if [[ -d "${ROOT}/mods" ]]; then
  EXTRA_PROJECT+=(--project-dir mods)
fi
# Desktop/app icon sources. CMakeLists.txt passes APP_ICON
# "${CMAKE_CURRENT_SOURCE_DIR}/assets/psxrecomp.ico" unguarded, so a zip
# without assets/ cannot configure. runtime.cmake also stages the sibling
# psxrecomp.png from this directory as the SDL window icon, so the rebuilt exe
# would otherwise come out unbranded even if configure had survived.
if [[ -d "${ROOT}/assets" ]]; then
  EXTRA_PROJECT+=(--project-dir assets)
fi
if [[ -d "${ROOT}/launcher_assets" ]] && find "${ROOT}/launcher_assets" -type f -print -quit | grep -q .; then
  EXTRA_PROJECT+=(--project-dir launcher_assets)
fi
# Generated symbol headers. Game-owned C in src/ includes these by relative
# path ("../psx_symbols.h"), so they are compile inputs of the shipped tree even
# though nothing in CMakeLists.txt names them.
for _sym in psx_symbols.h psx_symbols_overlays.h; do
  if [[ -f "${ROOT}/${_sym}" ]]; then
    EXTRA_PROJECT+=(--project-file "${_sym}")
  fi
done

cd "${ROOT}"
bash "${PACKAGER}" \
  --root "${ROOT}" \
  --build-dir "${BUILD_DIR}" \
  --artifact "${ARTIFACT_TAG}" \
  --zip-prefix final-fantasy-viii \
  --exe-name Final_Fantasy_VIII_Recompiled \
  --display-name "Final Fantasy VIII Recompiled" \
  --recompiler-build "${RECOMPILER_BUILD}" \
  --version-env RELEASE_VERSION \
  --runtime-dir mods \
  --disc-hint "Final Fantasy VIII (USA) (Disc 1).cue" \
  --bios-hint "your own SCPH-1001 (USA) BIOS dump (524288 bytes; SHA-256 71af94d1e47a68c11e8fdb9f8368040601514a42a5a399cda48c7d3bff1e99d3)" \
  --project-file disc_identity.json \
  --project-file CMakeLists.txt \
  --project-file project-manifest.toml \
  --project-file game.toml \
  --project-file VERSION \
  --project-file codegen_setup.c \
  --project-file codegen_setup.h \
  --project-file scripts/psxrecomp_cli_fuzzy.py \
  --project-file README.md \
  --project-file LICENSE \
  --project-file THIRD_PARTY_NOTICES.md \
  --project-dir seeds \
  "${EXTRA_PROJECT[@]}"

# Quiver (and any overlay installer) copies a new kit over the old folder
# without deleting files the new kit no longer ships. Leftover test_*.c/.py
# files then trip runtime/check_test_registration.cmake, which globs the disk
# and refuses to configure: "emitters cmake configure failed". The guard
# tolerates an entry for a file it does not ship, so excuse the known stale
# names in the staged copy. Inert on a clean extract.
STAGED_CHECK="${ROOT}/dist/stage-setup-${ARTIFACT_TAG}/psxrecomp/runtime/check_test_registration.cmake"
if [[ -f "${STAGED_CHECK}" ]]; then
  python3 - "${STAGED_CHECK}" <<'PY'
import sys
path = sys.argv[1]
stale = [
    "test_controller_policy_switch.c",
    "test_fps_readout.c",
    "test_savestate_admission.c",
    "test_codegen_cli_native_toolchain.py",
    "test_mdec_busy_output_drain.py",
    "test_mingw_reproducible_link.py",
    "test_runtime_config_packaging_guards.py",
    "test_savestate_capture_boundary_guards.py",
    "test_setup_package_archive_platform_copy.py",
    "test_setup_package_bios_hint.py",
    "test_setup_package_platform_copy.py",
    "test_windows_rc_compiler_arg.py",
    "test_compile_overlays_additive.py",
]
text = open(path, encoding="utf-8").read()
marker = "set(PSXRECOMP_TESTS_NOT_REGISTERED"
if marker not in text:
    sys.exit(0)
add = "".join(
    '    "%s|leftover from an earlier kit; overlay installers do not delete it"\n' % n
    for n in stale
    if '"%s|' % n not in text
)
if add:
    text = text.replace(marker, marker + "\n" + add.rstrip("\n"), 1)
    open(path, "w", encoding="utf-8", newline="\n").write(text)
    print("Excused %d stale test file(s) for overlay installs" % add.count("|"))
PY
  # The packager zipped the stage before the patch above, so rebuild the
  # archive from the patched stage. Same bytes otherwise.
  (
    cd "${ROOT}/dist/stage-setup-${ARTIFACT_TAG}"
    rm -f "../final-fantasy-viii-${RELEASE_VERSION}-${ARTIFACT_TAG}.zip"
    zip -r -q "../final-fantasy-viii-${RELEASE_VERSION}-${ARTIFACT_TAG}.zip" .
  )
fi

# Quiver's platform matcher only recognises win64 / win32 / win-x64 / win-x86
# tokens, but the packager's README case needs the windows-* artifact tag, so
# the archive is renamed after it is written. Same bytes, matcher-friendly name.
ZIP_SRC="${ROOT}/dist/final-fantasy-viii-${RELEASE_VERSION}-${ARTIFACT_TAG}.zip"
ZIP_DST="${ROOT}/dist/final-fantasy-viii-${RELEASE_VERSION}-win64.zip"
if [[ -f "${ZIP_SRC}" && "${ZIP_SRC}" != "${ZIP_DST}" ]]; then
  mv -f "${ZIP_SRC}" "${ZIP_DST}"
  echo "Renamed for Quiver asset matching: $(basename "${ZIP_DST}")"
fi
