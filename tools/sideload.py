#!/usr/bin/env python3
"""Builds the watch app for the watch and copies it into the watch's GARMIN/APPS over USB.

    HARMONIC_KEY=<developer key> tools/sideload.py   Build this checkout's release app and copy it.
    tools/sideload.py --prg bin/harmonic.prg         Copy a build made already.
    tools/sideload.py --check                        Say what is on the cable, and copy nothing.

Needs libmtp (`brew install libmtp`): macOS has no way of its own to reach the watch's files.
It opens only a Garmin device (USB vendor 091e), so a phone on the cable is never touched.
Quit OpenMTP and Android File Transfer first: one program holds the watch at a time.
libmtp prints that the watch is UNKNOWN to it; the copy works all the same. The watch takes
the file in when it is unplugged, so no old harmonic.prg is left in the folder to replace.
Connor runs this himself. Agents never install on his watch (AGENTS.md).
"""
import argparse
import ctypes
import ctypes.util
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GARMIN = 0x091E
ROOT_FOLDER = 0xFFFFFFFF  # LIBMTP_FILES_AND_FOLDERS_ROOT
ANY_STORAGE = 0
FOLDER, UNKNOWN = 0, 44  # LIBMTP_FILETYPE_FOLDER, LIBMTP_FILETYPE_UNKNOWN
NO_DEVICE = 5  # LIBMTP_ERROR_NO_DEVICE_ATTACHED
NAME = "harmonic.prg"


class Entry(ctypes.Structure):
    _fields_ = [("vendor", ctypes.c_char_p), ("vendor_id", ctypes.c_uint16),
                ("product", ctypes.c_char_p), ("product_id", ctypes.c_uint16),
                ("device_flags", ctypes.c_uint32)]


class Raw(ctypes.Structure):
    _fields_ = [("entry", Entry), ("bus_location", ctypes.c_uint32), ("devnum", ctypes.c_uint8)]


class File(ctypes.Structure):
    pass


File._fields_ = [("item_id", ctypes.c_uint32), ("parent_id", ctypes.c_uint32),
                 ("storage_id", ctypes.c_uint32), ("filename", ctypes.c_char_p),
                 ("filesize", ctypes.c_uint64), ("modificationdate", ctypes.c_long),
                 ("filetype", ctypes.c_int), ("next", ctypes.POINTER(File))]


def die(message):
    sys.exit(f"sideload: {message}")


def libmtp():
    found = ctypes.util.find_library("mtp") or next(
        (p for p in ("/opt/homebrew/lib/libmtp.dylib", "/usr/local/lib/libmtp.dylib") if os.path.exists(p)), None)
    if not found:
        die("libmtp is not installed. Run: brew install libmtp")
    lib = ctypes.CDLL(found)
    lib.LIBMTP_Detect_Raw_Devices.argtypes = [ctypes.POINTER(ctypes.POINTER(Raw)), ctypes.POINTER(ctypes.c_int)]
    lib.LIBMTP_Open_Raw_Device_Uncached.argtypes = [ctypes.POINTER(Raw)]
    lib.LIBMTP_Open_Raw_Device_Uncached.restype = ctypes.c_void_p
    lib.LIBMTP_Get_Files_And_Folders.argtypes = [ctypes.c_void_p, ctypes.c_uint32, ctypes.c_uint32]
    lib.LIBMTP_Get_Files_And_Folders.restype = ctypes.POINTER(File)
    lib.LIBMTP_Send_File_From_File.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.POINTER(File),
                                               ctypes.c_void_p, ctypes.c_void_p]
    lib.LIBMTP_Delete_Object.argtypes = [ctypes.c_void_p, ctypes.c_uint32]
    lib.LIBMTP_Dump_Errorstack.argtypes = [ctypes.c_void_p]
    lib.LIBMTP_Release_Device.argtypes = [ctypes.c_void_p]
    lib.LIBMTP_Init()
    return lib


def on_the_cable(lib):
    raws, count = ctypes.POINTER(Raw)(), ctypes.c_int(0)
    status = lib.LIBMTP_Detect_Raw_Devices(ctypes.byref(raws), ctypes.byref(count))
    if status == NO_DEVICE:
        return []
    if status != 0:
        die(f"could not look for USB devices (libmtp error {status}).")
    return [raws[i] for i in range(count.value)]


