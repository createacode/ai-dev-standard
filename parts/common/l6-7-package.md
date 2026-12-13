#### L6.7 发布包

- 成品目录（暂存）：`build/stage/{{SOFTWARE_NAME}}/`，属于构建中间产物，不入库。
- 成品目录根必须包含：可执行文件、`README.md`、`docs/`、`config/`、`logs/`、`VERSION.txt`、`THIRD-PARTY-NOTICES.md`、许可文件。
- 成品目录自身不套 `bin/`，exe 直接位于该目录根；压缩后解压即得一层 `<SOFTWARE_NAME>/`。
- 同时生成 `release/SHA256SUMS.txt`（覆盖便携 zip 与安装包），并在发布说明中给出校验命令。
- 包内不得包含源码、构建中间产物、`.git`、开发机路径、密钥或测试数据。

@@include common/l6-7-zip.md
