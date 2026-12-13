"""Reproduce the saved 2026 extension offline, in dependency order."""
from pathlib import Path
import hashlib
import importlib.util
import json
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parent


def main():
    if sys.version_info < (3, 11):
        raise SystemExit('Python 3.11 or later is required.')
    missing = [name for name in ('numpy', 'pandas', 'scipy', 'matplotlib')
               if importlib.util.find_spec(name) is None]
    if missing:
        raise SystemExit('Missing Python packages: ' + ', '.join(missing)
                         + '. Install extension-2026/requirements.txt in your Python environment.')
    rscript = shutil.which('Rscript')
    if rscript is None:
        raise SystemExit('Rscript is required on PATH, with the recommended MASS package installed.')
    subprocess.run([rscript, '--vanilla', '-e',
                    'if (!requireNamespace("MASS", quietly=TRUE)) stop("MASS is required")'],
                   check=True, cwd=ROOT)
    manifest = json.loads((ROOT / 'data/source_manifest.json').read_text())
    for filename, metadata in manifest.items():
        source = ROOT / 'data' / filename
        if not source.is_file():
            raise SystemExit(f'Missing saved source: {filename}')
        actual = hashlib.sha256(source.read_bytes()).hexdigest()
        if actual != metadata['sha256']:
            raise SystemExit(f'Source hash mismatch: {filename}. Restore the saved snapshot before reproducing this analysis.')
    print(f'Verified {len(manifest)} source snapshots. No source refresh will be performed.', flush=True)
    steps = [
        (sys.executable, 'prepare.py'),
        (sys.executable, 'analyze.py'),
        (sys.executable, 'historical.py'),
        (rscript, 'verify_and_history.R'),
        (sys.executable, 'nearby.py'),
        (rscript, 'nearby.R'),
        (sys.executable, 'summarize.py'),
    ]
    for executable, script in steps:
        print(f'Running {script}', flush=True)
        command = [executable, script] if executable != rscript else [rscript, '--vanilla', script]
        subprocess.run(command, cwd=ROOT, check=True)
    print('Reproduction complete. Read extension-2026/REPORT.md and results/verification.json.', flush=True)


if __name__ == '__main__':
    main()
