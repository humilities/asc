param([string]$Path = "$PSScriptRoot/compare70.log")
$lines = Get-Content -LiteralPath $Path -Encoding utf8
$out = Join-Path $PSScriptRoot (Split-Path -Leaf $lines[0])
if (!(Test-Path -LiteralPath $out)) {New-Item -ItemType Directory -Path $out | Out-Null}
$rows = foreach($line in $lines) {
    if ($line -match '^开始 (OpenBLAS|AOCL) (\d+)$') {
        $lib=$Matches[1]; $id=[int]$Matches[2]; $ok=$false; $hash=''; $bin=''; $residual=''; $params=$false; $data=$null
    }
    if ($line -match '^Exit: 0 \| Wall: (\d+)s \| Dir: (.*)') { $wall=$Matches[1]; $dir=$Matches[2] }
    if ($line -match '^stdout.log:W[RC]') {$data=$line -split '\s+'}
    if ($line -match '^stdout.log:.*=\s+([0-9.eE+-]+).*PASSED') {$ok=$true; $residual=$Matches[1]}
    if ($line -match '^RANKS=1 P=1 Q=1 N=70000 NB=384 .*THREADS=16 ') {$params=$true}
    if ($line -match '^HPL_BIN_SHA256=(.+)') {$bin=$Matches[1]}
    if ($line -match '^([0-9a-f]{64})\s+.*/HPL.dat$') {$hash=$Matches[1]}
    if ($line -match '^完成 ') {
        if (!$ok -or !$params -or !$hash -or !$bin -or !$data -or ($data[1..4] -join ' ') -ne '70000 384 1 1') {throw "第 $id 轮数据不完整"}
        [pscustomobject]@{轮次=$id;工具链=$lib;N=70000;NB=384;P=1;Q=1;线程=16;求解秒数=$data[5];总秒数=$wall;GFLOPS=[double]$data[6];残差=$residual;校验='PASSED';服务器目录=$dir;输入校验值=$hash;程序校验值=$bin}
    }
}
if ($rows) {
    if (@($rows.输入校验值 | Sort-Object -Unique).Count -ne 1) {throw '输入不一致'}
    $rows | Export-Csv "$out/results.csv" -NoTypeInformation -Encoding utf8BOM
    $rows | Format-Table 轮次,工具链,求解秒数,总秒数,GFLOPS,校验
    if ($rows.Count -eq 6) {
        foreach($lib in 'OpenBLAS','AOCL') {
            $v=@($rows | Where-Object 工具链 -eq $lib | Select-Object -ExpandProperty GFLOPS | Sort-Object)
            if ($v.Count -ne 3) {throw '轮数有误'}
            $mean=($v | Measure-Object -Average).Average
            "$lib 中位数 $($v[1])，均值 $([math]::Round($mean,2))，极差占中位数 $([math]::Round(100*($v[2]-$v[0])/$v[1],2))%"
            if($lib -eq 'OpenBLAS'){$base=$v[1]}else{"提升 $([math]::Round(100*($v[1]/$base-1),2))%，与869差 $([math]::Round(100*($v[1]/869-1),2))%"}
        }
    }
}
