# Build and Run

## Prerequisites

- Windows 10/11 x64.
- Python 3.12+ with `lingofuse` installed (`python -m pip install lingofuse`).
- Go 1.25+ (only needed to build `katana.exe` from upstream source).
- The zKatana-LF compiled katana worker `katana.exe` (v1.9.0) plus the LingoFuse runtime DLLs (`LingoFuse64.dll`, `z_ipc_64.dll`, `mimalloc64.dll`, `mimalloc-redirect.dll`).
- Optional: Lazarus 4.x / FPC 3.2.2 and Delphi 12+/37 for the Pascal demos.

No fixed drive letter is required; use any folder to hold the build tree (for example an external drive with `bin\`, `gopath\`, `gocache\`, `tests\` and the mirrored repository).

## 1. Build the katana worker

If you already have a release `katana.exe`, place it in `bin\katana.exe`.

To build from source:

```powershell
git clone --depth 1 --branch v1.9.0 https://github.com/projectdiscovery/katana.git upstream\katana
Push-Location upstream\katana
$env:CGO_ENABLED = '0'
go build -trimpath -ldflags '-s -w' -o ..\..\bin\katana.exe .
Pop-Location
.\bin\katana.exe -version
```

Expected banner starts with `katana Version: v1.9.0`.

## 2. Prepare runtime files

- Copy `katana.exe` to `deploy\katana.exe` next to the repository (or set `KATANA_WORKER_EXE`).
- Copy the four LingoFuse runtime DLLs into `deploy\` next to `katana.exe`.
- Confirm `python -c "import lingofuse; print(lingofuse.__file__)"` succeeds.

## 3. Run the service

```powershell
$env:KATANA_WORKER_EXE = (Join-Path (Get-Location) 'deploy\katana.exe')
python -X utf8 .\katana_lf_service.py
```

The service opens `ipc:katana` and prints `KATANA_LF_SERVICE READY` to the console. Keep the console open while running demos. `tests\lf_client_smoke.py` starts the service automatically if it is not already running.

Service configuration lives in `config\service.json` (app `Katana`, version `0.1.0`, `max_parallel: 3`, `job_timeout_s: 150`, backend `projectdiscovery/katana` v1.9.0).

## 4. Smoke tests

```powershell
# Upstream katana CLI smoke (16 checks): expects .\bin\katana.exe relative to repository
python -X utf8 .\tests\katana_smoke_upstream.py

# LingoFuse protocol smoke (20 checks), service auto-start
python -X utf8 .\tests\lf_client_smoke.py
```

Expected tails: `SMOKE_OK 16/16` and `LF_SMOKE_OK 20/20`.

## 5. Pascal demos

See `demos\pascal\README.md`. The complete Z core library is bundled in the repository under `demos\pascal\zcore` (no external path is needed). Run:

```powershell
powershell -ExecutionPolicy Bypass -File .\demos\pascal\build_demo.ps1
```

- Outputs go to `demos\pascal\Binary\`.
- Demo 1541 builds with FPC (`zKatana_AllInOne.lpr`), 1542-1557 build with lazbuild, 1558 builds with dcc64 when `rsvars.bat` is found.

## 6. Notes

- Keep the repository free of drive-letter paths; all repository documents and code use paths relative to the repository root.
- Logs and temporary build products belong under `logs\`, `spool\` and `Temp\` (ignored by git).
- Run demos against real public sites; all defaults in the demo sources are real URLs.