#!/usr/bin/env python3
"""
Post-processes Godot 4.7.x Android APK binary AndroidManifest.xml to fix a Godot 4.7.2
export template bug (when use_gradle_build=false) where both FileProvider and
androidx.startup.InitializationProvider receive duplicate android:authorities
("<package>.fileprovider"), causing Android 11-15 PackageInstaller to reject the APK
with "App not installed as package appears to be invalid".
"""

import os
import struct
import sys
import tempfile
import zipfile


def decode_string_pool(data: bytes, off: int):
    ctype, hlen, clen = struct.unpack_from("<HHI", data, off)
    assert ctype == 0x0001, f"Expected STRING_POOL (0x0001), got 0x{ctype:x}"
    scount, stcount, flags, sstart, ststart = struct.unpack_from("<IIIII", data, off + 8)
    is_utf8 = (flags & (1 << 8)) != 0
    offsets = struct.unpack_from(f"<{scount}I", data, off + 28)
    pool_base = off + sstart
    strings = []
    for so in offsets:
        p = pool_base + so
        if is_utf8:
            l1 = data[p]
            p += 2 if (l1 & 0x80) else 1
            l2 = data[p]
            if l2 & 0x80:
                l2 = ((l2 & 0x7F) << 8) | data[p + 1]
                p += 2
            else:
                p += 1
            s = data[p : p + l2].decode("utf-8")
        else:
            l1 = struct.unpack_from("<H", data, p)[0]
            p += 2
            if l1 & 0x8000:
                l1 = ((l1 & 0x7FFF) << 16) | struct.unpack_from("<H", data, p)[0]
                p += 2
            s = data[p : p + l1 * 2].decode("utf-16le")
        strings.append(s)
    styles_bytes = b""
    if stcount > 0 and ststart > 0:
        styles_bytes = data[off + ststart : off + clen]
    return {
        "hlen": hlen,
        "clen": clen,
        "scount": scount,
        "stcount": stcount,
        "flags": flags,
        "is_utf8": is_utf8,
        "strings": strings,
        "styles_bytes": styles_bytes,
        "style_offsets": data[off + 28 + scount * 4 : off + sstart] if stcount > 0 else b"",
    }


def encode_string_pool(sp: dict) -> bytes:
    strings = sp["strings"]
    scount = len(strings)
    stcount = sp["stcount"]
    flags = sp["flags"]
    is_utf8 = sp["is_utf8"]
    hlen = 28

    encoded_offsets = []
    blob = bytearray()
    for s in strings:
        encoded_offsets.append(len(blob))
        if is_utf8:
            u16_len = len(s.encode("utf-16le")) // 2
            u8 = s.encode("utf-8")
            u8_len = len(u8)
            if u16_len >= 0x80:
                blob.append((u16_len >> 8) | 0x80)
                blob.append(u16_len & 0xFF)
            else:
                blob.append(u16_len)
            if u8_len >= 0x80:
                blob.append((u8_len >> 8) | 0x80)
                blob.append(u8_len & 0xFF)
            else:
                blob.append(u8_len)
            blob.extend(u8)
            blob.append(0)
        else:
            u16 = s.encode("utf-16le")
            u16_len = len(u16) // 2
            if u16_len >= 0x8000:
                blob.extend(struct.pack("<HH", (u16_len >> 16) | 0x8000, u16_len & 0xFFFF))
            else:
                blob.extend(struct.pack("<H", u16_len))
            blob.extend(u16)
            blob.extend(b"\x00\x00")

    while len(blob) % 4 != 0:
        blob.append(0)

    offsets_bytes = struct.pack(f"<{scount}I", *encoded_offsets) + sp["style_offsets"]
    sstart = hlen + len(offsets_bytes)
    ststart = (sstart + len(blob)) if stcount > 0 else 0
    styles_bytes = sp["styles_bytes"]
    total_len = hlen + len(offsets_bytes) + len(blob) + len(styles_bytes)
    while total_len % 4 != 0:
        styles_bytes += b"\x00"
        total_len += 1

    # ResStringPool_header is 28 bytes: type(2), hlen(2), size(4), scount(4), stcount(4), flags(4), sstart(4), ststart(4)
    header = struct.pack("<HHIIIIII", 0x0001, hlen, total_len, scount, stcount, flags, sstart, ststart)
    return header + offsets_bytes + bytes(blob) + styles_bytes


