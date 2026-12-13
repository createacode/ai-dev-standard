# AGENTS.md

本文件是 **AI 的导航入口**。用户只会看到根 [readme.md](readme.md)；你在开始写代码前，先读本文件，再按用户需求选择对应的开发模板。

## 1. 先判断用户要做什么

| 用户需求里的信号 | 读取哪份模板 | 附加文档 |
| --- | --- | --- |
| C++、Qt、Qt6、CMake、Windows 桌面、exe | [docs/cpp/template.md](docs/cpp/template.md) | — |
| Python、PySide6、PyInstaller、Windows 桌面 | [docs/python/template.md](docs/python/template.md) | — |
| Java、Java 17、Spring Boot、jar、后端、REST API、CentOS | [docs/java/template.md](docs/java/template.md) | 模板要求生成 `docs/centos-run.md` 与 `scripts/run.bat` |
| Rust、Cargo、exe | [docs/rust/template.md](docs/rust/template.md) | — |
| Android、Kotlin、APK、安卓 10、Compose | [docs/android/template.md](docs/android/template.md) | [环境搭建](docs/android/environment.md) |
| Vue、Vue 3、TypeScript、Vite、前端、npm、nginx | [docs/vue/template.md](docs/vue/template.md) | — |
| DSH 插件、DeepSeek Harness 插件、Cordis、`cordis.patch.yml`、侧栏面板、`dsh plugin` | [docs/ts/template.md](docs/ts/template.md) | 模板 `L6.4` 是插件的安装、调试与自测方式 |

规则：

- **不要猜**。用户没说语言或交付形态，且无法从上下文判断时，先问一句。
- **不要一次读七份**。只读与当前需求匹配的一到两份，避免上下文污染。
- **多端项目读多份**。例如“Java 后端 + Android + Vue 管理端”要读三份，并保证 API 契约一致。
- 用户明确要求换技术栈时，按对应模板走；没有对应模板就说明不支持，不要硬套。

## 1.1 最终发布包（开发最后一步）

- **触发**：用户说“满意了”“可以发布”“打包最终版”“出安装包”“生成发布包”。
- **先决条件**：`L10` 验收通过；成品目录已按 `L6.7` 生成在 `build/stage/<项目名>/` 并通过检查。
- **唯一选择**：只按 [parts/final-release-inno.md](parts/final-release-inno.md) 使用 **Inno Setup** 生成最终安装包；不得改用 NSIS、WiX/MSI、MSIX、QtIFW，也不得用绿色 ZIP 代替安装包。便携 zip 与 `_setup.exe` 必须同时交付。
- **执行**：读完整规范，按其中的发布目录、`.iss` 硬性要求、构建脚本、签名、测试矩阵和验收清单执行。
- **失败**：Inno 缺失、编译失败、签名失败、测试失败时停下报告，不得伪造“已发布”。

## 1.2 更新检查（Gitee Release API）

- **触发**：任何打包成 exe、安装包或 APK 的交付物（C++ / Python / Rust / Android）。
- **唯一来源**：更新信息只从 `https://gitee.com/api/v5/repos/{owner}/{repo}/releases/latest` 获取，细则在各模板 `L6.8`；不得改用网页抓取、自建版本接口或第三方更新服务。
- **发布端**：打 tag `vMAJOR.MINOR.PATCH` → 在 Gitee 创建发行版 → 上传安装包 / APK 与 `SHA256SUMS.txt`；步骤与回查见 [parts/final-release-inno.md](parts/final-release-inno.md) 第 10 节。
- **不适用**：Java 的 jar、Vue 的 `dist/` 与 DSH 插件都通过重新部署或插件管理更新，不做客户端自更新。
- **失败**：检查不到更新只写日志，不得阻塞启动，也不得谎报“已是最新”。

## 2. 选定模板后怎么用

1. **整份读取**对应模板，不要只读 `V0 ~ V2` 或只读 `L3`。
2. 模板是固定规范，**不要修改模板文件**。
3. 需求由用户在对话里用自然语言给出，按模板的 `V0 ~ V2` 协议采集：
   - 对话里还没有需求：只回一段简短引导，不写代码；
   - 已有需求：先输出 10 行以内的“需求理解”，再按 `L7` 开始；
   - 有阻塞问题：最多问 3 个并停下；没有就直接继续。
