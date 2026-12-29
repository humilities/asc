from pathlib import Path
import csv, re, statistics
root = Path(__file__).resolve().parent
log=(root/'progress.log').read_text(encoding='utf-8')
rows=[]
for block in re.split(r'(?m)^(?:检查|复查) ', log)[1:]:
    end=re.search(r'完成 (M\d+D\d+(?:_\d+)?)',block)
    if not end: continue
    m,d=map(int,block.split()[0].split(':'))
    assert int(re.search(r'NBMIN +: +(\d+)',block)[1])==m
    assert int(re.search(r'NDIV +: +(\d+)',block)[1])==d
    t,v=re.search(r'(?m)^WRC06R\d+C\d+c +211 +70000 +384 +1 +1 +([\d.]+) +([0-9.eE+-]+)',block).groups()
    res=re.search(r'= +([0-9.eE+-]+) +\.+ PASSED',block)[1]
    a=re.findall(r'CPU空闲 ([\d.]+)% 可用 ([\d.]+) GiB 其他HPL/HPCG 0',block)
    assert len(a)==3 and 'FAILED' not in block
    rows.append([end[1],m,d,float(v),float(t),int(re.search(r'全程秒数 (\d+)',block)[1]),res,'PASSED',min(float(x) for x,y in a),min(float(y) for x,y in a),log.splitlines()[0]+'/'+end[1]])
with (root/'results.csv').open('w',encoding='utf-8-sig',newline='') as f:
    w=csv.writer(f)
    w.writerow('轮次 NBMIN NDIV GFLOPS 求解秒 总秒数 残差 校验 最低空闲百分比 最低可用GiB 服务器目录'.split())
    w.writerows(rows)
grid={(x[1],x[2]):x[3] for x in rows if '_' not in x[0]}
print(len(rows),len(grid),sorted((x[:4] for x in rows),key=lambda x:-x[3])[:5])
table=['| NBMIN / NDIV | 2 | 4 | 6 | 8 |','|---:|---:|---:|---:|---:|']
for m in (16,24,32,48,64,96):
    table.append(f'| {m} | '+' | '.join(f'{grid[m,d]:.2f}' if (m,d) in grid else '—' for d in (2,4,6,8))+' |')
print(*table,sep='\n')
if len(rows)==26 and len(grid)==24 and '结束 0' in log:
    m,d=max(grid,key=grid.get)
    trials=[x[3] for x in rows if (x[1],x[2])==(m,d)]
    assert len(trials)==3
    med=statistics.median(trials)
    best=max(trials)
    print(trials,med,best,min(x[8] for x in rows),min(x[9] for x in rows))
    (root/'报告.md').write_text(f'''# AMD Zen HPL 面板递归参数联合实验

固定 N=70000、NB=384、P=Q=1、16 线程。首轮测试 24 组，复测首轮最快组合两次。26 次求解均通过校验。

## 首轮成绩（GFLOPS）

{chr(10).join(table)}

## 复测

NBMIN={m}，NDIV={d}。三次成绩为 {'、'.join(f'{v:.2f}' for v in trials)} GFLOPS。中位数 {med:.2f}，最高 {best:.2f}，相对目标 869 的差值分别为 {med-869:+.2f} 和 {best-869:+.2f} GFLOPS。其他组合各测一次，不能据此判定相近配置的稳定排名。

## 运行条件

AMD Zen HPL 2024_10_08，Open MPI 4.1.2，OMP_PLACES={{0}}:16:1，OMP_PROC_BIND=close。沿用 NB 扫描的基准配置，仅更改第 17、19 行。每次启动前采样三次，最低 CPU 空闲率 {min(x[8] for x in rows):.2f}%，最低可用内存 {min(x[9] for x in rows):.2f} GiB。服务器目录为 {log.splitlines()[0]}。

[明细](results.csv) · [进度日志](progress.log) · [运行脚本](run.sh)
''',encoding='utf-8')
