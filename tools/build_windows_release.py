"""Build the portable x64 candidate using the installed Godot 4.6 export templates."""
import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]


def build(engine, destination):
    with tempfile.TemporaryDirectory(prefix="volleyball-export-") as temporary:
        work = Path(temporary)
        project = work / "project"
        package = work / "package"
        package.mkdir()
        for folder in ("assets", "scenes", "scripts"):
            shutil.copytree(ROOT / folder, project / folder)
        for name in ("project.godot", "export_presets.cfg", "tools/animation_author.gd",
                     "tools/animation_author.gd.uid"):
            target = project / name
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT / name, target)
        for args in (["--import"], ["--export-release", "Windows Desktop", str(package / "Volleyball.exe")]):
            subprocess.run([str(engine), "--headless", "--path", str(project), *args], check=True)
        for name in ("Volleyball.exe", "Volleyball.pck"):
            if not (package / name).stat().st_size:
                raise RuntimeError(f"Empty export: {name}")
        shutil.copy2(ROOT / "tools/WindowsGameAudio.exe", package)
        notices = package / "Notices"
        notices.mkdir()
        for file in (ROOT / "assets").rglob("*"):
            if file.is_file() and any(word in file.name.lower() for word in ("license", "credits")):
                target = notices / file.relative_to(ROOT / "assets")
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(file, target)
        for file in (ROOT / "tools/licenses").glob("Godot-*.txt"):
            shutil.copy2(file, notices)
        destination.parent.mkdir(parents=True, exist_ok=True)
        # Create beside the destination so an interrupted export cannot replace a good build.
        with tempfile.TemporaryDirectory(dir=destination.parent) as tmp:
            archive = Path(tmp) / "release.zip"
            with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED, compresslevel=4) as bundle:
                for file in sorted(package.rglob("*")):
                    if file.is_file():
                        bundle.write(file, file.relative_to(package))
            with zipfile.ZipFile(archive) as bundle:
                if error := bundle.testzip():
                    raise RuntimeError(f"Invalid ZIP entry: {error}")
            archive.replace(destination)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    parser.add_argument("--engine", type=Path, default=ROOT / ".godot/runtime/VolleyballPractice.exe")
    args = parser.parse_args()
    build(args.engine.resolve(), args.destination.resolve())
