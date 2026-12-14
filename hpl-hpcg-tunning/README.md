# HPL / HPCG 服务器调优手册（寒假前冲刺）

> 目标：在寒假前于老师服务器（`lpy-server`）上完成 **HPL 与 HPCG 的 CPU + GPU 双线调优**、取得可复现的正式成绩与原始日志，并产出用于 ASC 初赛技术报告的瓶颈与源码分析。

---

## 1. ASC 评分与合规要求

结合 [ASC 初赛通知](../.asc-review-tmp/notice26.txt) 与官网规则，HPL & HPCG（15 分）的核心验收点：

1. **完整软硬件环境记录**：OS、内核、CPU/GPU 型号与拓扑、驱动/CUDA、编译器、数学库、MPI 实现与版本号、容器镜像标签。
2. **科学的调优与测量方法**：单变量对照实验、复跑验证波动、严禁触发 swap/OOM、所有入围结果必须通过官方校验（HPL `PASSED`、HPCG `Final Summary::HPCG result is VALID`）。
3. **HPCG 正式时长铁律**：60–120 秒仅用于参数筛选（标注 `exploratory`）；正式提交成绩必须跑满 **1800 秒** 且 `VALID`。
4. **源码与算法深度分析（重要加分项）**：结合 HPL/HPCG 源码解释计算、访存与通信瓶颈。
5. **合规交付与原创性**：最终按要求归档至 `HPL/` 和 `HPCG/` 目录；往届报告（`Xiangtan_University_Huayu_Shen/`）仅可参考思路，**所有数据、日志与文字必须本队独立实测并撰写**。

---

## 2. 服务器硬件特点与调优定位

当前 `lpy-server` 已知环境：Docker + NVIDIA Container Toolkit、Driver `580.105.08`（CUDA 13.0 兼容）、本地镜像 `nvidia/cuda:12.6.0-base-ubuntu22.04`、**2 × RTX 4070 Ti Super（16 GiB GDDR6X / 285W）**。上机第一步务必运行 `scripts/collect_server_env.sh` 实测确认 CPU 核数、内存与 PCIe/NUMA 拓扑，不要假设配置。

- **HPL（FP64 稠密矩阵，算力受限）**：消费级 RTX 4070 Ti Super 的 FP64 理论峰值仅约 **689 GFLOPS/卡**，可能低于多核 EPYC CPU 的 AVX-512 FP64 峰值。因此 **CPU 线（重点测 AOCC + AOCL-BLIS）与 GPU 线（单卡/双卡）都要做**，分别计算 `实测 / 理论峰值` 效率。
- **HPCG（FP64 稀疏矩阵，带宽受限）**：RTX 4070 Ti Super 显存带宽远高于单路 DDR5 内存，**GPU 线是冲绝对高分的主力**，CPU 线则用于展示内存带宽/NUMA/OpenMP 与 AMD 优化版的对照分析。

---

## 3. 阶段一：环境摸底与 Docker 启动规范

### 3.1 宿主机采集环境

```bash
chmod +x hpl-hpcg-tunning/scripts/*.sh
./hpl-hpcg-tunning/scripts/collect_server_env.sh ~/asc-week2/results/host_environment.txt
```

### 3.2 启动 Docker 容器（避坑必看）

Docker 默认 `/dev/shm` 仅 64 MB，会导致 OpenMPI / GPU 通信崩溃或性能暴跌。务必使用 `--ipc=host`（或 `--shm-size=32g`），并将工作目录挂载到宿主机，避免把大日志写满 `/var/lib/docker`：

```bash
# 默认启动本地已有镜像 nvidia/cuda:12.6.0-base-ubuntu22.04
./hpl-hpcg-tunning/scripts/start_docker.sh

# 如使用 NVIDIA NGC HPC-Benchmarks 容器跑 CUDA HPL/HPCG：
IMAGE=nvcr.io/nvidia/hpc-benchmarks:24.09 ./hpl-hpcg-tunning/scripts/start_docker.sh
```

