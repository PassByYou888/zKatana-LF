# Worker Environment Notes

zKatana-LF 的后端 worker 是 projectdiscovery/katana v1.9.0 的 Go 二进制 `katana.exe`，不是 Python 包，因此这里不放 pip requirements。

## 需要准备

- Go 1.25 或更新版本（构建 `katana.exe`）；日常运行只需已编译的 `katana.exe`。
- 模块依赖：`github.com/projectdiscovery/katana v1.9.0` 及其传递 Go 模块，由 `go build` 通过 Go 模块代理拉取，不随仓库分发。
- 构建后把 `katana.exe` 放到仓库根目录的 `deploy\katana.exe`（`deploy\` 不提交到 Git）。
- 若默认代理不可达，可设置 `GOPROXY=https://goproxy.cn,direct` 与 `GOSUMDB=sum.golang.google.cn`。
- 服务端另需本地 Python 环境安装 `lingofuse` 包。

## 构建命令

```powershell
git clone --depth 1 --branch v1.9.0 https://github.com/projectdiscovery/katana.git Temp\upstream\katana
Push-Location Temp\upstream\katana
$env:CGO_ENABLED = '0'
go build -trimpath -ldflags '-s -w' -o ..\..\..\deploy\katana.exe .
Pop-Location
.\deploy\katana.exe -version
```

也可以直接运行 `scripts\build_katana.ps1`。服务端 `src\katana\config.py` 会按以下顺序查找 worker：环境变量 `KATANA_WORKER_EXE`、配置 `worker_exe`、`deploy\katana.exe`、`bin\katana.exe`、`PATH`。