from pathlib import Path
import re,csv,statistics as st
d=Path(__file__).resolve().parent
log=(d/('recovered.log' if (d/'recovered.log').exists() else 'progress.log')).read_text(encoding='utf8',errors='replace').splitlines()
print(log[0],*[l[:110] for l in log[-3:]],sep='\n')
def save(name,header,rows):
    with (d/name).open('w',newline='',encoding='utf-8-sig') as f:
        w=csv.writer(f)
        w.writerow(header.split())
        w.writerows(rows)
rows,ef,sys=[],[],[]
for b in re.split(r'(?m)^(?:检查|复查) ','\n'.join(log))[1:]:
    m=re.search(r'(?m)^完成 (P(\d)R(\d)(?:_\d+)?)',b)
    if not m:continue
    key,p,r=m.groups()
    t,g=re.search(r'(?m)^W[RC]\S+\s+211\s+70000\s+384\s+1\s+1\s+([\d.]+)\s+([0-9.eE+-]+)',b).groups()
    res=re.search(r'(?m)^\s*\|\|Ax-b\|\|.*?=\s*([\d.eE+-]+).*PASSED',b).group(1)
    assert 'FAILED' not in b
    a=re.findall(r'(?im)^\s*(\d+)\s+([\d.]+)%\s+([\d.]+)ghz',b)
    ef.extend((key,*x) for x in a)
    f=[float(x[2]) for x in a]
    s=[l.split(',') for l in b.splitlines() if re.match(r'^\d+\.\d+,',l)]
    sys.extend((key,*x) for x in s)
    rows.append([key,p,r,t,float(g),st.median(f),min(f),max(f),len(f),len(s),res,'通过'])
    print(*rows[-1])
save('results.csv','组别 PFACT RFACT 求解秒 GFLOPS eFreq中位GHz 最小GHz 最大GHz 频率点数 系统采样数 残差 校验',rows)
save('efreq.csv','组别 列数 完成百分比 eFreq_GHz',ef)
save('system.csv','组别 时间戳 来源 '+' '.join('cpu%d_MHz'%i for i in range(16)),sys)
if rows:
    best=max(rows[:9],key=lambda x:x[4])
    vals=[x[4] for x in rows if x[1:3]==best[1:3]]
    peak=max(vals)
    med=st.median(vals)
    print('最高',peak,'最佳组中位数',med)
    scores={tuple(x[1:3]):'%.2f / %.3f'%(x[4],x[5]) for x in rows[:9]}
    lines=['# Zen HPL 面板分解联合测试','', 'AMD EPYC 9124，Zen HPL 2024_10_08，1 个 MPI 进程，16 线程。固定 N=70000、NB=384、NBMIN=48、NDIV=8、P=Q=1。每轮启动前连续检查 3 次 CPU 空闲率、内存和其他基准进程。','',f'已通过校验 {len(rows)}/11 轮。首轮表格每格为 GFLOPS / eFreq 中位数（GHz）。0 为 Left，1 为 Crout，2 为 Right。','','| PFACT ＼ RFACT | 0 | 1 | 2 |','|---|---:|---:|---:|']
    for p in '012':
        lines.append('| '+p+' | '+' | '.join(scores.get((p,r),'—') for r in '012')+' |')
    lines.extend(['',f'首轮当前最高组 {best[0]} 各次成绩为 '+ '、'.join('%.2f'%v for v in vals)+f' GFLOPS。最高 {peak:.2f}，中位数 {med:.2f}，相对 869 的差值分别为 {peak-869:+.2f} 和 {med-869:+.2f} GFLOPS。','','Zen HPL 的 eFreq 为进程 0 在各进度点报告的有效频率，按点取中位数，未按时间加权。system.csv 为每约两秒的系统读数，包含初始化和退出阶段，scaling_cur_freq 不能当作逐核实测频率。只复测首轮最高组，无法单独归因于算法或频率。','','## 分轮记录','','|组别|秒|GFLOPS|eFreq 中位数（GHz）|残差|','|---|---:|---:|---:|---:|'])
    lines.extend(f'|{x[0]}|{x[3]}|{x[4]:.2f}|{x[5]:.4f}|{x[10]}|' for x in rows)
    (d/'报告.md').write_text('\n'.join(lines)+'\n',encoding='utf8')
