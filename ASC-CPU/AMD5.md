# 2026 年 CPU HPL 对照实验

2026 年报告第 4.4 节给出的最优运行使用 N=70000、NB=384、P×Q=1×1，成绩为 869.00 GFLOPS。第 4.2 节表 4 中的 OpenBLAS + GNU 成绩 341.2 GFLOPS 没有配套的完整 HPL.dat、库版本和启动命令。不能把它与本次 N=24576 的中位数 515.92 GFLOPS 直接算成调优收益。

## 进入独立环境

在服务器的 Bash 终端中运行以下命令。括号限制了环境变量的作用范围，命令结束后自动恢复原环境。

    (
      cd /data/fyc/asc/cpu.rqF4ka/amd5.53lx4y || exit 1
      source ./env-amd.sh
      mpicc --version
      echo "$HPL_BIN"
      ldd "$HPL_BIN" | grep -E 'blis|libomp|libmpi'
    )

## 对齐范围

- 选用 2026 年报告所列 AOCC 5.0.0、AOCL 5.0.0 中的 AMD BLIS 多线程 LP64 版本以及 Open MPI 4.1.2。源码沿用本次基线的 Netlib HPL 2.3。未安装其他 AOCL 组件。
- 编译参数采用 -O3、-fomit-frame-pointer、-funroll-loops、-m64，链接多线程 BLIS、OpenMP、pthread 和数学库。实际 Makefile 位于 hpl-2.3/Make.AMD5。
- HPL.dat.70000 是待验证的配置草稿。仅 N、NB、P、Q 取自 2026 年最优运行，其余使用现有脚本的参数。往届结果截图的 T/V 标识与当前 Netlib 版本不同，无法确认往届 HPL 实现、面板算法、通信策略和线程绑定完全一致。
- 原版 GCC/OpenBLAS 的环境文件仍为 /data/fyc/asc/cpu.rqF4ka/env.sh。对比编译工具链时建议用独立子 shell 分别加载两个版本，确保两次使用相同的输入文件、核心集合和线程数。两个版本同时更换了编译器和数学库，差值不能单独归因于数学库。
- 本次只授权安装和小测。没有启动 N=70000 的正式运行。该规模仅双精度矩阵约需 36.5 GiB，实际运行还要为工作区及系统留出内存。

## 参考

- [2026 年报告源码](https://github.com/humilities/asc/blob/main/Xiangtan_University_Huayu_Shen/4-HPL.tex)
- [AMD AOCC 5.0 许可](https://www.amd.com/en/developer/aocc/eula/aocc-5-0-eula.html?filename=aocc-compiler-5.0.0.tar)
- [AMD AOCL 5.0 许可](https://www.amd.com/en/developer/aocl/eula/aocl-5-0-eula.html?filename=aocl-linux-aocc-5.0.0.tar.gz)

## 服务器验证结果

实际系统为 Ubuntu 22.04.4 LTS，报告为 22.04.2 LTS，保留了共享服务器的现有系统。AOCC 5.0.0、AMD BLIS 5.0.0、Open MPI 4.1.2 已通过版本及链接检查。小测使用 N=3072、NB=384、1×1、2 线程，残差 5.56012863e-03，校验 PASSED。独立目录占用约 1.2 GiB。详见 [安装与校验记录](amd5.log)。
