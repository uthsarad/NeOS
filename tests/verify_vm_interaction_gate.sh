#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."

python3 - <<'PY'
import yaml

with open(".github/workflows/build-iso.yml", encoding="utf-8") as workflow_file:
    workflow = yaml.safe_load(workflow_file)

jobs = workflow["jobs"]
vm = jobs["vm-interaction"]
condition = vm["if"]

assert vm["needs"] == ["test", "build"], "VM interaction must depend on test and ISO build"
for required in (
    "always()",
    "needs.test.result == 'success'",
    "needs.build.result == 'success'",
    "github.event_name == 'push'",
    "github.event.pull_request.head.repo.full_name == github.repository",
    "inputs.vm_iso_run_id != ''",
):
    assert required in condition, f"VM interaction condition must include {required!r}"

steps = vm["steps"]
existing_image = next(step for step in steps if step.get("name") == "Download existing test image")
assert "workflow_dispatch" in existing_image["if"]
current_image = next(step for step in steps if step.get("name") == "Download ISO built in this workflow")
assert "neos-release-{0}-{1}" in current_image["with"]["name"]
assert "neos-pr-{0}-test-image" in current_image["with"]["name"]

assert jobs["publish"]["needs"] == ["build", "vm-interaction"], (
    "Publishing must wait for successful VM interaction"
)

print("VM interaction workflow gate verified.")
PY
