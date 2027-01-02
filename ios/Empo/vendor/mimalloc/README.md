# mimalloc

Vendored from mimalloc **v3.7.3** (https://github.com/microsoft/mimalloc,
tag `v3.7.3`), MIT, see `LICENSE`.

The game process uses it as its malloc zone, on the block of memory that
the app lends it (`GameProcess/AppMemoryHeap.c`). Only `src/static.c`
compiles, and it includes the other sources.

Only `include/`, `src/` and `LICENSE` are kept. The Windows, WASI and
Emscripten folders of `src/prim/` and the `readme.md` files are left out.

To upgrade, copy the same folders from the new tag and update the
version above.

Also look for new `mi_option_*` values that send memory to the OS.
`EmpoUseHeap` turns them off, so the game's memory stays in the block.
