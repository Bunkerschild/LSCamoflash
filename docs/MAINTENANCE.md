# Reviewing contributions

1. Read the latest discussion and check the current branch before replying.
2. For device reports, use [the compatibility checklist](DEVICE_SUPPORT.md).
   Request only missing evidence. Route sensitive reports through SECURITY.md.
3. Review the exact PR head. Check the affected startup path, failure handling,
   available space, compatibility with existing devices and rollback behavior.
4. Distinguish a workflow awaiting approval or expired before execution from a
   failed build step. Record the tested revision, environment and skipped checks.
5. For documentation changes, validate links, form syntax and whitespace.
   For runtime changes, include build results and relevant device tests.
6. Recheck the latest commit before follow-up. Leave merge and release decisions
   to the maintainer.

For installer changes, verify the target and child partitions on disposable media.
Test undersized images, failed unmounts and stale partition nodes. Confirm that
any failed precondition stops the installer before destructive operations.
