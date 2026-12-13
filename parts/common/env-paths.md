### 开发环境目录约定

本机所有开发工具链、SDK、运行时**统一安装在 `D:\Develop\Serve\` 下**，按软件名各自一个子目录，不要散落在系统盘默认位置：

```text
D:\Develop\Serve\
├─ Android      # Android SDK、cmdline-tools、platform-tools、模拟器
├─ CPP          # C/C++ 相关工具与临时工程
├─ Downloads    # 安装包、SDK 压缩包等原始下载物
├─ DSH          # DSH 运行时与 profile
├─ GIT          # Git
├─ JAVA         # JDK 17
├─ MAVEN        # Maven 与其本地仓库
├─ MSVC         # Visual Studio Build Tools（MSVC 编译器、Windows SDK）
├─ MYSQL        # MySQL 8.0+
├─ Nodejs       # Node.js 22 LTS 与全局 npm 前缀
├─ POWERSHELL   # PowerShell 7
├─ Python       # CPython 3.12 与虚拟环境基座
├─ Qt6          # Qt 6.8 LTS（msvc2022_64 kit）
└─ Rust         # rustup + cargo（MSVC 工具链）
```

- 新装工具一律装到对应子目录；**不得**装进 `C:\Program Files`、`C:\Program Files (x86)`、`%LOCALAPPDATA%` 的默认位置，也不要在项目目录里解压工具链。
- 安装包原件放 `D:\Develop\Serve\Downloads\`，解压后的工具放同名子目录。
- 仓库、脚本和文档里**不写死绝对路径**：统一从环境变量 `DEV_SERVE` 解析（默认值 `D:\Develop\Serve`），命令行示例写成 `%DEV_SERVE%\Qt6\...` 或 `$env:DEV_SERVE\...`。
- 脚本找不到工具时，必须打印「期望位置 + 安装或设置方法」后退出，不得静默回退到其他盘符的旧版本，也不得擅自 `choco` / `winget` 全机器安装。
- 项目的构建产物、缓存与 `release/` 只留在项目目录，不进 `Serve` 树。
- 文档写环境要求时，同时给出「在 `Serve` 下的位置」和「机器上没有时如何装到该位置（含版本号）」。
- 需要注册为 Windows 服务的工具（如 MySQL），数据目录放 `D:\Develop\Serve\<软件>\data`，并在文档写明服务名与卸载方式。
