# 开发与维护指南

> 面向本仓库的维护者。产品介绍见根 [readme.md](../readme.md)，文档索引见 [docs/readme.md](readme.md)，AI 导航见 [AGENTS.md](../AGENTS.md)。

## 1. 环境要求

- Windows 10 / 11；
- Windows PowerShell 5.1 或 PowerShell 7+；
- 不依赖任何外部模块或包；
- 执行策略允许运行本地脚本，或显式使用 `-ExecutionPolicy Bypass`；
- 开发工具链统一放在 `D:\Develop\Serve\` 下（见 §10）。

## 2. 仓库结构

```text
develop/
├─ VERSION                      # 语义化版本唯一真源（vX.Y.Z）
├─ AGENTS.md                    # 面向 AI：按语言选择模板
├─ readme.md                    # 面向使用者：产品介绍
├─ docs/
│  ├─ readme.md                 # 面向开发者：文档索引（只放索引，不重复规则）
│  ├─ develop-readme.md         # 面向开发者：本文件（开发指南 + 变更记录）
│  ├─ license.md                # 许可范围说明
│  ├─ examples/
│  │  └─ conversation.md        # 对话式需求示例
│  ├─ cpp/template.md
│  ├─ python/template.md
│  ├─ java/template.md
│  ├─ rust/template.md
│  ├─ android/
│  │  ├─ template.md
│  │  └─ environment.md         # Android 编译环境
│  ├─ vue/template.md
│  └─ ts/template.md            # TypeScript / DSH 插件
├─ parts/                       # 模板源与最终发布规范
│  ├─ common/                   # 七份模板共用的段落（含条件片段）
│  ├─ <语言>.md                 # 七份语言模板源
│  └─ final-release-inno.md     # 最终发布包规范（不参与拼接）
├─ scripts/
│  ├─ build-templates.ps1       # parts/ → docs/<语言>/template.md
│  ├─ check-templates.ps1       # 按 rules.json 做全部校验
│  └─ rules.json                # 校验规则、语言名单、中文关键词
├─ tests/
│  └─ run-tests.ps1             # 本仓库自动化测试
├─ cache/                       # screenshots / images / diagrams / videos
├─ .github/workflows/verify.yml # CI：生成同步 + 校验 + 测试
├─ LICENSE
├─ .gitignore
└─ .gitattributes
```

所有给人看的文档放 `docs/`；根目录只保留用户向 `readme.md`、AI 导航 `AGENTS.md`、`VERSION` 与许可证。`parts/final-release-inno.md` 是唯一放在 `parts/` 下的规范文档，不参与七份模板的拼接。

## 3. 生成机制

`parts/cpp.md`、`parts/python.md`、`parts/java.md`、`parts/rust.md`、`parts/android.md`、`parts/vue.md`、`parts/ts.md` 中，单独一行写：

```text
@@include common/usage.md
```

生成时递归展开为 `parts/common/usage.md`，输出到 `docs/<语言>/template.md`。

### 3.1 条件片段（一条规则只写一份）

七份模板分两种形态：**desktop**（C++ / Python：exe、安装包、托盘、单实例）与 **generic**（Java / Rust / Android / Vue / TS 插件）。同一规则在两边措辞不同，但**只维护一份文件**，用条件块分叉：

```text
@@if desktop
窗口标题、托盘提示、关于对话框必须带版权后缀。
@@else
应用标题、页面标题、接口版本信息必须带版权后缀。
@@endif
```

- 指令可独占一行，也可写在段落里：`核心功能、@@if desktop必须的系统能力@@else使用方或运行环境@@endif、交付形态`；
- 支持嵌套，`@@else` 可省略；
- 展开时会消掉只有指令的那一行，并把跳过分支产生的连续空行压成一个，生成物不会出现空行堆积；
- 未知 profile、缺 `@@endif`、多余的 `@@else` 都会让生成直接失败，不会产出半成品。

profile 由 `scripts/build-templates.ps1` 的 `$sources` 指定：`cpp`、`python` 为 `desktop`，其余为 `generic`。

### 3.2 生成规则

- 路径相对于 `parts/`；
- 检测循环引用与缺失片段，出错直接终止；
- 输出统一 UTF-8（无 BOM）、LF 换行；
- 生成结果与 `docs/*/template.md` 不一致时，`-Check` 返回非零；
- 只允许引用 `parts/` 下的文件；
- 有生成物但没有源（语言已删除）时，`-Check` 报 `Stale generated directory`；
- 另有第 8 份 `parts/final-release-inno.md`（最终发布规范），不参与上述生成与 `@@include` 拼接。

## 4. 编辑流程

1. 改公共规则：编辑 `parts/common/*.md`（只有一份，需要分叉用 `@@if`）；
2. 改语言专属规则：编辑 `parts/<语言>.md`；
3. 改校验规则或语言名单：编辑 `scripts/rules.json`；
4. 生成：`scripts/build-templates.ps1`；
5. 校验：`scripts/check-templates.ps1`；
6. 测试：`tests/run-tests.ps1`；
7. 更新本文件「变更记录」顶部条目，并让 `VERSION` 与之一致；
8. 提交并推送（见 §9）。

不要直接改 `docs/*/template.md`，下次生成会被覆盖。

## 5. 校验脚本检查什么

`scripts/check-templates.ps1` 本身是通用断言，**所有清单与中文关键词都在 `scripts/rules.json`**。当前覆盖 15 类：

1. `docs/*/template.md` 是否与 `parts/` 同步，是否有残留 `@@` 指令；
2. `V0 ~ V2`、`L0 ~ L11` 章节是否齐全，`L1.1`、`L6.5` 等交叉引用是否有对应小节；
3. 占位符是否只有 `{{AUTHOR}}`、`{{YYYY.M}}`、`{{SOFTWARE_NAME}}`、`{{VERSION}}`；
4. 对话式需求协议：自然语言、需求理解、无需求引导；旧「先填需求」写法必须消失；
5. 面向使用者的 README 规则、`docs/develop-readme.md` 引用、过期年月与写死版权年月；首页「当前版本」必须等于 `VERSION`，版权行必须是「首个发布年月 - 最新年月」区间，且首页**不得出现图片**（`<img>` 或 `![`），必须保持纯文本可读；
6. 验收清单数量（≥20）、行尾空白、超长行；
7. 各语言交付特征标记：C++ 必须有 MSVC 与「禁止使用 MinGW」，Java 17 / jar，Rust / Cargo，Android / minSdk 29 / apksigner，Vue 的「开发阶段不执行 `npm run build`」，TS 插件的 DSH 契约与 `tsc`；
8. 数据库边界：C++、Python、Rust、Vue、TS 插件不得出现 `sqlx`、`jdbc:mysql`、`mysql://` 等依赖特征（环境目录里出现 `MYSQL` 不算违规）；
9. UI 模板必须包含「现代化设计、简洁大气、核心功能操作区、骨架、过渡」，以及「浅色主题」「抽屉」（日志抽屉、面板浅色）；
10. 四份可自更新模板必须有 Gitee Release 检查（`L6.8`、`releases/latest`、`browser_download_url`），Java / Vue / TS 插件不得出现 `gitee.com/api/v5`；
11. Vue 的「不执行 npm / 开发阶段不 build」与 TS 插件契约、禁止自更新、禁止 `import … @deepseek-ai/`；
12. **跨模板产品规则**（`rules.json` 的 `crossRules`，7 条）：`D:\Develop\Serve` 环境约定、`release/` + `SHA256SUMS.txt` 交付压缩包、根 README 宣发版面与主界面截图位、会话版本提交（`vMM.DD-N` + `git push` + 不重新构建）、压缩包单层目录、项目根 `app.ico` 且未提供时自行生成、托盘悬浮提示只写中文名（用 `mustNotContain` 禁止旧写法回潮）；
13. Android 环境指南的步骤总览与正文编号是否一致、是否引用已删除脚本；
14. 本地链接是否可打开、必需文件是否齐全、重复片段是否已删除、旧路径是否残留、根目录是否只有允许的 Markdown；
15. **版本一致性**：`VERSION` 必须是 `X.Y.Z`，且与「变更记录」顶部条目的版本号一致。

校验失败时按 `[FAIL]` 行修复，不要通过删检查项来"通过"。

## 6. 自动化测试

```powershell
powershell -ExecutionPolicy Bypass -File tests/run-tests.ps1
```

测试覆盖 18 项：

1. `docs/*/template.md` 与 `parts/` 同步；
2. 完整仓库校验通过；
3. 仓库布局齐全（`VERSION`、`rules.json`、新增公共片段、CI 工作流、`-generic` 片段已删除）；
4. 生成物被手工改动会被拒绝；
5. 缺少 `L11` 章节会被拒绝；
6. 删除 C++ 模板的 Gitee 更新检查片段会被拒绝；
7. 删除 TS 插件模板的 `window.__ModuleLoader__` 契约会被拒绝；
8. 旧的「先填需求」写法会被拒绝；
9. 条件块不平衡会被拒绝（生成直接失败）；
10. 未知 profile 会被拒绝；
11. 环境约定丢失会被拒绝——该用例会把 `parts/` 整棵树里的 `D:\Develop\Serve`、`DEV_SERVE` 替换掉再校验，因为片段经 `common/usage.md` 进入所有模板，只改一个文件不足以触发失败；
12. `VERSION` 与变更记录不一致会被拒绝；
13. 删掉 Vue 的「开发阶段不执行 `npm run build`」会被拒绝；
14. 删掉 C++ 的「禁止使用 MinGW」会被拒绝；
15. 首页「当前版本」与 `VERSION` 不一致会被拒绝（把 `v<VERSION>` 换成 `v0.0.0`）；
16. 首页版权只写单个年月会被拒绝（把 `2026.09 - 2026.12` 缩成 `2026.12`）；
17. 首页插入图片会被拒绝（追加 `<img>` 后校验失败）；
18. 托盘提示退回「同主窗口标题」会被拒绝（`mustNotContain` 规则生效）。

新增负例时遵循同一模式：`New-Sandbox` 复制仓库 → 在副本里做**最小破坏** → 断言 `ExitCode -ne 0` 且 `Output` 命中预期规则名 → `Remove-Sandbox`。测试脚本必须保持 ASCII-only，中文断言用 `[char]0x....` 拼。

调试时保留临时沙箱：

```powershell
powershell -ExecutionPolicy Bypass -File tests/run-tests.ps1 -KeepTemp
```

测试会在 `%TEMP%` 下复制一份仓库，在副本里做破坏性验证，不会改动当前工作区。

CI 在 `.github/workflows/verify.yml`，Windows runner 上依次跑生成同步、校验、测试；Gitee 侧可用 Gitee Go 新建流水线，执行同样三条命令。

## 7. 新增一门语言模板

1. 复制现有模板（如 `parts/cpp.md`）为 `parts/<语言>.md`；
2. 改语言专属段落：L0、L2、L3、L4、L5、L6、L7~L9、L10/L11 的语言专项项；
3. 保留 `@@include common/*` 引用，公共规则不要复制粘贴；
4. 在 `scripts/build-templates.ps1` 的 `$sources` 里加一项，并指定 profile（`desktop` / `generic`）；
5. 在 `scripts/rules.json` 的 `templates` 里加一项（文件、源、profile、标记），必要时加入 `uiTemplates` / `noDatabaseTemplates` / `updateCheckTemplates` / `requiredFiles`；
6. 在 `AGENTS.md` 的语言映射表、根 `readme.md` 的模板表、`docs/readme.md` 的文档表里各加一行；
7. 运行生成、校验、测试。

## 8. 文档与资源约定

- 根 `readme.md`：面向使用者，产品介绍、价值、快速开始、FAQ，不写内部实现，**不出现开发语言与构建命令**；**用文字排版，不放图片**——图片对模型是不透明节点，读不到内容，首页信息必须能被 AI 直接读到；
- `AGENTS.md`：面向 AI，按用户需求语言选择对应模板，不写产品文案；
- `docs/readme.md`：只做索引与分工，不重复规则细节；
- `docs/develop-readme.md`：面向开发者，环境、构建、校验、测试、发布、排错 + 变更记录；
- `docs/<语言>/template.md`：生成的 AI 提示词，不要手改；
- `docs/examples/conversation.md`：对话式需求示例；
- `docs/android/environment.md`：Android 编译环境指南；
- `docs/license.md`：许可范围说明；
- `parts/final-release-inno.md`：Windows 桌面程序最终发布包规范（Inno Setup），不参与模板拼接；
- `cache/screenshots/`：界面截图；`cache/images/`：图片、图标；`cache/diagrams/`：架构图、流程图；`cache/videos/`：演示视频。

不同资源必须放进对应子目录，不要把文档、代码、截图混在 `cache/` 根目录。

生成软件的文档分工同样固定：根 `README.md` 按「宣发固定版面」（标题 → 主界面截图 → 卖点 → 功能与场景 → 三步开始 → 下载与更新 → FAQ），`docs/readme.md` 介绍项目，`docs/develop-readme.md` 写详尽开发手册；测试按语言标准放置（Java `src/test/java`、Rust `tests/`、Android `app/src/test` 与 `app/src/androidTest`、Vue `tests/unit/`、DSH 插件 `test/`）。

## 9. 版本与发布

版本采用语义化版本 `MAJOR.MINOR.PATCH`，唯一真源是根 [`VERSION`](../VERSION)；「变更记录」顶部条目的版本必须与它一致（校验脚本会拦）。

1. 按改动性质升 `PATCH`（修复）/ `MINOR`（新增）/ `MAJOR`（破坏性）；
2. 更新 `VERSION` 与本文件「变更记录」顶部条目（标题格式 `### X.Y.Z — YYYY-MM-DD`）；
3. 运行生成、校验、测试；
4. 提交，提交信息格式 `vMM.DD-N 简要描述`（`MM.DD` 为当天月日，`N` 为当天第几次提交）：

```powershell
git add -A
git commit -m "v12.10-1 修复重复片段并新增打包与环境规则"
```

5. 推送：`git push`。推送失败（无凭据、网络不可达、远端拒绝）要如实报告，不得声称已推送；
6. 里程碑版本打 tag：`git tag -a vX.Y.Z -m "vX.Y.Z"` 并推送 tag。

只升版本号、不改代码或文档内容时：只提交 `VERSION` 与「变更记录」，不重新生成、不重新打包。

### 9.1 最终发布包（Inno Setup）

软件开发完成、`L10` 验收通过后：

1. 按 `L6.7` 在 `build/stage/<SOFTWARE_NAME>/` 生成成品目录（构建中间产物，不入库），并压缩成 `release/<SOFTWARE_NAME>_v<VERSION>_win-x64_<YYYYMMDD>.zip`（解压后单层项目名目录，见模板 `L6.7.1`）；
2. 在生成的软件中提供 `installer/<软件名>.iss` 与 `scripts/build-installer.ps1`；
3. 默认当前用户安装（`PrivilegesRequired=lowest`），安装到 `{localappdata}\Programs\<软件名>`；
4. 输出 `release/<SOFTWARE_NAME>_v<VERSION>_win-x64_<YYYYMMDD>_setup.exe`；
5. 生成 `release/SHA256SUMS.txt`（同时覆盖 zip 与安装包）与 `release/RELEASE-NOTES.md`；`release/` 里只放这些最终交付物，不放成品目录；
6. 对外发布必须代码签名，并通过安装 / 启动 / 卸载 / 升级测试；
7. 发布到 Gitee 发行版：打 tag `vMAJOR.MINOR.PATCH`，上传安装包与 `SHA256SUMS.txt`，再回查 `releases/latest`，确认客户端能发现新版本（见规范第 10 节）。

完整要求、`.iss` 骨架、签名、测试矩阵与验收清单见 [parts/final-release-inno.md](../parts/final-release-inno.md)。这是 Windows 桌面程序的唯一最终安装器选择，不要改用 NSIS、WiX/MSIX、QtIFW 或绿色 ZIP。

## 10. 编码与格式约定

- `.ps1` 脚本保持 **纯 ASCII**：Windows PowerShell 5.1 会按 ANSI 解析无 BOM 脚本，中文字符串会导致语法错误或乱码；需要中文时放进 `.md` 或 `rules.json`。
- `scripts/rules.json` 用 UTF-8（无 BOM）保存，中文关键词直接写原文，便于 review；脚本只做通用断言。
- `.md` 使用 UTF-8（无 BOM）、LF 换行；`.gitattributes` 已统一。
- 不在模板里写死当前年月；用 `{{YYYY.M}}`，由生成或发布时取值。
- 不直接改 `docs/*/template.md`；所有修改先进 `parts/`。
- 本仓库的测试代码统一放 `tests/`；生成软件的测试按语言标准放置。
- 不在脚本里写开发机绝对路径；工具链位置从 `DEV_SERVE` 解析（默认 `D:\Develop\Serve`）。
- 所有文档放 `docs/`，所有资源放 `cache/` 的类型子目录；`parts/final-release-inno.md` 是唯一例外。

## 11. 常见排错

| 现象 | 原因 | 处理 |
| --- | --- | --- |
| `Missing ')'` / 花括号报错 | `.ps1` 里有中文，5.1 按 ANSI 解析 | 把脚本改回纯 ASCII，中文放 `.md` 或 `rules.json` |
| `Get-Content` 读中文乱码 | 5.1 默认按 ANSI 读取 | 加 `-Encoding UTF8`，或用 .NET `ReadAllText(..., UTF8)` |
| 生成物首行有奇怪字符 | 源文件带 BOM | 保存为 UTF-8 无 BOM |
| `-Check` 提示 out of date | 改了 `parts/` 没重新生成 | 运行 `scripts/build-templates.ps1` |
| 生成报 unknown profile | `@@if` 写了不存在的 profile | 只用 `desktop` 或 `generic` |
| 生成报 unclosed `@@if` | 条件块少写了 `@@endif` | 补齐 `@@endif`，可嵌套但必须配对 |
| 校验报 `rule 'xxx' is not implemented` | 新规则只写进一份模板 | 按 `rules.json` 的 `crossRules` 补齐所有模板 |
| 校验报 VERSION 与变更记录不符 | 只改了 `VERSION` 没加条目 | 在「变更记录」顶部加 `### X.Y.Z — 日期` |
| 校验报链接不存在 | 相对路径写错 | 按文件所在目录解析，修正链接 |
| 测试留下临时目录 | 用了 `-KeepTemp` | 手动删除 `%TEMP%\develop-tests-*` |
| 脚本无法执行 | 执行策略限制 | 加 `-ExecutionPolicy Bypass` |

