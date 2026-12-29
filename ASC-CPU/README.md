# lpy-server 上的 HPL 和 HPCG

## 实验索引

| 阶段 | 结果 |
|---|---|
| OpenBLAS 基线与 AMD 环境 | [基线](base_CbfUhj/results.csv)、[AMD 5.0](AMD5.md)、[同规模对照](cmp70.7Bz77s/报告.md) |
| Zen HPL | [初测](Zen70/results-screenshot.csv)、[固定 NB 扫描 N](N384/报告.md)、[固定 N 扫描 NB](NB70000/报告.md) |
| 联合调优 | [NBMIN 与 NDIV](Joint70/报告.md)、[PFACT 与 RFACT](Panel70/报告.md) |
| 频率记录 | [进度点有效频率](Panel70/efreq.csv)、[系统逐核采样](Panel70/system.csv) |

## 本地配置与安装包

在本目录的 server.local.txt 首行填写 SSH 目标（用户名@主机），也可以设置 ASC_SSH 环境变量。不要写入密码。脚本保留了当次实验的主机名、账户检查和数据目录，迁移时需按实际环境调整。运行日志和安装包只在本地保存。重新生成报告需要对应的原始日志，请先备份已有结果。

从下文列出的来源准备与 SHA256SUMS 一致的三个文件，在本目录执行以下命令打包。

    sha256sum -c SHA256SUMS
    tar -czf asc-cpu.tgz hpl.tar.gz hpcg.tar.gz blas.deb SHA256SUMS setup.sh run_hpl_tune.sh run_hpcg_tune.sh

AMD 软件需自行取得相应许可。install-amd.cmd 使用本目录的 amd5.tar，包含 amd5.sh、checksums 和 checksums 中的两个安装包。Zen70/launch.cmd 使用仓库根目录下 tmp/amd-check/zen70.tar，包含 Zen70 下的 run.sh、HPL.dat 和 AMD Zen HPL 2024_10_08 安装包 zen.tar.gz，三者均放在归档根目录。

## 初始安装

连接校网或已获服务器访问权限的 VPN 后，双击 install.cmd。仅在 SSH 出现 password 提示后输入密码。主机密钥须与本机 known_hosts 中的记录一致。安装不需要 sudo。不要重复运行已成功的安装，每次会新建目录。

安装程序通过 SSH 传输 asc-cpu.tgz，在 /data/fyc/asc 下创建独立目录。install.log 首行记录该次路径。返回码 0 且出现 PASSED 和 VALID 表示小规模测试通过。SSH 超时请检查网络。编译失败请查看该目录的 logs/build.log。

进入日志首行所示目录后，在服务器执行以下命令可重新做短测试。每次新登录都要重新加载 env.sh。

    source ./env.sh
    THREADS=1 bash run_hpl_tune.sh 1 1 1 2048 128
    THREADS=1 bash run_hpcg_tune.sh 2 32 32 32 5

安装时的测试输出在 smoke 下，手动脚本的输出在 results 下。上述测试仅用于验证环境，不作为正式成绩。

软件来源包括 Netlib HPL 2.3、hpcg-benchmark/hpcg 的 master 源码快照、Ubuntu 22.04 的 libopenblas-pthread-dev 0.3.20+ds-1 amd64 包。压缩包内的 SHA256SUMS 记录三份文件的校验值。两份调优脚本来自 humilities/asc 的 1245632 提交。setup.sh 为包内同名安装脚本的可读副本。
