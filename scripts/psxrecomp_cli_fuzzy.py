#!/usr/bin/env python3
"""Drop-in replacement for psxrecomp/psxrecomp_cli.py.

The framework CLI refuses a disc whose data-track digests are not the ones
[prepare_disc] known_* lists, with exit code 3. That makes setup depend on one
exact rip of the game. This wrapper keeps every other behaviour of the CLI and
lets a kit opt out of that single check:

    [prepare_disc]
    accept_unverified_disc = true

With the flag on, a digest mismatch is logged as a warning and setup continues
with the disc the player selected. With it off (the default) the refusal is
unchanged. Nothing else about verification is relaxed: the ISO header, the
boot serial and the boot EXE are still read from the disc.
"""

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
FRAMEWORK = HERE.parent / "psxrecomp"
sys.path.insert(0, str(FRAMEWORK))

import psxrecomp_cli as cli  # noqa: E402

_original_verify = cli.verify_disc_path


def _accepts_unverified(prep):
    value = prep.get("accept_unverified_disc", False)
    if isinstance(value, str):
        return value.strip().lower() in ("1", "true", "yes", "on")
    return bool(value)


def verify_disc_path(disc, prep, *, skip_hash, progress, chd_lib=None, netplay=None):
    try:
        return _original_verify(
            disc, prep, skip_hash=skip_hash, progress=progress,
            chd_lib=chd_lib, netplay=netplay,
        )
    except cli.DiscVerifyError as exc:
        if not _accepts_unverified(prep):
            raise
        progress.log(
            f"{Path(str(disc)).name} is not the dump this kit pins ({exc}). "
            "accept_unverified_disc is on, so setup continues with it.",
            level="warning",
        )
        return {
            "path": str(disc),
            "verified": False,
            "accepted_unverified": True,
            "reason": str(exc),
            "subchannel": {"status": "not_checked"},
        }


cli.verify_disc_path = verify_disc_path

if __name__ == "__main__":
    raise SystemExit(cli.main())