## 12. 维护清单

- [ ] 只改 `parts/`，不直接改 `docs/*/template.md`
- [ ] 公共规则只有一份；分叉用 `@@if`，没有复制出 `-generic` 文件
- [ ] 校验规则只改 `scripts/rules.json`
- [ ] 已运行 `build-templates.ps1`
- [ ] 已运行 `check-templates.ps1`
- [ ] 已运行 `tests/run-tests.ps1`
- [ ] `VERSION` 与「变更记录」顶部条目一致
- [ ] 根 `readme.md` 仍是产品介绍，技术细节在 `docs/`
- [ ] `AGENTS.md` 的语言映射与环境 / 交付硬约定仍准确
- [ ] 文档在 `docs/`，资源在 `cache/` 子目录
- [ ] 最终发布包规范 `parts/final-release-inno.md` 未被误改
- [ ] 四份可自更新模板保留 `L6.8`，Java / Vue / TS 插件未混入 Gitee API
- [ ] Vue 模板仍是「不执行 npm / 开发阶段不 build」，TS 插件五项契约都在
- [ ] 新增规则（`Serve` 环境、`release/` 压缩包、宣发版面、会话版本提交）七份模板都覆盖
- [ ] 本仓库测试仍在 `tests/`；生成软件按语言标准

---

