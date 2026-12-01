<#
  신고서 묶음 PDF를 지정 폴더에 바로 저장한다 (브라우저 인쇄 창 없이).
  - 작성기 HTML을 임시로 복사해 1~7단계를 자동으로 진행(업체 정보 = 사례의 실습 예시 → 자료 넣기 → 판단 → 모두 확정 → 다음 단계)
  - 7단계의 [전체 인쇄]와 같은 쪽들을 모아 Edge(헤드리스)로 PDF 저장
  - 파일 이름: {상호}_{귀속연도}귀속_종합소득세_신고서묶음.pdf  (작성기 안 bundleFileName())
  - 저장 폴더: 기본은 작성기 옆 '종합소득세 신고서' 폴더, -Folder 로 바꿈

  사용:
    powershell -NoProfile -ExecutionPolicy Bypass -File "tools\신고서묶음_PDF저장.ps1"              # 검증표까지 (12쪽)
    powershell -NoProfile -ExecutionPolicy Bypass -File "tools\신고서묶음_PDF저장.ps1" -NoCheck     # 1~6단계 서식만 (11쪽)
    -Folder "다른 폴더" -FileName "다른 이름" 으로 바꿀 수 있음
#>
param(
  [string]$Html     = (Join-Path $PSScriptRoot '..\종합소득세_신고서_작성기.html'),
  [string]$Folder   = (Join-Path $PSScriptRoot '..\종합소득세 신고서'),
  [string]$FileName = '',
  [switch]$NoCheck
)
$ErrorActionPreference = 'Stop'

$edge = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
          "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $edge) { throw 'Microsoft Edge를 찾지 못했습니다.' }

$Html = (Resolve-Path $Html).Path
New-Item -ItemType Directory -Force $Folder | Out-Null
$Folder = (Resolve-Path $Folder).Path

$withCheck = if ($NoCheck) { 'false' } else { 'true' }
$auto = @"
<script>
/* 자동 진행 — 단계마다 CASE.docs 의 자료를 넣은 것으로 치고 판단·확정·다음 */
(function(){
  state = blank(); state.info = { ...CASE.sample }; applyInfo(state.info); render();   // 업체 정보: 사례의 실습 예시
  const okAll = () => [...document.querySelectorAll('button.confirm')].map(b => b.dataset.card)
    .forEach(id => { const b = document.querySelector('button.confirm[data-card="' + id + '"]'); if (b && !b.disabled) b.click(); });
  for (const s of STEPS){
    const st = stepState(s.no);
    CASE.docs.filter(d => d.step === s.no && d.sample !== false).forEach(d => { st.docs[d.id] = docLabel(d.id); });
    state.current = s.no; render();
    const j = document.querySelector('#judgeBtn'); if (j && !j.disabled) j.click();
    okAll();
    const n = document.querySelector('#nextBtn'); if (n && !n.disabled) n.click();
  }
  const pages = collectBundlePages();
  state.current = STEPS.length; render();
  if ($withCheck){ const c = document.querySelector('[data-form-id="s7-check"]'); if (c) pages.push(c); }
  const R = document.querySelector('#print-root'); R.innerHTML = '';
  pages.forEach(p => { const c = p.cloneNode(true); c.classList.remove('calib'); R.appendChild(c); });
  document.title = bundleFileName();
  document.documentElement.setAttribute('data-pages', pages.length);
  document.documentElement.setAttribute('data-name', bundleFileName());
})();
</script>
"@
$src = [IO.File]::ReadAllText($Html, [Text.Encoding]::UTF8)
$i = $src.LastIndexOf('</body>')
$tmpDir = Join-Path $env:TEMP ('jongso_pdf_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force $tmpDir | Out-Null
$tmpHtml = Join-Path $tmpDir 'bundle.html'
$tmpPdf  = Join-Path $tmpDir 'bundle.pdf'
$tmpDom  = Join-Path $tmpDir 'dom.txt'
[IO.File]::WriteAllText($tmpHtml, $src.Substring(0, $i) + $auto + $src.Substring($i), (New-Object Text.UTF8Encoding $false))
$url = 'file:///' + ($tmpHtml -replace '\\','/')

# 1) 쪽 수·파일 이름 읽기
cmd /c "`"$edge`" --headless=new --disable-gpu --dump-dom `"$url`" > `"$tmpDom`" 2>nul"
$dom = [IO.File]::ReadAllText($tmpDom, [Text.Encoding]::UTF8)
$pages = if ($dom -match 'data-pages="(\d+)"') { [int]$Matches[1] } else { 0 }
if ($pages -eq 0) { throw '자동 진행에 실패했습니다 (인쇄할 쪽이 없음).' }
if (-not $FileName) { $FileName = if ($dom -match 'data-name="([^"]+)"') { $Matches[1] } else { '종합소득세_신고서묶음' } }

# 2) PDF 저장 (임시 폴더에 만든 뒤 옮김)
cmd /c "`"$edge`" --headless=new --disable-gpu --no-pdf-header-footer `"--print-to-pdf=$tmpPdf`" `"$url`" >nul 2>nul"
$wait = 0; while (-not (Test-Path $tmpPdf) -and $wait -lt 60) { Start-Sleep -Milliseconds 500; $wait++ }
if (-not (Test-Path $tmpPdf)) { throw 'PDF를 만들지 못했습니다.' }
$out = Join-Path $Folder ($FileName + '.pdf')
Copy-Item $tmpPdf $out -Force
Remove-Item -Recurse -Force $tmpDir
Write-Output ("저장했습니다: {0}  ({1}쪽)" -f $out, $pages)
