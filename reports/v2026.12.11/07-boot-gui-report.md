# GUI-first boot and VM interaction verification

STATUS: BLOCKED — static and local checks pass; live VM interaction could not be run.

- All 75 `tests/verify_*.sh` scripts completed successfully locally.
- `verify_boot_gui.sh` confirms the installed target remains `graphical.target`, Calamares enables SDDM and checks the installed desktop before finishing, and the NeOS Plymouth logo theme is retained in the install overlay with no cat loader assets.
- `verify_vm_interaction_gate.sh` confirms successful builds trigger the VM interaction job and publishing depends on it.
- The existing ISO build `48719206569` completed successfully, but its VM job was skipped by the workflow version on that commit.
- Dispatching the manual VM job against that ISO was denied by GitHub with HTTP 403, so no VM screenshot evidence is available. The updated automatic gate will take effect only after the workflow change is pushed.
