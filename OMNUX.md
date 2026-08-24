# Omnux PKGBUILDs

Integration fork of [AsahiLinux/PKGBUILDs](https://github.com/AsahiLinux/PKGBUILDs).

Strategy:

- Every upstream package is kept as-is so Omnux stays a drop-in consumer of
  the Arch Linux ARM + Asahi ecosystem while hardware enablement matures.
- `linux-omnux/` builds the kernel from our integration branch
  ([michaelmonetized/linux, branch `omnux`](https://github.com/michaelmonetized/linux/tree/omnux)),
  which carries public-but-unmerged Apple Silicon enablement patches
  (currently: t8132/M4 ANS2 NVMe) ahead of upstream tags.
- Package renames are intentionally deferred until the first self-hosted
  ISO; renaming `linux-asahi` now would break compatibility with upstream
  repo metadata for zero user benefit.

See SUPPORT.md in the asahi-installer fork for the machine support matrix.
