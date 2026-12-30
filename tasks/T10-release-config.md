# T10 — Release kernel without test code
Status: todo · Group: A (Small fixes, then beta 2) · Size: M · Needs: laptop, one flash · From: docs/12 part 2

## Goal
The release kernel runs no test code that costs battery or storage.

## Steps
1. List what `CONFIG_A50_DIAG`, `CONFIG_FB_A50_DIAGNOSTICS` and the log follower still do.
2. Keep the restart after a crash and the crash log. Switch off what costs battery or storage, limit the size of the log. No other clean-up.

## Done when
- [ ] All normal checks pass.
- [ ] A test crash still restarts the phone and leaves a readable log.