## 变更记录

> 历史条目中的旧路径与旧规则仅作记录；当前规则以本文件上半部分与最新条目为准。
> 版本自 `1.0.0` 起改用语义化版本 `MAJOR.MINOR.PATCH`；此前的 `YYYY.MM.N` 日期版本仅作历史记录。

### 1.5.3 — 2026-12-11

#### 修正使用方式的描述错误

- 首页用法整节改为真实流程：**整套文档放进 `项目根/docs/develop/`**，由 `AGENTS.md` 按需求自动定位到 `docs/<路线>/template.md`；不再教用户"复制一份 .md 到项目根并改名"，那是错的——本项目的文档集靠 `AGENTS.md` 做入口，`AGENTS.md` 与 `docs/` 的相对位置决定所有内部路径，单拿一份文件会让链接与约定全部失效。
- 第二步指令改为"先读 `docs/develop/AGENTS.md`，由它判断该用哪一份规范，再整份读取对应模板"，并说明多端项目会同时读多份、接口保持一致。
- 同步修改：海报标签「一份规范」→「一套文档」；七条路线引导句改为"读哪份由 `AGENTS.md` 判断"；「现在开始」四步重排；FAQ 多端条目改为由 `AGENTS.md` 同时读多份；补一句"有现成图标把 `app.ico` 放项目根"。
- 需求示例由软换行改为列表（GitHub 引用块内软换行会合并成一段，原写法丢了分行）。

