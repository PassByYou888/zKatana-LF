# Third-Party Notices

Original code and documentation in zKatana-LF (`katana_lf_service.py`, `src/katana/`, `clients/pascal/Katana.*.pas`, `demos/pascal/`, `scripts/`, `docs/`, `tests/`) are released under MIT; see `LICENSE`. The LingoFuse service/client skeleton follows the conventions of the author's earlier z-series projects; the Pascal client and demos were adapted for projectdiscovery/katana.

## 1. Third-party source included in the repository

- **LingoFuse Pascal bindings `clients/pascal/lf/lingofuse_import.pas` and `clients/pascal/lf/lingofuse_helper.pas`** (also copied to `demos/pascal/Common/lf/`): from the LingoFuse project, MIT license, Copyright (c) 2026 Lao Zhang. Unmodified; full license text in `LICENSES/lingofuse-MIT.txt`.
- **Demo code under `demos/pascal/`** is original work for this project.
- The katana worker is built from the upstream Go module `github.com/projectdiscovery/katana` v1.9.0 and its transitive Go modules; those modules are fetched by Go tooling and are not vendored here.

## 2. Runtime dependency: projectdiscovery/katana (not bundled)

- **projectdiscovery/katana v1.9.0** — MIT, https://github.com/projectdiscovery/katana. Built with Go 1.25.x and `CGO_ENABLED=0`; standard license text in `LICENSES/katana-MIT.txt`.
- katana's transitive Go module dependencies are fetched from the Go module proxy and are not bundled here.
- The compiled `katana.exe` is a local build artifact under `deploy\` or `bin\` and is not committed to Git.

## 3. Binaries and runtime not distributed in the repository

- **LingoFuse native runtime**: `LingoFuse64.dll`, `z_ipc_64.dll`, `mimalloc64.dll`, `mimalloc-redirect.dll`. They are copied from a local LingoFuse distribution into `deploy\`; they are not committed to Git. LingoFuse is MIT; mimalloc is MIT (https://github.com/microsoft/mimalloc).
- **LingoFuse Python binding**: the `lingofuse` package is imported from the local LingoFuse Python installation and is not bundled in this repository.
- **Pascal toolchain**: Lazarus and Free Pascal Compiler (GPL/LGPL with linking exception) and Delphi are not distributed here. Z core library units referenced through compiler environment settings are not redistributed here either.

## 4. Test data

- Smoke tests and demos access public sandbox sites including `https://books.toscrape.com/`, `https://quotes.toscrape.com/`, `https://httpbin.org/`, `https://jsonplaceholder.typicode.com/`, `https://petstore.swagger.io/` and `https://www.python.org/`. Screenshots show small rendered excerpts and summaries produced by the demo applications; no scraped page corpus is redistributed in this repository.