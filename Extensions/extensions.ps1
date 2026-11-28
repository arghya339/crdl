$mdFile = (Invoke-WebRequest -Uri "https://raw.githubusercontent.com/arghya339/crdl/refs/heads/main/Extensions/desktop.md" -UseBasicParsing).Content

$urls = $mdFile -split "`r?`n" | Where-Object { $_ -and $_ -notmatch 'MV2|~~' }

$chromeEXE = "C:\Chromium\chrome.exe"
for ($i = 0; $i -lt $urls.Count; $i++) {
  $url = $urls[$i] -replace '.*\]\(([^)]+)\).*', '$1'
  $i -eq 0 ? (Start-Process -FilePath $chromeEXE -ArgumentList "--new-window", $url) : (Start-Process -FilePath $chromeEXE -ArgumentList $url)
  Start-Sleep -Seconds 1
}