### 1.5.2 — 2026-12-11

#### 修正首页与模板不符的事实错误

- 「12 层交付标准」改为「**12 章固定要求**」，并逐章对齐模板真实结构 `L0`~`L11`：总则、版本与版权、任务目标、技术约束、应用行为、工程结构、日志·配置·文档·部署、开发步骤、输出格式、交付物、验收清单、禁止事项。原文自拟的 12 个"层"（目录命名、数据接口、会话版本提交等）与模板章节对不上，属事实错误。
- 用法第一步写清源文件与动作：从 `docs/<路线>/template.md` 整份粘贴到项目根并改名为 `AI-交付规范.md`；原文「从 docs/ 里选一份」含糊——`docs/` 根目录下并没有模板文件，模板都在子目录里，也没说需要改名。
- 「现在开始」第 4 步删去指向 `parts/final-release-inno.md` 的链接：`parts/` 是仓库的构建源片段目录，不是给使用者读的成品文档；改为引用规范内 `L6` 的打包与发布要求。
- 全文"层"统一为"章"；目录树去掉行内注释（CJK 与等宽字体混排无法对齐），改为树下列条目说明。

### 1.5.1 — 2026-12-11

#### 首页措辞与版面修订

- 语气从"强制约束"改为"标准施工"：`写死的执行规范` → `按统一标准施工的工程规范`；`硬性要求 / 红线 / 不能糊弄` → `可对照的标准 / 标准写在明处`；`必须 / 禁止` → `明确标准`；`一层都不许漏` → `一层都不缺`；给 AI 的指令由"不得简化"改为"请逐条落实，不要简化"；FAQ 与「施工依据」段同步换词。
- 四维表由三列改两列（`它怎么做到` / `落在哪一层`），维度名加粗并入首列：原三列在 900 px 下第一列被压到一字一行，无法容纳"维度""专业"这类两字词。
- 微调定义段语病：`不是比喻` → `这不是一个比喻`；`你一眼对得上` → `一眼就能对上`。

### 1.5.0 — 2026-12-11

#### 首页重写

- 标题由「AI 开发指令模板库」改为「**AI 成品软件交付规范**」：原题没有回答"AI 开发什么"，新题直接指向交付物——成品软件，副标落成"交回一套能安装、能运行、能验收的成品软件"。
- 主标改为「你只管说清需求 / 剩下的交给标准」，一句话说清分工；海报区保留定位行、副标、四行小字、七个流程胶囊、收尾行，全文字排版、无图片。
- **新增「先说清楚：它到底是什么」**：先给定义（一份给 AI 照着施工的交付规范），再用四维表把专业 / 规范 / 完整 / 成品逐项落到具体层，补一段"框架是定出来的，不是画出来的"，并用三条"不是"（不是代码库、不是提示词、不是教程）排掉误会。
- **新增「12 层交付标准」表**：逐层写清管什么、漏了会怎样，让"完整"可见、可核对。
- **重写优势节**「优势：你只需要专注自己的需求」：先讲清真正累的是几百个工程决策，再用 8 行对照表（平时要你自己定 / 规范里已经定好）说明省在哪，收束到"省下摸索的时间、叮嘱的口舌、扯皮的力气"。
- **新增「你最后拿到的，是一套完整成品」**：9 行交付物清单（安装包、运行目录、双份文档、测试记录、构建脚本、校验值、发布说明、验收清单），把"成品"这个词落到实处。
- **重写「怎么用」**：三步（整份放进项目根 → 发一条固定指令 → 用自然语言说需求），补可复制的指令原文、目录放置示意与需求示例，并说明 AI 的六步执行流程与用户只需做的两件事。
- **新增「从头到尾走一遍」**：以「定时关机」为例，用表格串起复述需求 → 搭骨架 → 做界面 → 写实现 → 跑测试 → 打包 → 自检，并列出最终到手的东西。
- 七条路线表由四列改三列（交付形态 / 最后拿到什么·适合谁 / 规范），避免列宽挤压；页脚改为「开发者」「许可与仓库」两行，避免长链接折行。
- 全文 313 行、约 7.8 千字符（上一版 180 行），去掉空泛句，只留可验证的描述。

### 1.4.0 — 2026-12-11

#### 新增

- 公共片段 `parts/common/l4-ui.md`，统一五份有界面的模板（C++、Python、Vue、Android、TS）的 UI 规范：现代化设计、简洁大气、核心操作区突出；**浅色主题为默认**，用户明确要求才做暗色，不得自作主张加主题开关；**日志以抽屉呈现**（侧边滑出、默认收起、浅色面板、级别筛选、搜索、复制、打开日志目录）；加载过渡与骨架屏。
- 图标规则补齐到所有产出物：C++ / Python 改为「用户提供 `app.ico` 就原样用，**未提供则自行生成**」，并明确必须覆盖 exe 文件、主窗口、任务栏、系统托盘；Rust 增加 exe 图标（`build.rs` + `winres`）；Android 增加自适应启动图标（由 `app.ico` 导出各密度）；Vue 增加 `favicon.ico` 与品牌位一致性。
- 托盘悬浮提示新规：**只写中文软件名**，不带版权后缀、英文名、版本号；同步修改 `L4.5`、`usage` 硬约束第 3 条、`L1.3` 适用范围（托盘已移出）与 `L10` 验收项。

#### 校验