def patch_axml(axml: bytes) -> tuple[bytes, bool]:
    magic, orig_size = struct.unpack_from("<II", axml, 0)
    assert magic == 0x00080003, f"Invalid AXML header: 0x{magic:x}"

    sp = decode_string_pool(axml, 8)
    strings = sp["strings"]
    sp_end = 8 + sp["clen"]

    pkg_name = ""
    providers = []  # list of (name_str, auth_str_idx)

    off = sp_end
    while off < len(axml):
        ctype, hlen, clen = struct.unpack_from("<HHI", axml, off)
        if ctype == 0x0102:  # START_ELEMENT
            ns_i, name_i, attr_start, attr_size, attr_count = struct.unpack_from("<IIHHH", axml, off + 16)
            tag = strings[name_i] if name_i < len(strings) else ""
            aoff = off + 16 + attr_start
            attrs = {}
            for _ in range(attr_count):
                ans, aname, araw, asz, ares, atype, adata = struct.unpack_from("<IIIHBBI", axml, aoff)
                k = strings[aname] if aname < len(strings) else ""
                attrs[k] = (atype, adata)
                aoff += attr_size
            if tag == "manifest" and "package" in attrs and attrs["package"][0] == 3:
                pkg_name = strings[attrs["package"][1]]
            elif tag == "provider":
                pname = strings[attrs["name"][1]] if "name" in attrs and attrs["name"][0] == 3 else ""
                auth_idx = attrs["authorities"][1] if "authorities" in attrs and attrs["authorities"][0] == 3 else -1
                providers.append((pname, auth_idx))
        off += clen

    if not pkg_name:
        raise RuntimeError("Could not locate <manifest package=...> in AndroidManifest.xml")

    changed = False
    seen_authorities = {}
    for pname, auth_idx in providers:
        if auth_idx < 0:
            continue
        auth_val = strings[auth_idx]
        if pname == "androidx.startup.InitializationProvider":
            expected = f"{pkg_name}.androidx-startup"
            if auth_val != expected:
                print(f"[fix_apk_manifest] Patching {pname} authorities str[{auth_idx}]: {auth_val!r} -> {expected!r}")
                strings[auth_idx] = expected
                changed = True
        elif auth_val in seen_authorities:
            # Generic safeguard for any other duplicate authority
            suffix = pname.rsplit(".", 1)[-1].lower()
            new_val = f"{pkg_name}.{suffix}"
            print(f"[fix_apk_manifest] Resolving duplicate authority for {pname} str[{auth_idx}]: {auth_val!r} -> {new_val!r}")
            strings[auth_idx] = new_val
            changed = True
        seen_authorities[strings[auth_idx]] = pname

    if not changed:
        print("[fix_apk_manifest] No duplicate provider authorities found; manifest already clean.")
        return axml, False

    new_sp_bytes = encode_string_pool(sp)
    rest = axml[sp_end:]
    new_total_size = 8 + len(new_sp_bytes) + len(rest)
    patched = struct.pack("<II", magic, new_total_size) + new_sp_bytes + rest
    return patched, True


def patch_apk(apk_path: str) -> None:
    with zipfile.ZipFile(apk_path, "r") as zin:
        orig_axml = zin.read("AndroidManifest.xml")
        patched_axml, changed = patch_axml(orig_axml)
        if not changed:
            return

        fd, tmp_path = tempfile.mkstemp(suffix=".apk", dir=os.path.dirname(os.path.abspath(apk_path)))
        os.close(fd)
        try:
            with zipfile.ZipFile(tmp_path, "w") as zout:
                for info in zin.infolist():
                    # Drop old signature files so apksigner writes clean v1+v2+v3 signatures
                    if info.filename.startswith("META-INF/") and (
                        info.filename == "META-INF/MANIFEST.MF"
                        or info.filename.endswith((".SF", ".RSA", ".DSA", ".EC"))
                    ):
                        continue
                    data = patched_axml if info.filename == "AndroidManifest.xml" else zin.read(info.filename)
                    new_info = zipfile.ZipInfo(filename=info.filename, date_time=info.date_time)
                    new_info.compress_type = info.compress_type
                    new_info.external_attr = info.external_attr
                    zout.writestr(new_info, data, compress_type=info.compress_type)
            os.replace(tmp_path, apk_path)
            print(f"[fix_apk_manifest] Updated {apk_path} cleanly (ready for zipalign + apksigner).")
        except Exception:
            if os.path.exists(tmp_path):
                os.remove(tmp_path)
            raise


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print(f"Usage: {sys.argv[0]} <path/to/app.apk>", file=sys.stderr)
        sys.exit(2)
    patch_apk(sys.argv[1])
