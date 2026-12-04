#!/usr/bin/env bash
# GIVEN a real template, WHEN Copier renders a standalone project,
# THEN its instructions load, every local link resolves and every ADR is listed.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
uv run --no-project --with copier==9.18.2 python - "$root" <<'CHECK'
from pathlib import Path
import re
import shutil
import sys
import tempfile

import copier

root = Path(sys.argv[1])
with tempfile.TemporaryDirectory() as temporary:
    source = Path(temporary).resolve() / "source"
    project = Path(temporary).resolve() / "project"
    # Copy the working tree so this checks unpublished changes too, without
    # relying on Git HEAD or a maintainer's project checkout.
    shutil.copytree(root, source, ignore=shutil.ignore_patterns(
        ".git", ".venv", "node_modules", "__pycache__", ".pytest_cache",
        ".ruff_cache", "dist", "test-results", "playwright-report"))
    copier.run_copy(str(source), str(project), defaults=True, quiet=True,
                    data={"project_name": "instructions-check",
                          "base_domain": "example.com", "github_username": "example"})

    # GIVEN a rendered workflow, WHEN PRs are refreshed, THEN only that PR may cancel.
    import yaml
    for workflow_path in (project / ".github/workflows").glob("*.yml"):
        workflow = yaml.safe_load(workflow_path.read_text())
        events = workflow.get("on", workflow.get(True, {}))
        if "pull_request" not in events:
            continue
        scheduling = workflow["concurrency"]
        assert "github.workflow" in scheduling["group"]
        assert "github.event.pull_request.number" in scheduling["group"]
        assert "github.run_id" in scheduling["group"], "Deployments must not share a cancellable PR queue"
        assert scheduling["cancel-in-progress"] == "${{ github.event_name == 'pull_request' }}"
    for config in (project / ".github").glob("dependabot.y*"):
        for update in yaml.safe_load(config.read_text())["updates"]:
            assert update["open-pull-requests-limit"] == 2
            assert update["groups"]["routine-updates"]["update-types"] == ["minor", "patch"]

    instructions = (project / "AGENTS.md").read_text()
    assert instructions.strip(), "AGENTS.md must contain the project instructions"
    assert not (project / "CLAUDE.md").exists(), "Generated projects use AGENTS.md"

    # All local links resolve inside the generated project, not the source repo.
    linked_adrs = set()
    for document in [project / "AGENTS.md", *sorted((project / "docs/architecture").glob("*.md"))]:
        for target in re.findall(r"(?<!!)\[[^\]]+\]\(([^)]+)\)", document.read_text()):
            if "://" in target or target.startswith("#"):
                continue
            linked = (document.parent / target.split("#")[0]).resolve()
            assert linked.is_relative_to(project), target
            assert linked.is_file(), f"{document.name}: missing {target}"
            if linked.parent == project / "docs/architecture":
                linked_adrs.add(linked)
    exported_adrs = set((project / "docs/architecture").glob("*.md"))
    assert exported_adrs == linked_adrs, "Every exported ADR needs an AGENTS.md entry"
    test_adrs = [path for path in exported_adrs if path.name.endswith("test-strategy.md")]
    assert len(test_adrs) == 1
    assert "docs/testing-policy.md" in instructions
    assert (project / "docs/testing-policy.md").is_file()

    # GIVEN a generated project, WHEN the Factory reads its playbook and
    # interface, THEN the feature workflow can use the project's checks.
    playbook = yaml.safe_load((project / "factory.yaml").read_text())
    assert playbook["version"] == 1
    assert playbook["name"] == "instructions-check Factory"
    assert set(playbook["workflows"]) == {"feature"}
    feature = playbook["workflows"]["feature"]
    assert feature["stations"][feature["entry"]]["uses"] == "feature.prepare"
    assert any(station["uses"] == "sprowi.feature" for station in feature["stations"].values())
    assert set(yaml.safe_load((source / "copier.yml").read_text())["_skip_if_exists"]) >= {
        "factory.yaml", "startup-interface.yaml"
    }

    interface = yaml.safe_load((project / "startup-interface.yaml").read_text())
    assert interface["version"] == 1
    policy = interface["resources"]["testing.review-policy"]["path"]
    assert (project / policy).is_file()
    assert set(interface["actions"]) >= {"checks.agent-instructions", "checks.build", "checks.browser"}
    for action in interface["actions"].values():
        assert action["argv"] and all(isinstance(arg, str) and arg for arg in action["argv"])

    if (project / "backend").exists():
        assert project / "docs/architecture/0006-business-logic-in-services.md" in linked_adrs
        assert (project / "backend/AGENTS.md").is_file()

    print(f"Real Copier render: instructions load, links resolve, {len(exported_adrs)} ADRs listed")
CHECK
