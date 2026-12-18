"""Validate the staging archive without importing assets into Godot."""
from pathlib import Path, PurePosixPath
from zipfile import ZipFile
import struct

archive = Path(__file__).with_name('Zimut_preintegration.zip')
with ZipFile(archive) as z:
    assert z.testzip() is None, 'Corrupted archive'
    names = [i.filename for i in z.infolist() if not i.is_dir()]
    assert len(names) == len(set(names)), 'Duplicate archive entries'
    for name in names:
        p = PurePosixPath(name)
        assert not p.is_absolute() and '..' not in p.parts and '\\' not in name, name
    pngs = [n for n in names if n.lower().endswith('.png')]
    assert len(pngs) == 118, f'Expected 118 PNGs, got {len(pngs)}'
    for name in pngs:
        with z.open(name) as f:
            header = f.read(24)
        assert header[:8] == b'\x89PNG\r\n\x1a\n' and header[12:16] == b'IHDR', name
        w, h = struct.unpack('>II', header[16:24])
        assert w > 0 and h > 0, name
        print(f'{w}x{h}\t{name}')
    print(f'OK: {len(pngs)} PNGs; visual review still required.')