4. 不要要求用户填表，也不要把空白 `V0 ~ V2` 回贴给用户。
5. 用户后续补充、修改、撤销需求时，以最新明确表述为准，并说明版本与交付影响。

## 3. 多端项目的硬约定

**环境**

- 本机开发工具链统一安装在 `D:\Develop\Serve\` 下（`Android` / `CPP` / `GIT` / `JAVA` / `MAVEN` / `MSVC` / `MYSQL` / `Nodejs` / `POWERSHELL` / `Python` / `Qt6` / `Rust` / `DSH` / `Downloads`），不得装到 `Program Files` 或用户默认目录；
- 仓库、脚本与文档里不写死绝对路径，统一从环境变量 `DEV_SERVE` 解析；找不到工具时报「期望位置 + 安装方法」后退出。

**技术边界**

- **MySQL 8.0+ 只属于 Java 后端**；Android 通过 Java 的 HTTPS API 访问业务数据；
- **C++、Python、Rust 的 exe 不接 MySQL，Vue 前端也不接 MySQL**；
- Android 不得直连 MySQL；Vue 不得直连 MySQL 或持有数据库凭据；
- Java 模板是服务端 jar，不是 Android 依赖；
- Android 最低 API 29（Android 10），向最新稳定版本适配；
- **C++ 只用 MSVC**（`msvc2022_64` kit + `cl.exe`），禁止 MinGW / `mingw_64` kit / MSYS2 / Cygwin；
- Vue 由用户执行 `npm install` / `npm run serve` / `npm run build`，AI **不执行任何 npm 命令**，开发阶段也不得 `npm run build`、不生成 `dist/`；
- **可自更新的只有 exe 与 APK**：C++ / Python / Rust / Android 必须接入 Gitee Release 更新检查（`L6.8`），Java 与 Vue 通过部署更新，不加自更新；
- **DSH 插件不接数据库**：运行时状态写 `<DSH_HOME>/<包名>/`；不 `import` `@deepseek-ai/*`，服务只从 `ctx` 取；不做自更新，更新走 DSH 插件管理；`lib/` 与 `client.js` 必须由 `npm run build` 真实生成；
- Java / Rust / Android / Vue 的接口字段、错误码、分页、鉴权必须一致；以 Java 模板要求生成的 `docs/api.md` 为契约源（这是目标项目里的文档，不是本仓库文件）。

**交付形态**

- 项目根必须有 `release/`，成品压缩包命名 `<软件名>_v<版本>_<平台标签>_<YYYYMMDD>.zip`（如 `HikPlanTool_v1.4.0_win-x64_20261209.zip`），平台标签为 `win-x64` / `jar` / `apk` / `dsh-plugin`；
- 压缩包内**只允许一层目录**，目录名就是项目名，解压即得成品；`release/` 下同时有 `SHA256SUMS.txt`；Vue 默认不打包，用户自行构建；
- `release/` 只放最终交付物（zip、`_setup.exe` / APK、`SHA256SUMS.txt`、`RELEASE-NOTES.md`）；打包前的成品目录在 `build/stage/<项目名>/`，属构建中间产物，不入库；
- 根 `README.md` 面向使用者做宣发：标题、主界面截图（`docs/images/main-ui.png`）、3~5 个卖点、三步开始、下载与更新、FAQ；**不得出现开发语言、框架、构建命令**；
- `docs/readme.md` 介绍项目，`docs/develop-readme.md` 写详尽开发文档（环境、构建、测试、打包、排错、踩坑），两份都不得写成营销页。

**版本与提交**

- 版本格式 `MAJOR.MINOR.PATCH`，唯一真源是项目内的版本文件（本仓库为根 `VERSION`）；
- 若为 Git 仓库，每次会话结束按实际改动升版本，提交信息 `vMM.DD-N 简要描述`（`N` 为当日第几次提交），随后 `git push` 到远端；只升版本号时不重新构建、不重新打包；
- 推送失败要如实报告，不得声称已推送。

## 4. 文档地图

| 路径 | 用途 |
| --- | --- |
| [readme.md](readme.md) | 面向使用者的产品介绍、快速开始、FAQ |
| [VERSION](VERSION) | 语义化版本唯一真源 |
| [docs/readme.md](docs/readme.md) | 面向开发者的文档索引与仓库结构速览 |
| [docs/develop-readme.md](docs/develop-readme.md) | 开发、构建、校验、测试、发布说明 + 变更记录 |
| [docs/license.md](docs/license.md) | 许可范围说明 |
| [docs/examples/conversation.md](docs/examples/conversation.md) | 对话式需求示例 |
| [docs/android/environment.md](docs/android/environment.md) | Android 编译环境 |
| [parts/final-release-inno.md](parts/final-release-inno.md) | 最终发布包规范（Inno Setup）与 Gitee 发行版发布端 |
| `docs/<语言>/template.md` | 七份可直接使用的 AI 提示词（生成物，不要手改） |
| [scripts/rules.json](scripts/rules.json) | 校验规则与中文关键词的唯一配置源 |
| [scripts/build-templates.ps1](scripts/build-templates.ps1) | `parts/` → `docs/<语言>/template.md` |
| [scripts/check-templates.ps1](scripts/check-templates.ps1) | 按 `rules.json` 校验全仓库 |
| [tests/run-tests.ps1](tests/run-tests.ps1) | 生成器与校验器的自动化测试 |
| [.github/workflows/verify.yml](.github/workflows/verify.yml) | CI：生成同步 + 校验 + 测试 |
| `cache/screenshots/` | 界面截图 |
| `cache/images/` | 图片、图标、照片 |
| `cache/diagrams/` | 架构图、流程图、示意图 |
| `cache/videos/` | 演示视频 |

## 5. 维护本仓库时

- 模板源在 `parts/`，生成物在 `docs/<语言>/template.md`；
- **不要手改生成物**，改 `parts/` 后运行 `scripts/build-templates.ps1`；
- 公共规则只在 `parts/common/` 写一份；需要按语言分叉时用 `@@if desktop` / `@@else` / `@@endif`，不要复制出第二个文件；
- 校验规则、语言名单、中文关键词只改 `scripts/rules.json`，不要改脚本里的硬编码；
- 运行 `scripts/check-templates.ps1` 与 `tests/run-tests.ps1`；
- 升版本时同时改 `VERSION` 与本文件「变更记录」顶部条目，两者必须一致（校验脚本会检查）；
- 变更记录写在 [docs/develop-readme.md](docs/develop-readme.md) 的「变更记录」，不再单独维护 `CHANGELOG.md`；
- 最终发布包规范是 `parts/final-release-inno.md`，它是独立规范，不参与七份模板的 `@@include` 拼接；
- 新文档放 `docs/`，新资源放 `cache/` 对应子目录；不要把文档、代码、截图混在根目录。

## 6. 禁止事项

- 禁止把文档写到 `docs/` 之外（根 `readme.md`、`AGENTS.md`、`LICENSE` 与 `parts/` 下的规范源文件除外）；
- 禁止把截图、图片、视频直接丢在 `cache/` 根目录；
- 禁止编造模板里不存在的文件、命令或版本；
- 禁止声称执行过未执行的命令；没有环境时标注“未验证”；
- 禁止忽略用户明确提出的需求或 `V2` 覆盖项。

## 7. 最短路径

- 用户说“做个 C++ 桌面工具”：读 `docs/cpp/template.md`；
- 用户说“做个 Java 后端给安卓用”：读 `docs/java/template.md`，必要时再读 `docs/android/template.md`；
- 用户说“做个 Vue 管理后台”：读 `docs/vue/template.md`，提醒用户自行 `npm run serve` / `npm run build`；
- 用户说“做个安卓 App”：读 `docs/android/template.md`，需要配环境时再读 `docs/android/environment.md`；
- 用户说“给 DSH 写个插件 / 加个侧栏面板”：读 `docs/ts/template.md`，安装与自测按模板 `L6.4`；
- 用户说“满意了/可以发布/打包最终版”：读 `parts/final-release-inno.md`，按规范生成 Inno Setup 安装包。