- `uiPhrases` 增加「浅色主题」「抽屉」，五份 UI 模板缺一即失败。
- `crossRules` 新增 `app-icon`（C++/Python/Rust 必须有 `app.ico` 且写明「未提供时自行生成」）与 `tray-tooltip`；校验器首次支持 `mustNotContain`，用于封堵「托盘提示：同主窗口标题」回潮，规则总数 5 → 7。
- `requiredFiles` 登记 `parts/common/l4-ui.md`；测试 17 → 18 项（新增托盘旧写法负例）。

#### 首页

- 「先说清楚：它不是代码」→「**它不是代码，是写进条款的规范**」：补上"它是什么"，强调看得见、摸得着、可逐条核对，不再停在否定句上。
- 「同样的需求，两种交付」→「**省心在哪：两种交付，两种体验**」，并写明"一次拿到完整、全面、能验收的成品"。
- 删掉「你不需要先成为懂行的人」（有贬低读者之嫌），改为「**你的重心只管放回需求上**」，把框架与标准交给模板。

### 1.3.1 — 2026-12-11

#### 改进

- 首页「同样的需求，两种交付」升级为「**省心在哪**：同样的需求，两种交付」：补引导段——行业通用做法已经备好，你不需要先成为懂行的人，也不用逐条讲给 AI；表头改为「用这套模板：不用你操心」；右列每格统一成「事实 + 省心点（——不用你…）」；表后加一句「省下的是三样东西」收束。
- 「先说清楚：它不是代码」里原先枚举「目录 / 版本 / 日志 / 安装包」，与新引导段撞车，改为「能被逐条执行的规矩——该有哪些目录、每个文件写到什么程度、什么算做完」，把重点落在「完成度高、可直接执行」。

### 1.3.0 — 2026-12-11

#### 变更

- 根 `readme.md` 去掉主视觉图片，改为**等效的纯文字海报**：定位小字 → 两行主标题（`<h2>` + `<br>`）→ 两行副标 → 七个流程胶囊（`<kbd>`）→ 收尾行。版面的顺序、层级与信息量不变，图片里的每个字都变成可被 AI 直接读到的文本。
- 删除 `docs/images/readme-hero.svg`：图片对 AI 是不透明节点，读不到任何内容；首页的价值主张与流程必须能被 AI 读到。
- 图片版式不适合本仓库：本项目没有软件界面，`L6.3` 的「主界面截图」面向的是**生成出来的软件**，它们仍需真实截图。

#### 新增

- `rules.json` 新增 `readmeImagePattern`，`check-templates.ps1` 断言根 `readme.md` 不得出现 `<img>` 或 `![` 图片语法，防止首页再被塞进图片。
- 新增负例「首页插入图片会被拒绝」。

### 1.2.0 — 2026-12-11

#### 新增

- `rules.json` 新增 `readmeVersionLabel` 与 `readmeCopyrightPattern`；`check-templates.ps1` 在 README 检查段新增两条断言：首页「当前版本」必须等于 `VERSION`，版权行必须是「首个发布年月 - 最新年月」区间。首页版本号与版权区间不再靠人记。

#### 修复

- 根 `readme.md` 的「下载与更新」仍写 `v1.0.0`，与 `VERSION` 已升到 `1.1.0` 不一致——已改为随版本同步，并由此补上校验，防止再退化。
- 版权行由单个「当月」改为区间 `2026.09 - 2026.12`（首个提交 2026-09，最新版 2026-12）。
- 卖点区 2×2 栅格的编号错位（横向读成 01、03、02、04）：去掉序号，改为「粗体主张 + 一句解释」，表头按「立刻能感受到 / 越用越省事」分组。

#### 改进

- 首页文案整体改写为宣发腔：标题副标改为「把工程标准先定死，剩下的交给 AI 干完」，各节去掉说明书式铺陈，改用短句、对照与场景；「七条路线」的「最后拿到」一列改成用户真正拿到手的东西（安装包 / 应用 / 网站 / 插件包）。
- 去掉「要接数据库」这类实现细节措辞（`L6.3` 禁止首页出现数据库等技术词），改为「要存业务数据」。

### 1.1.0 — 2026-12-10

#### 新增

- 根 `readme.md` 按 `L6.3` 固定版面重写为落地页：居中标题与一句话价值主张、主视觉、四宫格卖点、七条路线选型表、三步开始、下载与更新、FAQ、「现在开始」CTA；段落控制在 3 行内，节间统一 `---` 分隔。
- `docs/images/readme-hero.svg`：手写矢量主视觉（1200×460，纯形状与文字、无外部依赖、无脚本），**不是**软件运行截图；接入真实截图时替换为 `docs/images/main-ui.png`。

#### 改进

- 首页文案改为交付形态导向（桌面安装包 / 手机应用 / 网站 / 插件包），根 `README.md` 不再出现开发语言、框架、打包工具与数据库名称，技术细节全部下沉到 `docs/readme.md`。
- 卖点区用原生 Markdown 表格做 2×2 栅格，表头按「立刻能感受到 / 越用越省事」分组，保证边框与内边距在各平台一致，不依赖会被清洗的 HTML 样式。

### 1.0.0 — 2026-12-10

#### 破坏性变更

- 版本口径改为语义化版本：新增根 `VERSION`（`1.0.0`）作为唯一真源，校验脚本检查它与「变更记录」顶部条目一致；原 `YYYY.MM.N` 日期版本只保留在历史条目里。
- 模板片段结构调整：删除 `usage-generic`、`v0-v1-v2-generic`、`l1-version-generic`、`l6-3-docs-generic`、`l6-6-version-txt-generic`、`l11-items-generic` 六份重复片段，改为单文件 + `@@if desktop|generic`；`build-templates.ps1` 支持条件展开、空行归一与未知 profile 报错。
- 交付形态统一：可打包产物一律落到项目根 `release/`，压缩包命名 `<软件名>_v<版本>_<平台标签>_<YYYYMMDD>.zip`，解压后只允许一层项目名目录（新增公共片段 `l6-7-zip.md`，即 `L6.7.1`）。

#### 新增

