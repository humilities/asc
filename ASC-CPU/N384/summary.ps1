param([string]$Log="progress.log")
$lines=Get-Content (Join-Path $PSScriptRoot $Log) -Encoding utf8
$rows=foreach($line in $lines){
  if($line -match '^(检查|复查) N=(\d+)'){$idle=@(); $mem=@(); $n=[int]$Matches[2]; $valid=$false;$res=$null;$v=0}
  if($line -match '^CPU空闲 ([\d.]+)% 可用 ([\d.]+) GiB 其他HPL/HPCG 0'){$idle+=[double]$Matches[1];$mem+=[double]$Matches[2]}
  if($line -match '^开始 (N\S+) N=(\d+) 线程=16 模式=fixed'){$dir=$Matches[1]; if ($n -ne [int]$Matches[2]){throw "规模不符"}}
  if($line -match '^全程秒数 (\d+)'){$wall=[int]$Matches[1]}
  if($line -match '^WRC06R8C48c\s+211\s+(\d+)\s+384\s+1\s+1\s+([\d.]+)\s+([\d.eE+-]+)'){
    if([int]$Matches[1] -ne $n){throw '规模不符'}
    $t=[double]$Matches[2];$v=[double]$Matches[3]
  }
  if($line -match '^\|\|Ax.*=\s+([\d.eE+-]+).*PASSED'){$res=$Matches[1];$valid=$true}
  if($line -match '^完成 (N\S+)'){
    if($Matches[1] -ne $dir -or !$valid -or $v -le 0 -or $idle.Count -ne 3){throw '记录不完整'}
    [pscustomobject]@{轮次=$dir;N=$n;NB=384;P=1;Q=1;线程=16;矩阵GiB=[math]::Round(8.0*$n*$n/1GB,2);最低空闲百分比=($idle|Measure-Object -Minimum).Minimum;最低可用GiB=($mem|Measure-Object -Minimum).Minimum;求解秒=$t;全程秒=$wall;GFLOPS=$v;与869差值=[math]::Round($v-869,2);残差=$res;校验='PASSED';目录="$($lines[0])/$dir"}
  }
}
if ($rows) {
 $rows | Export-Csv "$PSScriptRoot/results.csv" -NoTypeInformation -Encoding utf8BOM
 $rows | Format-Table 轮次,矩阵GiB,求解秒,全程秒,GFLOPS,与869差值,校验
 foreach($g in ($rows|Group-Object N)){
  if($g.Count -eq 3){$m=($g.Group.GFLOPS|Sort-Object)[1];"N=$($g.Name) 中位数 $m 相对目标 $([math]::Round(100*($m/869-1),3))%"}
 }
}
