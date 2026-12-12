#!/usr/bin/env python3
"""Update paperless-ngx Python resources when pyproject.toml has uv-only sources.

Upstream paperless-ngx pins custom wheel builds (e.g. sqlite-vec==0.1.10+paperless.3)
via `[tool.uv.sources]`. `pip` ignores `[tool.uv.sources]`, so `brew update-python-resources`
fails when resolving dependencies directly against the release tarball.

This script fetches upstream `pyproject.toml` for the target version, strips
dependencies backed by URL entries in `[tool.uv.sources]`, syncs the pinned
`torch==X.Y.*` exclude series to match what upstream resolves, and runs
`brew update-python-resources` against a temporary metadata-only sdist tarball
before restoring the formula's real `url`.
"""

from __future__ import annotations

import argparse
import io
import json
import os
import re
import subprocess
import sys
import tarfile
import tempfile
import tomllib
import urllib.request
from pathlib import Path


def normalize_name(name: str) -> str:
    return re.sub(r"[-_.]+", "-", name).lower()


def dep_name(requirement: str) -> str:
    match = re.match(r"^\s*([A-Za-z0-9._-]+)", requirement)
    return normalize_name(match.group(1)) if match else ""


def find_uv_url_packages(pyproject: dict) -> set[str]:
    sources = pyproject.get("tool", {}).get("uv", {}).get("sources", {})
    result: set[str] = set()
    for name, entries in sources.items():
        items = entries if isinstance(entries, list) else [entries]
        if any(isinstance(entry, dict) and "url" in entry for entry in items):
            result.add(normalize_name(name))
    return result


def fetch_pyproject(version: str) -> dict:
    url = f"https://raw.githubusercontent.com/paperless-ngx/paperless-ngx/v{version}/pyproject.toml"
    req = urllib.request.Request(url, headers={"User-Agent": "homebrew-paperless-ngx-autobump"})
    with urllib.request.urlopen(req, timeout=30) as resp:
        return tomllib.loads(resp.read().decode("utf-8"))


def find_brew_python(formula_text: str) -> Path:
    match = re.search(r'depends_on\s+"(python@[^"]+)"', formula_text)
    python_formula = match.group(1) if match else "python@3.14"
    prefix = subprocess.check_output(["brew", "--prefix", python_formula], text=True).strip()
    python_bin = Path(prefix) / "libexec" / "bin" / "python"
    if not python_bin.exists():
        subprocess.run(["brew", "install", "--quiet", python_formula], check=True)
    return python_bin


def resolve_torch_series(python_bin: Path, torch_req: str) -> str | None:
    cmd = [
        str(python_bin),
        "-m", "pip", "install", "-q",
        "--no-deps",
        "--disable-pip-version-check",
        "--dry-run",
        "--ignore-installed",
        "--uploaded-prior-to=P1D",
        "--report=/dev/stdout",
        torch_req,
    ]
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        print(f"Warning: could not resolve {torch_req!r}: {res.stderr.strip()}", file=sys.stderr)
        return None
    report = json.loads(res.stdout)
    for item in report.get("install", []):
        meta = item.get("metadata", {})
        if normalize_name(meta.get("name", "")) == "torch":
            parts = meta["version"].split(".")
            if len(parts) >= 2:
                return f"{parts[0]}.{parts[1]}.*"
    return None


def build_metadata_tarball(tmpdir: Path, project: dict, dependencies: list[str], version: str) -> Path:
    pkg_dir = f"paperless-ngx-{version}"
    lines = [
        "[project]",
        f'name = {json.dumps(project["name"])}',
        f'version = {json.dumps(project["version"])}',
    ]
    if "requires-python" in project:
        lines.append(f'requires-python = {json.dumps(project["requires-python"])}')
    lines.append("dependencies = [")
    lines.extend(f"  {json.dumps(dep)}," for dep in dependencies)
    lines.append("]")
    content = ("\n".join(lines) + "\n").encode("utf-8")

    tarball_path = tmpdir / f"{pkg_dir}.tar.gz"
    with tarfile.open(tarball_path, "w:gz") as tar:
        info = tarfile.TarInfo(name=f"{pkg_dir}/pyproject.toml")
        info.size = len(content)
        tar.addfile(info, io.BytesIO(content))
    return tarball_path


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--formula", default="ingmarstein/paperless-ngx/paperless-ngx")
    parser.add_argument("--formula-path", type=Path, default=Path("Formula/paperless-ngx.rb"))
    parser.add_argument("--version", required=True)
    args = parser.parse_args()

    formula_path: Path = args.formula_path
    formula_text = formula_path.read_text(encoding="utf-8")

    url_matches = list(re.finditer(r'^  url "([^"]+)"$', formula_text, flags=re.MULTILINE))
    if len(url_matches) != 1:
        print(f"Error: expected 1 top-level url line in {formula_path}, found {len(url_matches)}", file=sys.stderr)
        return 1
    orig_url_line = url_matches[0].group(0)

    pyproject = fetch_pyproject(args.version)
    project = pyproject["project"]
    uv_url_pkgs = find_uv_url_packages(pyproject)
    all_deps: list[str] = project.get("dependencies", [])
    filtered_deps = [d for d in all_deps if dep_name(d) not in uv_url_pkgs]
    stripped_deps = [d for d in all_deps if dep_name(d) in uv_url_pkgs]
    if stripped_deps:
        print(f"Stripping uv URL-sourced dependencies for pip resolution: {stripped_deps}")

    python_bin = find_brew_python(formula_text)

    # Keep the excluded `torch==X.Y.*` pin aligned with the series upstream resolves
    # so Linux CUDA transitive dependencies match between main and exclude passes.
    torch_reqs = [d for d in filtered_deps if dep_name(d) == "torch"]
    if torch_reqs and re.search(r"\btorch==\d+\.\d+\.\*", formula_text):
        torch_series = resolve_torch_series(python_bin, torch_reqs[0])
        if torch_series:
            updated_text = re.sub(r"\btorch==\d+\.\d+\.\*", f"torch=={torch_series}", formula_text, count=1)
            if updated_text != formula_text:
                print(f"Updating excluded torch pin to torch=={torch_series}")
                formula_text = updated_text
                formula_path.write_text(formula_text, encoding="utf-8")

    # Use /tmp explicitly (not $HOME / $RUNNER_TEMP) so Homebrew's sandbox
    # (`deny_read_home`) allows pip to read the temporary sdist tarball.
    tmp_root = Path(os.path.realpath("/tmp"))
    with tempfile.TemporaryDirectory(prefix="paperless-ngx-meta-", dir=tmp_root) as tmpdir_str:
        tarball_path = build_metadata_tarball(Path(tmpdir_str), project, filtered_deps, args.version)
        temp_url_line = f'  url "file://{tarball_path}"'

        formula_path.write_text(
            formula_text.replace(orig_url_line, temp_url_line, 1),
            encoding="utf-8",
        )
        try:
            res = subprocess.run(
                [
                    "brew",
                    "update-python-resources",
                    "--ignore-non-pypi-packages",
                    "--ignore-main-package-cooldown",
                    args.formula,
                ],
                check=False,
            )
            return res.returncode
        finally:
            current_text = formula_path.read_text(encoding="utf-8")
            if temp_url_line not in current_text:
                raise RuntimeError(f"Temporary url line missing from {formula_path} after update")
            formula_path.write_text(
                current_text.replace(temp_url_line, orig_url_line, 1),
                encoding="utf-8",
            )


if __name__ == "__main__":
    raise SystemExit(main())