- `parts/common/env-paths.md`：开发工具链统一装在 `D:\Develop\Serve`（Android / CPP / GIT / JAVA / MAVEN / MSVC / MYSQL / Nodejs / POWERSHELL / Python / Qt6 / Rust / DSH / Downloads），路径从 `DEV_SERVE` 解析，禁止写死盘符。
- `L1.5 仓库项目的会话版本提交`：每次会话结束按语义化版本升号，提交信息 `vMM.DD-N 简要描述`，随后 `git push`；只升版本号时不重新构建、不重新打包。
- 根 `README.md` 固定宣发版面（`L6.3`）：标题、主界面截图 `docs/images/main-ui.png`、3~5 个卖点、功能与场景、三步开始、下载与更新、FAQ；**禁止出现开发语言、框架、构建命令**。`docs/readme.md` 介绍项目，`docs/develop-readme.md` 写详尽开发手册。
- C++ 模板：编译与部署只允许 MSVC（`msvc2022_64` kit），禁止 MinGW / `mingw_64` kit / MSYS2 / Cygwin；`windeployqt` 取 MSVC 版。
- Vue 模板：明确「开发阶段不执行 `npm run build`、不生成 `dist/`」，用户用 `npm run serve` 实时预览，最终是否构建由用户决定。
- `scripts/rules.json`：一份配置承载模板名单、语言标记、UI / 数据库 / 更新检查边界、跨模板产品规则与版本一致性规则。
- `.github/workflows/verify.yml`：CI 依次运行生成同步、校验与测试。
- `docs/images/` 截图要求：PNG、最小宽度 1200 px、真实运行画面，随文档提交；根 `readme.md` 的主视觉为手写矢量版面 `docs/images/readme-hero.svg`（1200×460，无外部依赖、无脚本、纯形状与文字），它**不是**软件运行截图，接入真实截图时替换为 `docs/images/main-ui.png` 并在交付说明中列出所需截图清单。

#### 改进

- `check-templates.ps1` 重写为配置驱动的通用断言：7 处硬编码清单收敛到 `rules.json`，新增跨模板规则（5 条）与版本一致性检查，共 15 类检查。
- `parts/final-release-inno.md` 与 `L6.7.1` 对齐：成品目录统一为 `build/stage/<软件名>/`（Inno 的 `[Files]` 来源，构建中间产物不入库），`release/` 只放便携 zip、`_setup.exe`、`SHA256SUMS.txt`、`RELEASE-NOTES.md`；C++/Python/Rust 的便携 zip 与安装包必须同时交付；Java / Android 同步到 `build/stage` + `release/*.zip`，Vue 明确默认不打 zip。
- `docs/develop-readme.md` 的测试清单改为与 `tests/run-tests.ps1` 的 14 个用例逐项对应，并补充负例写法约定。
- `build-templates.ps1` 增加条件片段支持、过期生成目录检测与失败即停的构建错误报告；生成物连续空行压平。
- `docs/readme.md` 瘦身为索引（结构树 + 八份文档 + 一句话生成机制），不再复制 `develop-readme.md` 的规则细节。
- `AGENTS.md` 增加环境、交付形态、版本提交三组硬约定；文档地图补 `VERSION`、`rules.json`、CI。
- 根 `readme.md` 版权年月改为开发当月（2026.12），并说明需要「能实际创建文件、跑构建与测试」的 Agent 环境。

#### 修复

- 「变更记录」标题层级断裂：`2026.10.x` 四条由 `##` 改为 `###`，与上文同级。
- 删除误插在 `2026.10.4` 条目正文末尾的「版本规则」段落。
- 根 `readme.md` 写死 `2026.10` 与模板「禁止写死年月」自相矛盾的问题。
- 校验脚本对「MySQL」的误报：改为按依赖特征（`sqlx`、`jdbc:mysql` 等）判定，环境目录里出现 `MYSQL` 不再误判。

### 2026.11.2 — 2026-11-10

#### 新增 TypeScript / DSH 插件模板

- 新增 [parts/ts.md](../parts/ts.md) 与生成物 [docs/ts/template.md](ts/template.md)：语言模板由 6 份增至 7 份，`parts/` 下共 8 份文档（7 份语言模板 + 1 份最终发布规范）。
- 形态：npm 包 + Cordis 插件。Host 半导出 `name` / `inject` / `apply(ctx)`，经 `package.json` 的 `dsh.bundle.patch` 与 `cordis.patch.yml` 装进 DSH；Web 客户端半是 `client.js` 里 `window.__ModuleLoader__.load({ id, factory(require) })` 的单文件模块。
- `L3` 技术约束：TypeScript 5.x + ESM + Node.js 22 LTS+；`exports` 至少 `.` / `./client` / `./package.json`；`dsh.client` 声明 `platform: "web"` 与 `inject`；`cordis.patch.yml` 只用 `insert`（`id` / `name` / `config`，每条对应插件页一个开关）；服务只能从 `ctx` 取，禁止 `import` `@deepseek-ai/*`（`link:` 安装时解析不到）；客户端不用 JSX，用 `h = React.createElement`，React 走 `require('react')`。
- `L4` 插件行为：安装与卸载（`dsh plugin --profile <profile> add "file:<路径>"`、重启生效、刷新页面生效、幂等、卸载清理不动聊天与远端数据）、权限边界（浏览器不持令牌、路由只允许本机已认证、危险操作二次确认）、Web 客户端与插槽（`sidebar.panellist` / `main` / `shell.overlay` / `plugins.bundle.config`，`ctx.locale.register` 中英双语，现代化设计、简洁大气、骨架屏与过渡）、状态与凭据、标题与版权、版本提示、`L4.7` 工具与技能注册（`ctx.tools.register`、`ctx.inject(['skills'], …)`）。
- `L5` 工程结构：`src/host`、`src/client`、`src/shared`、`test/`、`scripts/`；`lib/` 与 `client.js` 是必须提交的构建产物（DSH 直接按 `exports` 加载，从 Git 或 `file:` 安装不会替你构建）。
- `L6` 差异点：插件必须由 AI 执行 `npm install` / `typecheck` / `test` / `build` / `verify`（运行产物就是交付物，与 Vue 模板“AI 不执行 npm”相反）；AI 不执行 `dsh plugin add/remove`、不启动 DSH、不改用户 profile。`L6.8` 明确插件**不做自更新**，更新走 DSH 插件管理。
- `L10` 验收清单 26 条，覆盖清单项、`exports` / `dsh` 清单、构建产物真实性、路由鉴权、`ctx.effect` 清理、原子写与 `schemaVersion`、凭据存放、版本单一真源、双语文案、卸载边界。
- `L11` 禁止事项新增 11 条：`import` `@deepseek-ai/*`、手写伪造构建产物、CJS 入口、模块顶层副作用、裸定时器、自更新、客户端持有令牌、令牌落盘、无说明的 `any` / `@ts-ignore`、用 `dsh plugin` 改用户环境、引入数据库。

#### 生成、校验与测试

- `scripts/build-templates.ps1` 的 `$sources` 增加 `ts`，说明改为“parts/ 下所有语言模板”。
- `scripts/check-templates.ps1`：模板列表、必需文件、语言特征各加一项；加入 UI 模板与“不得出现 MySQL / sqlx”名单；加入“不得出现 `gitee.com/api/v5`”名单；新增插件契约检查；`AGENTS.md` 语言清单增加 `TypeScript` 并要求提到“插件”。
- `tests/run-tests.ps1`：模板存在性列表增加 `ts`；新增用例“删除 TS 模板里的 `window.__ModuleLoader__` 后校验必须失败”。
- 根 `readme.md`（七条路线、边界、FAQ）、`AGENTS.md`（映射表、硬约定、最短路径）、`docs/readme.md`、本文件同步更新。

