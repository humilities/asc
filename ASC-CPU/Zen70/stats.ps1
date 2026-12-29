param([string]$Log='verified.log')
$lines=Get-Content -LiteralPath (Join-Path $PSScriptRoot $Log) -Encoding UTF8
$sha=(Get-FileHash (Join-Path $PSScriptRoot 'HPL.dat')).Hash
$items=foreach ($line in $lines){
    if ($line -match '^开始 (\S+) N=(\d+) 线程=(\d+) 模式=(\w+)'){
        $name=$Matches[1]; $mode=$Matches[4]; $pass=$false; $t=$null; $r=$null
    }
    if ($line -match '^全程秒数 (\d+)') {$wall=[int]$Matches[1]}
    if ($line -match '^WRC06R8C48c\s+211\s+70000\s+384\s+1\s+1\s+([\d.]+)\s+([\d.eE+-]+)') {
        $t=[double]$Matches[1]; $v=[double]$Matches[2]
    }
    if ($line -match '^\|\|Ax.*=\s+([\d.eE+-]+).*PASSED') {$r=$Matches[1];$pass=$true}
    if ($line -match '^完成 (zen[123]|fixed)$'){
        if (!$pass -or !$t -or !$r -or $name -ne $Matches[1]){throw '无有效数据'}
        if ($Log -ne 'zen.log' -and !($lines -match "^$sha  $name/HPL.dat")) {throw '输入文件校验不一致'}
        [pscustomobject]@{轮次=$name;模式=$mode;N=70000;NB=384;P=1;Q=1;线程=16;算法='WRC06R8C48c';SWP=211;求解秒数=$t;全程秒数=$wall;GFLOPS=$v;与目标差值=[math]::Round($v-869,2);残差=$r;校验='PASSED';目录="$($lines[0])/$name"}
    }
}
if (!$items){throw '没有可用的结果'}
$items | Format-Table 轮次,模式,求解秒数,全程秒数,GFLOPS,与目标差值,残差,校验
if($Log -ne 'zen.log'){$items | Export-Csv (Join-Path $PSScriptRoot 'results.csv') -NoTypeInformation -Encoding utf8BOM}
$vals=@($items | Where-Object 模式 -eq socket | Select-Object -ExpandProperty GFLOPS | Sort-Object)
if ($vals.Count -eq 3) {
    $median=$vals[1]; $best=($items.GFLOPS|Measure-Object -Maximum).Maximum
    "中位数 $median 相对AOCL提升 $([math]::Round(100*($median/783.38-1),2))% 最高 $best 相对目标 $([math]::Round(100*($best/869-1),3))%"
}
