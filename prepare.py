"""Materialize a checkpoint from the pinned CS144 starter and local overlays."""

import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parent
UPSTREAM = "https://github.com/CS144/imp.git"
STARTER = (
    "837d45af2ce837c4ff9cb29bfd2cfaff2578a6a5",
    "5f35eb9617770debb17a263c774c8778b5d32888",
    "d4aea19a311753ac47bd074cb1c5bf778191962b",
    "0794b5dd521963bd479d3136080aab3f62fdf7db",
    "0794b5dd521963bd479d3136080aab3f62fdf7db",
    "3411cca9fe3ae099be46544d6379158a733b0582",
    "87b5778a009a63f86f35c7b79ae9fee735e4fb98",
    "003e3dd6ab925772370e0e7f026b64de51450f22",
)
OVERLAYS = (
    ("apps/webget.cc", "src/byte_stream.cc", "src/byte_stream.hh"),
    ("src/reassembler.cc", "src/reassembler.hh"),
    ("src/wrapping_integers.cc", "src/tcp_receiver.cc", "src/tcp_receiver.hh"),
    ("src/tcp_sender.cc", "src/tcp_sender.hh"),
    (),
    ("src/network_interface.cc", "src/network_interface.hh"),
    ("src/router.cc", "src/router.hh"),
    (),
)


def git(directory: Path, *args: str) -> None:
    subprocess.run(["git", "-C", str(directory), *args], check=True)


def prepare(number: int, destination: Path) -> None:
    if destination.exists() or destination.is_symlink():
        raise FileExistsError(f"Destination already exists: {destination}")
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".checkpoint-", dir=destination.parent) as scratch:
        project = Path(scratch) / "project"
        project.mkdir()
        git(project, "init", "--quiet")
        git(project, "config", "core.autocrlf", "false")
        git(project, "remote", "add", "upstream", UPSTREAM)
        git(project, "fetch", "--quiet", "--depth", "1", "upstream", STARTER[number])
        git(project, "switch", "--quiet", "--detach", "FETCH_HEAD")
        for index, paths in enumerate(OVERLAYS[:number + 1]):
            for name in paths:
                source = ROOT / f"check{index}" / Path(name).name
                target = project / name
                if not target.is_file():
                    raise FileNotFoundError(f"Expected starter file is missing: {name}")
                shutil.copyfile(source, target)
        if destination.exists() or destination.is_symlink():
            raise FileExistsError(f"Destination already exists: {destination}")
        os.rename(project, destination)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("checkpoint", type=int, choices=range(8))
    parser.add_argument("--output", type=Path, help="New project directory (must not exist)")
    args = parser.parse_args()
    destination = (args.output or ROOT / ".work" / f"check{args.checkpoint}").absolute()
    try:
        prepare(args.checkpoint, destination)
    except (OSError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"Could not prepare Check{args.checkpoint}: {error}\n")
    print(destination)


if __name__ == "__main__":
    main()