def children(lib, device, parent, storage=ANY_STORAGE):
    """The files and folders in one folder of the watch, as (id, storage, name, is a folder).

    Below the top level the watch answers only when asked by the folder's own storage."""
    found, item = [], lib.LIBMTP_Get_Files_And_Folders(device, storage, parent)
    while item:
        entry = item.contents
        found.append((entry.item_id, entry.storage_id, (entry.filename or b"").decode(errors="replace"),
                      entry.filetype == FOLDER))
        item = entry.next
    return found


def folder(lib, device, parent, name, storage=ANY_STORAGE):
    for item, storage, found, is_folder in children(lib, device, parent, storage):
        if is_folder and found.lower() == name.lower():
            return item, storage
    die(f"the watch has no {name} folder where one was expected.")


def build():
    key = os.environ.get("HARMONIC_KEY", "")
    if not os.path.isfile(key):
        die("set HARMONIC_KEY to the developer key's path, or pass --prg with a build made already.")
    sdk = Path.home().joinpath("Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg").read_text().strip()
    out = ROOT / "bin" / NAME
    out.parent.mkdir(exist_ok=True)
    told = subprocess.run([str(Path(sdk) / "bin" / "monkeyc"), "-f", str(ROOT / "monkey.jungle"), "-d", "venu445mm",
                           "-r", "-o", str(out), "-y", key], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    if told.returncode != 0 or "warning" in told.stdout.lower():
        die("the watch build failed or has warnings:\n" + told.stdout)
    return out


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--prg", type=Path, help="copy this build instead of building one")
    parser.add_argument("--check", action="store_true", help="say what is on the cable and copy nothing")
    args = parser.parse_args()

    lib = libmtp()
    cable = on_the_cable(lib)
    watches = [raw for raw in cable if raw.entry.vendor_id == GARMIN]
    if args.check:
        for raw in cable:
            kind = "the watch" if raw.entry.vendor_id == GARMIN else "left alone"
            print(f"{raw.entry.vendor_id:04x}:{raw.entry.product_id:04x} "
                  f"{(raw.entry.vendor or b'?').decode()} {(raw.entry.product or b'?').decode()} ({kind})")
        print(f"sideload: {len(watches)} Garmin device(s) on the cable.")
        return
    if len(watches) != 1:
        die(f"{len(watches)} Garmin devices on the cable; plug in the one watch. "
            "If it is plugged in, quit OpenMTP and Android File Transfer and try again.")

    prg = args.prg or build()
    if not prg.is_file():
        die(f"no such build: {prg}")

    device = lib.LIBMTP_Open_Raw_Device_Uncached(ctypes.byref(watches[0]))
    if not device:
        die("could not open the watch. Quit OpenMTP and Android File Transfer, replug it and try again.")
    try:
        garmin, storage = folder(lib, device, ROOT_FOLDER, "GARMIN")
        apps, storage = folder(lib, device, garmin, "APPS", storage)
        for item, _, found, is_folder in children(lib, device, apps, storage):
            if not is_folder and found.lower() == NAME and lib.LIBMTP_Delete_Object(device, item) != 0:
                lib.LIBMTP_Dump_Errorstack(device)
                die(f"could not replace the {NAME} on the watch. Nothing was changed.")
        new = File(parent_id=apps, storage_id=storage, filename=NAME.encode(),
                   filesize=prg.stat().st_size, filetype=UNKNOWN)
        if lib.LIBMTP_Send_File_From_File(device, str(prg).encode(), ctypes.byref(new), None, None) != 0:
            lib.LIBMTP_Dump_Errorstack(device)
            die(f"the copy failed AFTER the old {NAME} was removed, so the watch has no Harmonic now. "
                f"Run this again with --prg {prg}")
    finally:
        lib.LIBMTP_Release_Device(device)
    print(f"sideload: copied {prg} ({prg.stat().st_size} bytes) to the watch's GARMIN/APPS. "
          "Unplug the watch; Harmonic updates when it restarts its apps.")


if __name__ == "__main__":
    main()
