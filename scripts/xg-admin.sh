#!/bin/bash
# XG5000(관리자 권한) 검증용 관리자 명령 실행기.
#   xg-admin.sh start        UAC 한 번 → 숨은 관리자 PowerShell이 명령 폴더를 감시
#   xg-admin.sh run [초]     stdin의 PowerShell 스크립트를 관리자 권한으로 실행하고 출력 표시
#   xg-admin.sh stop         실행기 종료
# WSL에서 쓴다. 명령 폴더는 Windows의 %LOCALAPPDATA%\Temp\xgtest.
W="$(cmd.exe /c 'echo %LOCALAPPDATA%' 2>/dev/null | tr -d '\r')\\Temp\\xgtest"
D=$(wslpath -u "$W")
mkdir -p "$D/cmd"
case "$1" in
start)
  cat > "$D/runner.ps1" <<'PS'
$d = "$env:LOCALAPPDATA\Temp\xgtest\cmd"
[Console]::OutputEncoding = [Text.Encoding]::UTF8
while ($true) {
  Get-ChildItem $d -Filter *.ps1 | Sort-Object Name | ForEach-Object {
    $o = $_.FullName -replace '\.ps1$','.out'
    try { & $_.FullName *>&1 | Out-String -Width 400 | Set-Content -Encoding UTF8 "$o.tmp" } catch { $_ | Out-String | Set-Content -Encoding UTF8 "$o.tmp" }
    Remove-Item $_.FullName; Move-Item "$o.tmp" $o -Force
  }
  if (Test-Path "$d\STOP") { Remove-Item "$d\STOP"; break }
  Start-Sleep -Milliseconds 300
}
PS
  powershell.exe -NoProfile -Command "Start-Process powershell -Verb RunAs -WindowStyle Hidden -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File','$W\runner.ps1'" | tr -d '\r'
  echo started ;;
run)
  n=c$(date +%s%N); { printf "\xef\xbb\xbf"; cat; } > "$D/cmd/$n.tmp" && mv "$D/cmd/$n.tmp" "$D/cmd/$n.ps1"
  t=$(( ${2:-60} * 10 / 3 ))
  for i in $(seq 1 $t); do [ -f "$D/cmd/$n.out" ] && { tr -d '\r' < "$D/cmd/$n.out"; rm "$D/cmd/$n.out"; exit 0; }; sleep 0.3; done
  rm -f "$D/cmd/$n.ps1"; echo TIMEOUT; exit 1 ;;
stop) touch "$D/cmd/STOP"; echo stop requested ;;
*) echo "usage: $0 start|run [sec]|stop"; exit 2 ;;
esac
