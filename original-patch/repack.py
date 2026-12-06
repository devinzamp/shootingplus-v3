#!/usr/bin/env python3
"""Repack ShootingPlus V3 original + Geek support (Patch 1, plist only).

Takes the ORIGINAL Shotingv3.ipa (com.soft.TestOne v3.1.389) and produces
a modified IPA that is byte-identical except for ONE Info.plist key:
    UIApplicationSupportsIndirectInputEvents = true
This is the plist key the GeekGamer app has and the original ShootingPlus
does not (REA analysis: Geek has 0 GCKeyboard/GCMouse; its mouse/keyboard
works because the hardware presents as BLE HID in Direct Play and iOS
delivers indirect pointer/keyboard events when this key is set).

Everything else is untouched: binary TestOne, Assets.car, storyboards,
nibs, frameworks, all other 43 plist keys, MinimumOSVersion stays 11.0
(low MinOS does not block iOS 27; Geek itself runs on iOS 27 with MinOS 13).

Repack rules (ESign lessons from Ultima Zona v2.2):
  - Payload/TestOne.app/ at the top of the zip (a valid IPA needs it).
  - Info.plist in XML, as the 3rd entry (Payload/, Payload/TestOne.app/,
    Payload/TestOne.app/Info.plist), so ESign can find it.
  - ZIP_STORED (same as the original), all other entries in original order,
    with original timestamps / attributes preserved.

Usage:
  python3 repack.py --input Shotingv3.ipa --output Shotingv3-original-geek.ipa \
      [--expected-sha256 492b0cd3dfd88bc3a74f09682d4dcf4c7fd38bf899d52018346b85c5c24b30cf]
"""
import argparse, hashlib, plistlib, sys, zipfile

PLIST_PATH = "Payload/TestOne.app/Info.plist"
KEY = "UIApplicationSupportsIndirectInputEvents"

def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--input", required=True)
    ap.add_argument("--output", required=True)
    ap.add_argument("--expected-sha256", default=None)
    args = ap.parse_args()

    if args.expected_sha256:
        got = sha256_file(args.input)
        if got.lower() != args.expected_sha256.lower():
            print(f"ERRO: SHA-256 da IPA original nao confere: {got} != {args.expected_sha256}", file=sys.stderr)
            return 2
        print(f"SHA-256 original OK: {got}")

    with zipfile.ZipFile(args.input) as zin:
        infos = zin.infolist()
        names = [i.filename for i in infos]
        if PLIST_PATH not in names:
            print(f"ERRO: {PLIST_PATH} nao encontrado na IPA", file=sys.stderr)
            return 2
        plist_data = zin.read(PLIST_PATH)
        d = plistlib.loads(plist_data)
        n_before = len(d)
        if KEY in d:
            print(f"AVISO: {KEY} ja existia com valor {d[KEY]!r}; mantendo True")
        d[KEY] = True
        assert d["MinimumOSVersion"] == "11.0", d.get("MinimumOSVersion")
        assert len(d) == n_before + (0 if KEY in plistlib.loads(plist_data) else 1)
        new_plist = plistlib.dumps(d, fmt=plistlib.FMT_XML, sort_keys=True)
        print(f"Info.plist: {n_before} -> {len(d)} chaves; {KEY}=True; MinOS={d['MinimumOSVersion']}")
        contents = {i.filename: zin.read(i.filename) for i in infos}

    # Ordered entries: dirs, Info.plist first, then everything else in original order.
    first = ["Payload/", "Payload/TestOne.app/", PLIST_PATH]
    ordered = [n for n in first if n in names]
    ordered += [n for n in names if n not in first]
    by_name = {i.filename: i for i in infos}

    with zipfile.ZipFile(args.output, "w", compression=zipfile.ZIP_STORED) as zout:
        for name in ordered:
            info = by_name[name]
            data = new_plist if name == PLIST_PATH else contents[name]
            # Preserve original ZipInfo (timestamp, attrs); only size changes for plist.
            zout.writestr(info, data)
    print(f"Repack OK: {args.output}  SHA-256={sha256_file(args.output)}")
    return 0

if __name__ == "__main__":
    sys.exit(main())
