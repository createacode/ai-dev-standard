# 开发者文档

> 面向本仓库的维护者与贡献者。产品介绍见根 [readme.md](../readme.md)，AI 导航见 [AGENTS.md](../AGENTS.md)。
> 本文件只做**索引与分工**：规则细节、生成机制、校验清单、发布流程都在 [develop-readme.md](develop-readme.md)，不在这里重复。

## 1. 文档分工

| 文件 | 读者 | 内容 |
| --- | --- | --- |
| [readme.md](../readme.md) | 使用者 | 这是什么、有什么用、怎么开始、常见问题 |
| [AGENTS.md](../AGENTS.md) | AI | 按需求选模板、硬约定、最短路径 |
| `docs/readme.md` | 开发者 | 文档总览与索引（本文件） |
| [develop-readme.md](develop-readme.md) | 开发者 | 环境、生成、校验、测试、发布、排错、变更记录 |
| [license.md](license.md) | 开发者 / 使用者 | 许可范围 |
| [examples/conversation.md](examples/conversation.md) | 使用者 | 对话式需求示例 |
| [android/environment.md](android/environment.md) | 开发者 / 使用者 | Android 编译环境 |
| [../parts/final-release-inno.md](../parts/final-release-inno.md) | 开发者 / AI | 最终发布包规范（Inno Setup） |
| `docs/<语言>/template.md` | 使用者 / AI | 七份可直接复制的提示词成品（生成物） |

根 `readme.md` 只做产品介绍和上手，`AGENTS.md` 只做 AI 导航，本目录只放技术文档与索引。

## 2. 仓库结构（速览）

```text
develop/
├─ VERSION                      # 语义化版本唯一真源（vX.Y.Z）
├─ AGENTS.md                    # 面向 AI：需求 → 模板映射
├─ readme.md                    # 面向使用者：产品介绍
├─ docs/                        # 所有给人看的文档 + 生成物
│  ├─ readme.md                 # 本文件（索引）
│  ├─ develop-readme.md         # 开发与维护指南 + 变更记录
│  ├─ license.md
│  ├─ examples/conversation.md
│  ├─ android/
│  │  ├─ template.md
│  │  └─ environment.md
│  ├─ cpp/ python/ java/ rust/ vue/ ts/   # 各含 template.md（生成物）
├─ parts/                       # 模板源
│  ├─ common/                   # 七份模板共用规则（含条件片段）
│  ├─ final-release-inno.md     # 最终发布规范（不参与拼接）
│  └─ <语言>.md
├─ scripts/
│  ├─ build-templates.ps1       # parts/ → docs/<语言>/template.md
│  ├─ check-templates.ps1       # 按 rules.json 做全部校验
│  └─ rules.json                # 校验规则与中文关键词（唯一配置源）
├─ tests/run-tests.ps1
├─ cache/                       # screenshots / images / diagrams / videos
├─ LICENSE
└─ .github/workflows/verify.yml # CI：生成同步 + 校验 + 测试
```

完整目录说明、每个文件的职责与维护流程见 [develop-readme.md](develop-readme.md)。

## 3. 八份文档

`parts/` 下共 **8 份文档**：7 份语言模板 + 1 份最终发布规范。

| 文档 | 技术栈 / 用途 | 测试标准位置 |
| --- | --- | --- |
| C++ / Qt6 | [docs/cpp/template.md](cpp/template.md) | CTest + `tests/` |
| Python / PySide6 | [docs/python/template.md](python/template.md) | `tests/` |
| Java 17 / Spring Boot | [docs/java/template.md](java/template.md) | `src/test/java` |
| Rust | [docs/rust/template.md](rust/template.md) | 模块单测 + `tests/` |
| Kotlin / Android | [docs/android/template.md](android/template.md) | `app/src/test` + `app/src/androidTest` |
| Vue 3 / TypeScript | [docs/vue/template.md](vue/template.md) | `tests/unit/` |
| TypeScript / DSH 插件 | [docs/ts/template.md](ts/template.md) | `test/`（`node --test`） |
| 最终发布规范 | [parts/final-release-inno.md](../parts/final-release-inno.md) | 开发完成后的最后一步（不适用语言测试） |

## 4. 生成机制（一句话版）

`parts/` 是唯一源，`docs/<语言>/template.md` 由 `scripts/build-templates.ps1` 展开 `@@include` 与 `@@if desktop|generic` 后生成，**不要手改生成物**。机制细节、条件片段写法、新增语言的完整步骤见 [develop-readme.md 第 3、7 节](develop-readme.md)。

## 5. 下一步

- 改模板或加语言：看 [开发与维护指南](develop-readme.md)；
- 改校验规则：只改 [scripts/rules.json](../scripts/rules.json)；
- 想先跑一遍：看 [测试脚本](../tests/run-tests.ps1)；
- 想了解许可：看 [license.md](license.md)；
- 想做最终发布包：看 [最终发布规范](../parts/final-release-inno.md)；
- 想用 AI 开发：从 [AGENTS.md](../AGENTS.md) 开始。
