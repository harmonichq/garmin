#!/usr/bin/env python3
"""Reads the watch's own logs over USB, for the Mic test's restarts (issue 430).

    spikes/mic-test/watchlogs.py <folder>         Copy GARMIN/APPS/LOGS and GARMIN/Debug from the watch into <folder>.
    spikes/mic-test/watchlogs.py <folder> --arm   Also make GARMIN/APPS/LOGS/MIC-TEST.TXT, which the watch then fills
                                                  with what the Mic test prints.

Changes nothing on the watch but that one log file. Same needs as tools/sideload.py: libmtp, the watch settled
on the cable, OpenMTP closed. The logs can name what he has on the watch: keep them out of the repository.
"""
import ctypes
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
import sideload as s

LOG = "MIC-TEST.TXT"
LARGEST = 4_000_000


def tree(lib, device, parent, storage, into, depth=0):
    for item, _, name, is_folder in s.children(lib, device, parent, storage):
        if is_folder:
            if depth < 3:
                tree(lib, device, item, storage, into / name, depth + 1)
            continue
        into.mkdir(parents=True, exist_ok=True)
        got = lib.LIBMTP_Get_File_To_File(device, item, str(into / name).encode(), None, None)
        print(("read " if got == 0 else "COULD NOT READ ") + str(into / name))


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    out, arm = Path(sys.argv[1]), "--arm" in sys.argv
    lib = s.libmtp()
    lib.LIBMTP_Get_File_To_File.argtypes = [ctypes.c_void_p, ctypes.c_uint32, ctypes.c_char_p, ctypes.c_void_p, ctypes.c_void_p]
    watches = [raw for raw in s.on_the_cable(lib) if raw.entry.vendor_id == s.GARMIN]
    if len(watches) != 1:
        s.die(f"{len(watches)} Garmin devices on the cable; plug in the one watch and give it ten seconds.")
    device = lib.LIBMTP_Open_Raw_Device_Uncached(ctypes.byref(watches[0]))
    if not device:
        s.die("could not open the watch. Quit OpenMTP, replug it and try again.")
    try:
        garmin, storage = s.folder(lib, device, s.ROOT_FOLDER, "GARMIN")
        apps, _ = s.folder(lib, device, garmin, "APPS", storage)
        logs, _ = s.folder(lib, device, apps, "LOGS", storage)
        tree(lib, device, logs, storage, out / "APPS-LOGS")
        for item, _, name, is_folder in s.children(lib, device, garmin, storage):
            if is_folder and name.lower() == "debug":
                tree(lib, device, item, storage, out / "Debug")
        if arm and not any(name.upper() == LOG for _, _, name, _ in s.children(lib, device, logs, storage)):
            with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False) as empty:
                empty.write("\n")
            new = s.File(parent_id=logs, storage_id=storage, filename=LOG.encode(), filesize=1, filetype=s.UNKNOWN)
            sent = lib.LIBMTP_Send_File_From_File(device, empty.name.encode(), ctypes.byref(new), None, None)
            print("made " + LOG if sent == 0 else "COULD NOT MAKE " + LOG)
    finally:
        lib.LIBMTP_Release_Device(device)


if __name__ == "__main__":
    main()
