"""Rebuild a pasted .p8 key into valid PEM. Never prints key material.
Usage: ASC_KEY_P8=... python3 fix_p8.py <output path>"""
import base64
import os
import re
import sys

raw = os.environ.get("ASC_KEY_P8", "").lstrip("\ufeff").strip().strip("\"'")
raw = raw.replace("\\n", "\n").replace("\r", "")


def decode(text):
    try:
        return base64.b64decode(re.sub(r"\s", "", text), validate=True)
    except ValueError:
        return b""


# the whole file may have been base64-encoded
if "PRIVATE KEY" not in raw and b"PRIVATE KEY" in decode(raw):
    raw = decode(raw).decode("utf-8", "replace")

has_begin = "BEGIN PRIVATE KEY" in raw
has_end = "END PRIVATE KEY" in raw
body = re.sub(r"-*\s*(BEGIN|END) PRIVATE KEY\s*-*", "", raw)
body = re.sub(r"\s", "", body)
der = decode(body)
print(f"key shape: begin={has_begin} end={has_end} lines={len(raw.splitlines())} "
      f"body_chars={len(body)} valid_base64={bool(der)}")

# DER: SEQUENCE whose declared length matches the data
ok = len(der) > 100 and der[0] == 0x30 and (
    der[1] + 2 == len(der) or (der[1] == 0x81 and der[2] + 3 == len(der)))
if not ok:
    sys.exit("::error::ASC_KEY_P8 is not a complete .p8 private key. Paste the whole file again.")

b64 = base64.b64encode(der).decode()
lines = [b64[i:i + 64] for i in range(0, len(b64), 64)]
fd = os.open(sys.argv[1], os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
with os.fdopen(fd, "w", newline="\n") as f:
    f.write("\n".join(["-----BEGIN PRIVATE KEY-----", *lines, "-----END PRIVATE KEY-----", ""]))
print("key rebuilt as PEM")
