"""Read the released APK ZIP directory, not estimated source sizes."""
from collections import Counter
from pathlib import Path
import sys
import zipfile

def report(path: Path) -> str:
    with zipfile.ZipFile(path) as apk:
        entries = [e for e in apk.infolist() if not e.is_dir()]
    groups = Counter()
    for entry in entries:
        group = "/".join(entry.filename.split("/")[:2])
        groups[group] += entry.compress_size
    mib = 1024 ** 2
    lines = [f"### {path.name}", f"APK: {path.stat().st_size/mib:.2f} MiB",
             f"Uncompressed entries: {sum(e.file_size for e in entries)/mib:.2f} MiB",
             "", "| Group | Compressed MiB |", "|---|---:|"]
    lines += [f"| {name} | {size/mib:.2f} |" for name, size in groups.most_common(20)]
    lines += ["", "| Largest entry | Compressed MiB |", "|---|---:|"]
    lines += [f"| {e.filename} | {e.compress_size/mib:.2f} |"
              for e in sorted(entries, key=lambda e: e.compress_size, reverse=True)[:20]]
    return "\n".join(lines)

if __name__ == "__main__":
    for filename in sys.argv[1:]:
        print(report(Path(filename)), end="\n\n")
