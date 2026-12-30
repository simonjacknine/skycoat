"""Compress Skycoat textures in the BigWigs ZIP before Gazette verifies it."""

import argparse
from concurrent.futures import ThreadPoolExecutor
from copy import copy
import os
from pathlib import Path
import struct
from tempfile import TemporaryDirectory
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile
import zlib

from deflate import deflate_compress


MEDIA = ("Skycoat/Media/", "Skycoat_Palettes/Media/", "Skycoat_BetterBlizzFrames/Media/")


def is_media(info):
    return info.filename.startswith(MEDIA) and info.filename.lower().endswith((".blp", ".tga"))


def compress(data):
    # Both encoders produce ordinary ZIP method 8 streams without a zlib wrapper.
    return min(deflate_compress(data, 12), zlib.compress(data, level=9, wbits=-15), key=len)


def original_stream(file, info):
    # Local filename and extra field lengths may differ from the directory's.
    file.seek(info.header_offset + 26)
    name, extra = struct.unpack("<HH", file.read(4))
    file.seek(name + extra, os.SEEK_CUR)
    return file.read(info.compress_size)


def write_stream(archive, entry, payload, method):
    # zipfile.writestr would compress the stream a second time. Write a standard
    # local header and let ZipFile emit the central directory when it closes.
    info = copy(entry)
    info.flag_bits &= ~8  # Sizes are known, no trailing data descriptor.
    info.compress_type = method
    info.compress_size = len(payload)
    info.header_offset = archive.fp.tell()
    archive.fp.write(info.FileHeader())
    archive.fp.write(payload)
    archive.filelist.append(info)
    archive.start_dir = archive.fp.tell()


def repack(source, original, out):
    entries = source.infolist()
    if len({item.filename for item in entries}) != len(entries):
        raise ValueError("Duplicate ZIP entry")
    for entry in entries:
        if entry.flag_bits & 1 or entry.compress_type not in (ZIP_STORED, ZIP_DEFLATED):
            raise ValueError(f"Unexpected BigWigs ZIP member: {entry.filename}")
    total = sum(is_media(entry) for entry in entries)
    if not total:
        raise ValueError("No Skycoat media in the archive")

    def pack(entry):
        if is_media(entry):
            data = compress(source.read(entry))
            if len(data) < entry.compress_size:
                return data
        return None

    improved = 0
    out.comment = source.comment
    # Compress in parallel, then write on one thread in the original order.
    with ThreadPoolExecutor(max_workers=min(6, os.cpu_count() or 1)) as pool:
        for entry, packed in zip(entries, pool.map(pack, entries), strict=True):
            if packed is None:
                write_stream(out, entry, original_stream(original, entry), entry.compress_type)
            else:
                write_stream(out, entry, packed, ZIP_DEFLATED)
                improved += 1
    return improved, total


def optimize(path):
    """Keep the original archive intact until a smaller one passes readback."""
    before = path.stat().st_size
    with TemporaryDirectory(dir=path.parent) as work:
        candidate = Path(work) / path.name
        with ZipFile(path) as source:
            with path.open("rb") as original, ZipFile(candidate, "w") as out:
                improved, total = repack(source, original, out)
            with ZipFile(candidate) as result:
                if result.namelist() != source.namelist():
                    raise ValueError("Recompression changed ZIP paths or order")
                for entry in source.infolist():
                    if result.read(entry.filename) != source.read(entry):
                        raise ValueError(f"Recompression changed {entry.filename}")

        if candidate.stat().st_size < before:
            candidate.replace(path)
    after = path.stat().st_size
    print(f"Optimized {improved}/{total} media entries. "
          f"ZIP {before:,} -> {after:,} bytes ({(before - after) / before:.2%} saved).")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", nargs="?", type=Path, default=Path(".release/Skycoat.zip"))
    optimize(parser.parse_args().archive)


if __name__ == "__main__":
    main()