> 提示：4070 Ti Super 为 Ada Lovelace（SM 8.9）消费级卡，若拉取 NGC 容器，优先测试与 CUDA 12.x 及 SM 8.9 兼容的镜像版本，并在容器内再次运行 `collect_server_env.sh` 记录容器环境。

---

## 4. 阶段二：HPL 调优路线

### 4.1 CPU 线（单变量推进）

1. **编译器与数学库对照（收益最大）**：
   - 基线：`GCC + OpenBLAS + OpenMPI`（编译加 `-O3 -march=native`）。
   - 进阶：**AMD AOCC + AOCL-BLIS + OpenMPI**（或 AMD 官方 Zen 优化版 HPL）。不同二进制分别保存路径与 SHA256，切勿混测。
2. **并行模式与绑核**：
   - 固定中等规模 `N`（如 `30000`–`45000`）快速筛选。
   - 对比纯 MPI（`ranks = 物理核数, THREADS = 1`）与混合 MPI+OpenMP（如 `4×4`、`2×8`、`1×16`）。
   - 通过 `MPIRUN_EXTRA_ARGS` 显式绑核（例如 `--bind-to core --map-by slot` 或按 L3/NUMA 绑定），防止进程跨 CCD 漂移。
3. **`HPL.dat` 参数单变量扫描**：
   - `NB`：针对 Zen 4 / BLIS 重点测 `192, 256, 384, 512`。
   - `P × Q`：满足 `P × Q = ranks`、`P ≤ Q` 且尽量接近正方形（如 16 ranks 对比 `4×4` 与 `2×8`）。
   - 进阶参数：`PFACT`（`0/1/2`）、`RFACT`（`0/1/2`）、`BCAST`（`0–5`）、`DEPTH`（`1/2`）。
4. **拉满 `N` 冲正式成绩**：
   - 按 $8N^2 \approx 80\% \sim 85\%$ 可用内存估算（例如 128 GB 内存安全上限约 `N = 100000 ~ 115000`）。
   - 全程核对未发生 swap，最优配置**至少复跑 2 次**，每次均须 `PASSED`。

运行示例：

```bash
export HPL_BIN=/abs/path/to/xhpl
export OUT_ROOT=~/asc-week2/results/hpl-cpu
export THREADS=1
export MPIRUN_EXTRA_ARGS="--bind-to core --map-by slot"
# 参数顺序：RANKS P Q N NB [PFACT RFACT BCAST DEPTH]
./hpl-hpcg-tunning/scripts/run_hpl_tune.sh 16 4 4 40960 256 2 1 1 1
```

### 4.2 GPU 线（单卡 → 双卡）

1. **单卡基线（`P×Q = 1×1`）**：16 GiB 显存下矩阵占 12–13 GiB（`N ≈ 36000–40000`），`NB` 测试 `512, 1024, 2048`。
2. **双卡扩展（`P×Q = 1×2`）**：2 个 MPI rank、每 rank 绑定 1 张 GPU，`N` 扩至 `50000–55000`；另开终端用 `nvidia-smi dmon -s pucm -d 2` 监控利用率、功耗、温度与 PCIe 瓶颈。
3. 若使用支持 CPU+GPU 异构分摊的实现，可记录不同 CPU/GPU 负载比例对双卡成绩的影响。

---

## 5. 阶段三：HPCG 调优路线

### 5.1 CPU 线

1. **版本对照**：标准开源 HPCG 3.1（基线） vs **AMD 优化版 HPCG**。
2. **确认 OpenMP 启用**：若做纯 MPI vs MPI+OpenMP 对照，必须确认编译时**未定义 `HPCG_NO_OPENMP`**。
3. **单变量筛选（60–120 秒，`exploratory`）**：
   - 局部网格 `(nx, ny, nz)`：取 8 的倍数（`64³`、`96³`、`128³`、`160³`），确保总数据量远超 CPU L3 Cache 且不触发 swap。
   - 进程布局与 NUMA 绑定：让每 rank 均匀覆盖内存通道。
4. **提取分项时间**：记录 `HPCG-Benchmark_*.txt` 中的 `MG`、`SpMV`、`DDOT`、`WAXPBY` 及通信耗时。

运行示例：