### 2026.11.1 — 2026-11-05

#### 更新检查（Gitee Release API）

- 新增公共片段 [parts/common/l6-8-update.md](../parts/common/l6-8-update.md)：所有打包成 exe、安装包或 APK 的软件，更新信息只从 Gitee 仓库的 Release API 获取：`GET https://gitee.com/api/v5/repos/{owner}/{repo}/releases/latest`。
- C++ / Python / Rust / Android 四份模板接入该片段（`L6.8`），并同步补充 `L2` 交付项、`L3` 技术约束、`L5` 目录、`L7` 步骤、`L9` 交付物、`L10` 验收清单、`L11` 禁止事项。
- 规则要点：只读 `tag_name`、`body` 与 `assets[]` 的 `name` / `size` / `digest` / `browser_download_url`；版本按 `MAJOR.MINOR.PATCH` 数值比较；下载地址必须取 API 返回值，禁止拼接；下载后校验 `digest`（SHA-256）或 `SHA256SUMS.txt`；安装必须经用户确认，禁止静默安装；检查失败只记日志，不阻塞启动、不误报“已是最新”。
- 发布端写入 [parts/final-release-inno.md](../parts/final-release-inno.md) 第 10 节：tag 规范、Gitee 发行版附件（安装包 / APK + `SHA256SUMS.txt`）、100 MB 附件上限的压缩或分卷与替代确认、发布后回查、发布记录；验收项、禁止事项、交付物同步补充。
- 明确不适用范围：Java 的 jar 与 Vue 的 `dist/` 通过部署更新，不做客户端自更新，不引入该规则。
- 根 `readme.md`、`AGENTS.md`、`docs/readme.md`、本文件同步：新增“软件怎么更新”的说明与维护检查项。
- 校验脚本新增：四份可自更新模板必须保留 `L6.8` 与 `releases/latest`；Java / Vue 模板不得出现 `gitee.com/api/v5`，防止规则漏接或越界。
- `tests/run-tests.ps1` 新增用例：删除 C++ 模板的更新检查片段后，校验必须失败。

### 2026.11.0 — 2026-11-01

#### 最终发布包规范

- 新增 [parts/final-release-inno.md](../parts/final-release-inno.md)：Windows 桌面程序最终发布包**只使用 Inno Setup**；明确发布目录、`.iss` 硬性要求、构建脚本、签名、安装/卸载/升级行为、测试矩阵与验收清单。
- 根 `readme.md`、`AGENTS.md`、`docs/readme.md`、`docs/develop-readme.md` 增加“开发完成后最终打包”的入口与链接。
- 该规范是独立文档，**不参与六份模板的 `@@include` 拼接**；未修改 `parts/` 下已有的其他文档。

### 2026.10.7 — 2026-10-28

#### 页面加载过渡

- C++ / Qt6、Python / PySide6、Kotlin / Android、Vue 四份 UI 模板新增统一要求：“页面加载时必须有过渡，推荐使用骨架屏（Skeleton）占位。”
- 明确骨架贴近最终布局、数据返回后平滑切换，避免白屏/闪烁/布局跳动，超时或失败切换错误/重试。
- L10 验收清单新增“页面加载过渡/骨架屏”检查项；校验脚本新增“骨架 / 过渡”关键词检查。
- Java 后端、Rust exe 不涉及 UI，不添加该要求。

### 2026.10.6 — 2026-10-28

#### UI 设计标准

- C++ / Qt6、Python / PySide6、Kotlin / Android、Vue 四份模板新增统一要求：“绘制 UI 界面时，采用现代化设计风格，整体简洁大气；核心功能操作区域应重点突出、清晰明朗，便于用户操作。”
- 同步补充主次分明、视觉统一、状态完整、可操作性等落地要求，并写入 L10 验收清单。
- 校验脚本新增 UI 设计关键词检查，防止四个 UI 模板回退。
- Java 后端、Rust exe 不涉及 UI，不添加该要求。

### 2026.10.5 — 2026-10-28

#### 数据库范围修正

- 明确 MySQL 8.0+ **只用于 Java 后端**；Android 通过 Java 的 HTTPS API 访问业务数据，不直连数据库。
- **C++、Python、Rust 的 exe 不接 MySQL；Vue 前端也不接 MySQL。**
- Rust 模板移除 sqlx、MySQL、迁移脚本、数据库表设计；需要持久化时改用本地 JSON/TOML 文件 + 原子写。
- Vue 模板移除 MySQL 相关描述，只说明数据通过 Java API 获取。
- 根 `readme.md`、`AGENTS.md`、`docs/readme.md`、校验脚本同步更新。
- 校验脚本新增：Java / Android 必须包含 MySQL 8.0+；C++ / Python / Rust / Vue 模板不得出现 MySQL / sqlx。

### 2026.10.4 — 2026-10-28

#### 结构调整

- 根目录新增 `AGENTS.md`：告诉 AI 按用户需求语言选择对应模板。
- 根 `README.md` 改为 `readme.md`，只保留面向使用者的产品介绍。
- 所有文档收进 `docs/`，按语言分目录：`docs/cpp/`、`docs/python/`、`docs/java/`、`docs/rust/`、`docs/android/`、`docs/vue/`。
- `templates/*.md` 迁移为 `docs/<语言>/template.md`；`guides/android.md` 迁移为 `docs/android/environment.md`；`examples/conversation-example.md` 迁移为 `docs/examples/conversation.md`；`LICENSE-SCOPE.md` 迁移为 `docs/license.md`。
- `CHANGELOG.md` 合并进本文件的「变更记录」，删除根文件；新增 `cache/` 分类存放截图与资源；删除空目录 `templates/`、`guides/`、`examples/`。

#### 同步更新

- `scripts/build-templates.ps1` 输出改为 `docs/<语言>/template.md`。
- `scripts/check-templates.ps1` 更新模板、文档、AGENTS、cache 路径与旧路径检查。
- `tests/run-tests.ps1` 更新沙箱与模板路径断言。
- 根 `readme.md`、`docs/readme.md`、`docs/develop-readme.md` 同步新结构。

### 2026.10.3 — 2026-10-28

#### 新增模板

