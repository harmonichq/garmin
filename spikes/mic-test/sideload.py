#!/usr/bin/env python3
"""Copies the Mic test to the watch beside Harmonic, never over it.

    spikes/mic-test/sideload.py --prg bin/mic-test.prg

tools/sideload.py names whatever it copies harmonic.prg and deletes the harmonic.prg already
there. This is the same tool under the name mic-test.prg. Its last line still says Harmonic.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
import sideload

sideload.NAME = "mic-test.prg"
if "--prg" not in sys.argv and "--check" not in sys.argv:
    sys.exit("pass --prg <the Mic test build>")
sideload.main()
