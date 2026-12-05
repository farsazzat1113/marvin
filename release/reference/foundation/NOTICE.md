# Historical test fixture — not runtime code

This directory is an **unchanged snapshot** of `dev/src`, `dev/tests`, and `dev/tools` from this repository's development branch at `3a4783337156126bf00176477b6b275a3ab477d4`. It exists only so the original 118 test cases can run unmodified and be distinguished from the new regression suite.

**Do not install, require, distribute as runtime, or rely on these prototypes for security.** In particular, the historical HTTP prototype accepts caller-supplied transports and optional purpose labels; its key helper can construct a record containing a key; and its configuration can restore unsafe legacy flags. The new runtime lives only in `release/src` and does not import anything under `release/reference` or `release/tests`. Tests use synthetic values and fake transports. The new implementation deliberately changes these unsafe contracts; no historical test was deleted or weakened to make that change appear compatible.