- [Java 17 / Spring Boot / MySQL](java/template.md)：可执行 jar，Maven 标准结构，`scripts/run.bat`，`docs/centos-run.md`，API 面向 Android 10 ~ 最新版本客户端。
- [Rust / Windows exe](rust/template.md)：Cargo 标准结构，Release exe，`tests/` 集成测试。
- [Kotlin / Android 10+](android/template.md)：Compose + MVVM，最低 API 29，签名 APK，数据库只通过后端 API 访问。
- [Vue 3 / TypeScript / Vite](vue/template.md)：SPA，`npm run serve` / `npm run build` 由用户执行，AI 不编译、不打包，nginx 配置随源码交付。

#### 通用规则

- 新增 `usage-generic`、`v0-v1-v2-generic`、`l1-version-generic`、`l6-3-docs-generic`、`l6-6-version-txt-generic`、`l11-items-generic` 公共片段，四份新模板复用，避免复制粘贴（已于 1.0.0 合并为条件片段）。
- 数据库统一 MySQL 8.0+：Java 直连，Android / Vue 只能通过后端 HTTPS API。
- Java 明确为服务端 jar，不能直接作为 Android 依赖；Android 10+ 通过 API 兼容。
- Vue 明确 AI 不执行 `npm install`、`npm run serve`、`npm run build`，由用户构建后用最新版 nginx 部署。

#### 生成与校验

- `scripts/build-templates.ps1` 的 `$sources` 扩展到六份模板；`scripts/check-templates.ps1` 扩展到六份模板，新增语言 / 交付特征检查。
- `tests/run-tests.ps1` 增加六份模板与源文件的存在性检查。
- 根 README 改为六份模板的产品介绍，docs/ 同步更新仓库结构。

### 2026.10.2 — 2026-10-28

#### 文档

- 根 `README.md` 改为面向使用者的产品介绍：这是什么、解决什么问题、怎么开始、FAQ，不再写仓库内部实现。
- 新增 `docs/readme.md`（开发者总览：仓库结构、生成机制、文档索引）。
- 新增 `docs/develop-readme.md`（开发与维护：环境、构建、校验、测试、发布、排错）。
- 模板同步文档分工：生成的软件根 `README.md` 面向使用者，`docs/readme.md` 与 `docs/develop-readme.md` 面向开发者，测试统一放 `tests/`。

#### 测试

- 新增 `tests/run-tests.ps1`：验证生成物同步、仓库校验通过，并用临时沙箱验证模板漂移、缺少 L11、旧填表文案会被拒绝。
- 校验脚本新增 `docs/` 与 `tests/` 必需文件检查，以及 docs 文档的本地链接检查。

### 2026.10.1 — 2026-10-28

#### 破坏性变更

- 需求区改为**对话式输入**：模板不再要求用户填写 `V0 ~ V2`，也不需要修改模板；`V0 ~ V2` 改为需求采集协议，由 AI 从对话中的自然语言提取。
- 示例由填写式 `examples/requirement-example.md` 改为对话式 `docs/examples/conversation.md`。

#### 改进

- 新增"收到模板后的第一件事"：没有需求时只做简短引导，不写代码、不回贴空白表格；已有需求时先输出需求理解。
- 新增需求理解摘要格式（功能、系统能力、交付、覆盖、假设、待确认），无阻塞问题时摘要后直接开始，不空转等确认。
- 新增增量需求规则：后续补充覆盖先前说法；用户说"其他不变"时已确认需求继续有效；需求变更按 `L1.1` 说明版本影响。
- 新增自然语言到 `V2` 覆盖项的映射，例如"不要托盘，关闭直接退出"对应覆盖 `L4.3`。
- `L7` 开发步骤、`L8` 输出顺序、`L10` 验收清单、`L11` 禁止事项同步调整：没有需求不开工，需求理解先行，禁止要求用户填表。
- 校验脚本新增对话式需求检查：自然语言、需求理解、无需求引导，以及旧的"先填需求"写法。

### 2026.10.0 — 2026-10-28

#### 破坏性变更

- 模板路径调整：`软件开发通用模板_c++.md` → `docs/cpp/template.md`，`软件开发通用模板_python.md` → `docs/python/template.md`，`Android编译环境搭建指南.md` → `docs/android/environment.md`。
- 版权串拼写由 `CopyRight` 统一为 `Copyright`；已生成的历史软件如需保持一致，请自行决定是否同步。
- 新增 `V0 身份参数`，作者与版权年月改为占位符 `{{AUTHOR}}`、`{{YYYY.M}}`，不再写死在固定区。
- 标题层级统一：`L0 ~ L11` 改为二级/三级标题，`L1.1`、`L4.1` 等改为子标题，所有交叉引用可解析。
- 版本真源位置调整：C++ 改为 `cmake/Version.cmake`，Python 保持 `core/version.py`。

#### 修复

- 移除正文中写死的 `2026.9`，版权年月改为生成或发布时取系统当前年月。
- 修正 Android 指南"10 步"与实际 11 步不一致的问题，总览表与正文编号现已逐项对应。
- 删除对不存在的 `test\set-user-path.cmd`、`test\verify-android-env.cmd` 的引用，自检改为内联命令。
- 修正 `L1.1` 空引用：`L1` 增加 `L1.1 ~ L1.4` 子节。
- 替换从 Flash Builder 项目沿用的 `.gitignore`，改为文档仓库实际需要的规则。
- Android 指南：`setx VAR ""` 改为 `reg delete`；`curl` 增加 `-f`；解压前清理临时目录；重装 cmdline-tools 时使用带随机后缀的备份目录，避免 `move` 嵌套；镜像示例注明必须替换版本号。

#### 改进

- 抽出 `parts/common/` 公共片段，`templates/` 由 `scripts/build-templates.ps1` 生成，消除两份模板约 80% 的逐行重复。
- 新增 `scripts/check-templates.ps1`：校验生成物同步、章节与交叉引用、占位符、过期年月、验收清单数量、指南步骤编号、本地链接与旧路径。
- 模板新增条款：Qt / PySide6 的 LGPL 合规与第三方许可清单、依赖锁定与可复现构建、单实例实现方式、未处理异常落盘、高 DPI manifest、日志轮转与保留、配置原子写与损坏回退、版本同步与一致性校验脚本、`SHA256SUMS.txt`、代码签名与 SmartScreen 提示。
- 需求区 `V1` 改为结构化表单，新增 `examples/requirement-example.md`。
- 输出规则新增：禁止编造 API / 版本 / 测试结果，未实际执行的验证必须注明，分批输出需标注批次。
- Python 入口统一：`app/main.py:main()` 为唯一实现，根 `main.py`、`__main__.py`、`gui-scripts` 只做薄包装。
- 新增 `.gitattributes`，统一 Markdown 为 LF、脚本为 CRLF。
- README 重写：增加目录、模板选择表、定制与校验流程、许可范围、常见问题。

#### 文档

- 新增 `docs/license.md`，明确模板文本与生成物的许可边界。
- 新增 `docs/develop-readme.md`（本文件）。
