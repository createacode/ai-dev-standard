#### L6.7.1 发布压缩包

有可交付产物的项目，交付形态统一落到项目根的 `release/`：

- `release/` 只放最终交付物，不放构建中间目录、日志、临时文件。
- 命名：`<SOFTWARE_NAME>_v<VERSION>_<平台标签>_<YYYYMMDD>.zip`，例如 `HikPlanTool_v1.4.0_win-x64_20261209.zip`；平台标签用 `win-x64` / `jar` / `apk` / `dsh-plugin`，与交付形态一致。
- 压缩包内**只允许一层目录**，目录名就是项目名（`<SOFTWARE_NAME>/`，不带版本号与日期）；解压后直接得到成品目录，不得再套一层同名目录。
- 成品目录根至少包含：可执行产物或安装包、`README.md`、`docs/`、`VERSION.txt`、`THIRD-PARTY-NOTICES.md`、`SHA256SUMS.txt`。
- 压缩完成后把该 zip 的 SHA-256 写进 `release/SHA256SUMS.txt`，并在发布说明里给出校验命令。
- `release/` 下的最终 zip 与 `SHA256SUMS.txt` 提交入库；中间目录（`build/`、`dist/`、`target/`、解压出来的成品目录）不入库。
- 包内不得出现源码、`.git`、密钥、开发机绝对路径、测试数据；不得用网盘链接或散落文件代替压缩包。
