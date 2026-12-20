# Where ios.zip sits inside Godot's export templates, so that phone.sh can fetch that part alone.  python3 template_part.py <the .tpz>
import hashlib, struct, sys, zipfile
z = zipfile.ZipFile(sys.argv[1])
i = z.getinfo("templates/ios.zip")
with open(sys.argv[1], "rb") as f:
    f.seek(i.header_offset)
    n, e = struct.unpack("<HH", f.read(30)[26:30])
assert i.compress_type == zipfile.ZIP_DEFLATED
print("T_FROM=%d" % (i.header_offset + 30 + n + e))
print("T_SIZE=%d" % i.compress_size)
print("T_CRC='%s'" % "".join("\\%03o" % b for b in struct.pack("<II", i.CRC, i.file_size)))
h = hashlib.sha256()
with z.open(i) as f:
    for c in iter(lambda: f.read(1 << 20), b""): h.update(c)
print('T_SHA="%s"' % h.hexdigest())
