# Tom Forge App Guidelines

**Project:** `tom_forge_app`

## Test Ids

A test name starts with its id, `<PREFIX>-<n>: <description>`. Each test file has a prefix of its own: `FL` for `frozen_lock_guard_test.dart`, `LAUNCH` for `forge_launch_test.dart`, `FS` for `wonecmpc25_forge_suite_test.dart`, `QIMN1` for the two `qim_none1_*` licence tests, and so on.

Every id is unique in the package (the workspace rule: `dart/test_tracking.md` § ID Conventions): `issuekit :validate` reports a second use as `Duplicate <id>`. A new test continues after the highest number of its prefix; a new test file gets a prefix no other file uses; a group that carries an id takes `<PREFIX>-G<n>`, and the tests inside it then carry ids of their own or none.
