"""Exercise the pitch contracts with a real Copier render and update."""

import shutil
import subprocess
import tempfile
from pathlib import Path

import copier
import yaml


def git(repo, *args):
    subprocess.run(
        [
            "git",
            "-C",
            str(repo),
            "-c",
            "user.name=Template test",
            "-c",
            "user.email=template@example.invalid",
            "-c",
            "commit.gpgsign=false",
            "-c",
            "tag.gpgsign=false",
            *args,
        ],
        check=True,
    )


def commit(repo):
    git(repo, "add", ".")
    git(repo, "commit", "-qm", "Fixture")


with tempfile.TemporaryDirectory() as temp:
    # GIVEN a clean template release WHEN a new startup is generated
    # THEN every selected action and resource exists in that project.
    source = Path(temp).resolve() / "source"
    site = source.parent / "pitch"
    root = Path(__file__).resolve().parents[1]
    source.mkdir()
    shutil.copyfile(root / "copier.yml", source / "copier.yml")
    shutil.copytree(
        root / "template",
        source / "template",
        ignore=shutil.ignore_patterns("node_modules", ".astro", "dist", "__pycache__"),
    )
    git(source, "init", "-q")
    commit(source)
    git(source, "tag", "v1.0.0")
    copier.run_copy(
        str(source),
        str(site),
        defaults=True,
        quiet=True,
        vcs_ref="v1.0.0",
        data={
            "project_name": "pitch-check",
            "base_domain": "example.com",
            "github_username": "example",
        },
    )
    interface = yaml.safe_load((site / "factory-interface.yaml").read_text())
    line = yaml.safe_load((site / "factory.yaml").read_text())
    assert interface["version"] == line["version"] == 1
    assert "extends" not in line
    assert line["workflows"]["feature"]["stations"]["publish"]["kind"] == "agent"
    feature = line["workflows"]["feature"]
    assert feature.get("acceptance", "plan") == "plan"
    verify = feature["stations"]["verify"]
    actions = interface["actions"]
    assert verify["setup"] == ["setup.browser"]
    assert verify["checks"] == ["checks.build", "checks.docs", "checks.browser"]
    assert set(verify["setup"] + verify["checks"]) == set(actions)
    for action in actions.values():
        assert all(isinstance(arg, str) and arg for arg in action["argv"])
        for arg in action["argv"]:
            if arg.endswith((".sh", ".py")):
                assert (site / arg).is_file()
    for station in feature["stations"].values():
        for key in station.get("inputs", []):
            assert (site / interface["resources"][key]["path"]).is_file()

    # GIVEN an owner's changes WHEN a newer template revises both defaults
    # THEN Copier keeps both files byte for byte and still applies other updates.
    git(site, "init", "-q")
    owner_files = {}
    for filename in ("factory-interface.yaml", "factory.yaml"):
        path = site / filename
        owner_files[path] = "# My project settings\n" + path.read_text()
        path.write_text(owner_files[path])
        default = source / "template" / filename
        default.write_text("# Revised defaults\n" + default.read_text())
    commit(site)
    (source / "template" / "update.txt").write_text("New version\n")
    commit(source)
    git(source, "tag", "v1.1.0")
    copier.run_update(
        dst_path=site, defaults=True, overwrite=True, quiet=True, vcs_ref="v1.1.0"
    )
    assert (site / "update.txt").exists()
    for path, content in owner_files.items():
        assert path.read_text() == content
