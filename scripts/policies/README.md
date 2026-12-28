# 本机签名根策略输入

本机 iPadOS 27 输入位于此目录下的 ipados-27.0.1-24A446/OS 与 SystemOS。
两个子目录各对应 profile 的 OS 与 Cryptex1,SystemOS 镜像，共用同一 owner anchor。

仓库只跟踪 Linux CI 与离线 preflight 必需的三份文件（每个子目录）：
`manifest.header.bin`（544 字节 = 160 字节头 + 384 字节 RSA 签名）、
`trusted-key.bin`（395 字节 OwnerBootIdentity anchor）与 `verification.json`。
完整 `manifest.bin`、`header.bin`、`signature.bin` 与数据表仍可保存在本地并由
`.gitignore` 忽略；`make-root-policy-27.py` 可从已核对镜像重新生成它们。

当前提交的签名头由一把新生成的 host RSA-3072 owner key 签发（公钥 anchor
`trusted-key.bin` 的 SHA-256 为
`63909ac398e9a32d5b9cea76bf9975241b524d786ee8251a675999444f1d1c6d`），
覆盖的镜像字节数、块数、卷 UUID 与 image SHA-256 均来自 profile 中已核对的
OS/SystemOS 原始镜像。`verification.json` 标明 `host_only=true`、
`boot_root_authenticated=false`、`real_c_signature_and_block_verification=true`、
`original_image_modified=false`；它不是原厂/原 owner 私钥的签名，不代替设备端
OwnerBootIdentity 验证，硬件启动认证仍应以原始 owner 签名输入为准。
若工作区保留原 owner 私钥（例如外部 `uke-artifacts` 备份），可用它重签恢复，
但不要把私钥放进本目录。

正式 unixnu tree 会将这些输入复制到目标 tree/scripts/policies/；
build-sheng-source-storage.py 从这个位置读取。清理目标 tree/build 不会删除这里的原件。
当前 CONFIG_XNU_SOURCE_STORAGE_TABLES=userdata，只把两个 544 字节签名头放入
root-policies.bin；完整表仍随原 userdata 输入使用。GPU/VPU/devauth 等私有固件
缺失时构建使用弱符号或 no-op fallback，不改变这里的根策略输入。

切换 OS/profile 时必须单独准备匹配的已验证输入；核心
`scripts/policies/ipados-27.0.1-24A446/prelink-regression.json` 是 Linux prelink
阶段的回归基线，不是根策略。