```bash
export HPCG_BIN=/abs/path/to/xhpcg
export OUT_ROOT=~/asc-week2/results/hpcg-cpu
export THREADS=1
export MPIRUN_EXTRA_ARGS="--bind-to core --map-by slot"
# 参数顺序：RANKS NX NY NZ SECONDS
./hpl-hpcg-tunning/scripts/run_hpcg_tune.sh 16 128 128 128 60
```

### 5.2 GPU 线（本机冲高分主力）

1. 使用 NVIDIA CUDA 版 `xhpcg`（如 NGC `hpc-benchmarks` 内置二进制）。
2. **60 秒快筛**：单卡/双卡测试逼近 16 GiB 显存上限的局部网格（如 `192³`、`256×256×128`、`256³`），双卡重点对比不同 3D 切分（`1×1×2`、`1×2×1`、`2×1×1`）对 PCIe Halo 交换的影响。
3. **1800 秒正式复现**：选定最优配置跑满 **1800 秒**，至少复跑 2 次，监控 GPU 温度/功耗防止长时间降频，核验报告中出现 `Final Summary::HPCG result is VALID`。

---

## 6. 阶段四：源码分析清单（技术报告加分项）

调优之外，建议在报告中结合源码路径与关键函数做瓶颈解释：

- **HPL 必读**：
  - 面板分解：`HPL_pdfact`（列主元消去 + 通信密集）
  - 面板广播：`HPL_bcast`（不同广播算法 `BCAST=0..5` 对通信拓扑的敏感度）
  - 尾矩阵更新：`HPL_pdupdate` / `HPL_dgemm`（决定 `NB` 与 BLAS 库发挥的核心算力区间）
  - 残差校验：`HPL_pdtest`（`PASSED` 判定公式）
- **HPCG 必读**：
  - 迭代主循环：`src/CG.cpp`（预条件共轭梯度流程与全局归约 `ComputeDotProduct`）
  - 多重网格预条件：`src/ComputeMG.cpp`（通常占 70–80% 耗时，解释为何是主要瓶颈）
  - 对称高斯-赛德尔：`src/ComputeSYMGS.cpp`（前后向数据依赖，解释为何并行度受限以及优化版为何做图着色/重排）
  - 稀疏矩阵向量乘与通信：`src/ComputeSPMV.cpp`、`src/ExchangeHalo.cpp`

---

## 7. 团队分工与寒假前验收清单

| 小组 | 负责内容 | 寒假前交付物 |
|---|---|---|
| **基建与归档组（1 人）** | Docker 镜像与启动规范、环境采集、结果汇总与 `HPL/` `HPCG/` 目录规范化 | `host_environment.txt`、容器环境记录、最终归档包 |
| **HPL 组（1–2 人）** | CPU（OpenBLAS vs AOCL）与 GPU（单/双卡）调优 + HPL 源码分析 | 填好的 `templates/hpl_runs.csv`、最优复跑日志、效率与瓶颈分析 |
| **HPCG 组（1–2 人）** | CPU（标准版 vs AMD 版）与 GPU（单/双卡）调优 + 1800s 正式跑 + 源码分析 | 填好的 `templates/hpcg_runs.csv`、1800s `VALID` 报告、分项耗时分析 |

### 寒假前总验收 Checklist

- [ ] 宿主机与容器的 `environment.txt` 完整（含 CPU/GPU 拓扑、库版本、二进制 SHA256 与 `ldd`）
- [ ] HPL：CPU 与 GPU 各有基线 + 单变量对照表 + 最优配置 2 次复跑（全部 `PASSED`，无 swap）
- [ ] HPCG：CPU 与 GPU 各有 60s 筛选对照表 + 最优配置 **1800 秒** 2 次复跑（全部 `VALID`）
- [ ] `templates/hpl_runs.csv` 与 `templates/hpcg_runs.csv` 数据与原始日志一一对应
- [ ] 形成 HPL 与 HPCG 的初版中文/英文分析草稿（含效率核算、分项耗时图、源码级瓶颈说明），为初赛 Proposal 与后续 W7900D 平台迁移做好准备
