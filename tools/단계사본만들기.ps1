# 작업 파일에서 N단계까지만 남긴 사본(종합소득세_신고서_작성기_N단계.html)을 만든다.
#  - 뒤 단계 블록(<!-- ==== ... N+1단계 · ...) 부터 </body> 앞까지 잘라낸다
#  - 맨 위 인수인계 주석에서 N+1단계 이후 절을 잘라낸다
# 사용: powershell -File tools\단계사본만들기.ps1 -Upto 4      (1~4단계 사본을 모두 다시 만든다)
param([int]$Upto = 7)
$root = Split-Path $PSScriptRoot -Parent
$src  = Join-Path $root '종합소득세_신고서_작성기.html'
$t    = [IO.File]::ReadAllText($src, [Text.Encoding]::UTF8)
$utf8 = New-Object Text.UTF8Encoding($false)

for ($n = 1; $n -le $Upto; $n++) {
  $s = $t
  # 1) 뒤 단계 코드 블록 잘라내기
  $mark = "`n " + ($n + 1) + '단계 · '
  $i = $s.IndexOf($mark)
  if ($i -ge 0) { $b = $s.LastIndexOf('<!-- ====', $i); $e = $s.LastIndexOf('</body>'); $s = $s.Substring(0, $b) + $s.Substring($e) }
  # 2) 맨 위 인수인계 주석에서 뒤 단계 절 잘라내기
  $h1 = $s.IndexOf("`n ── 인수인계: " + ($n + 1) + '단계')
  if ($h1 -ge 0) {
    $close = $s.IndexOf("`n-->")
    $h2 = $s.LastIndexOf("`n ────", $close)
    $s = $s.Substring(0, $h1) + $s.Substring($h2)
  }
  $out = Join-Path $root ("종합소득세_신고서_작성기_{0}단계.html" -f $n)
  [IO.File]::WriteAllText($out, $s, $utf8)
  "{0}단계 사본: {1:N0} bytes" -f $n, (Get-Item $out).Length
}
