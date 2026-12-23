#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."

if ! python3 -c "import yaml" >/dev/null 2>&1; then
    if [[ "${REQUIRE_TOOLS:-0}" == "1" ]]; then
        echo "[FAIL] PyYAML is required (REQUIRE_TOOLS=1) to validate the VM interaction workflow"
        exit 1
    fi
    echo "[WARN] PyYAML not installed — skipping VM interaction workflow gate (install python-yaml / python3-yaml)."
    exit 0
fi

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

resolve_dir = next(step for step in steps if step.get("name") == "Resolve downloaded ISO directory")
assert resolve_dir["id"] == "vm-input"
assert "vm-input/SHA512SUMS" in resolve_dir["run"]
assert "vm-input/out/SHA512SUMS" in resolve_dir["run"]
verify_checksum = next(step for step in steps if step.get("name") == "Verify image checksum")
assert verify_checksum["working-directory"] == "${{ steps.vm-input.outputs.dir }}"
vm_test = next(step for step in steps if step.get("name") == "Test live mouse input and installer button in QEMU")
assert vm_test["env"]["VM_INPUT_DIR"] == "${{ steps.vm-input.outputs.dir }}"
assert '--iso-dir "$VM_INPUT_DIR"' in vm_test["run"]

assert jobs["publish"]["needs"] == ["build", "vm-interaction"], (
    "Publishing must wait for successful VM interaction"
)

print("VM interaction workflow gate verified.")
PY
