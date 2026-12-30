# oversight - preflight (Windows PowerShell). Autodetect the interception environment.
# Read-only. Mirrors preflight.sh for Windows hosts.
#
# Usage: pwsh scripts/preflight.ps1 [-Serial <adb-serial>]

param([string]$Serial = "")

function Has($name) { [bool](Get-Command $name -ErrorAction SilentlyContinue) }

Write-Host "== oversight preflight =="

Write-Host "`n[tools]"
foreach ($t in @("adb","apktool","jadx","openssl","frida","objection","mitmdump","python")) {
  if (Has $t) { Write-Host "  ok   $t" } else { Write-Host "  MISS $t" }
}

Write-Host "`n[proxy listeners on host]"
$ports = 8080,8081,8082,8083,8888,8889
try {
  $listen = Get-NetTCPConnection -State Listen -ErrorAction Stop
  foreach ($p in $ports) {
    if ($listen | Where-Object { $_.LocalPort -eq $p }) { Write-Host "  listening: $p" }
  }
} catch {
  Write-Host "  (Get-NetTCPConnection unavailable; check your proxy port manually)"
}
Write-Host "  hint: Burp 8080/8081, Caido 8080, mitmproxy 8080/8889"

Write-Host "`n[adb devices]"
if (-not (Has "adb")) { Write-Host "  adb not found - install platform-tools"; exit 0 }
adb start-server 2>$null | Out-Null
(adb devices) | Select-Object -Skip 1 | Where-Object { $_ -match '\S' } | ForEach-Object { "  $_" }

$dev = "adb"
if ($Serial) { $dev = "adb -s $Serial" }
function Prop($k) { (Invoke-Expression "$dev shell getprop $k") -replace "`r","" }

if ((Invoke-Expression "$dev shell true" 2>$null; $LASTEXITCODE -eq 0)) {
  Write-Host "`n[target device]"
  $sdk = Prop "ro.build.version.sdk"
  Write-Host "  sdk     : $sdk"
  Write-Host "  release : $(Prop 'ro.build.version.release')"
  Write-Host "  abi     : $(Prop 'ro.product.cpu.abi')"
  Write-Host "  model   : $(Prop 'ro.product.model')"
  $qemu = "$(Prop 'ro.boot.qemu')$(Prop 'ro.kernel.qemu')"
  if ($qemu -and $qemu -ne "0") { Write-Host "  type    : EMULATOR" } else { Write-Host "  type    : physical (verify)" }

  $id = Invoke-Expression "$dev shell id" 2>$null
  if ($id -match "uid=0") { Write-Host "  root    : yes" }
  else {
    $su = Invoke-Expression "$dev shell su -c id" 2>$null
    if ($su -match "uid=0") { Write-Host "  root    : yes (su)" } else { Write-Host "  root    : no (static-patch route)" }
  }

  if ([int]::TryParse($sdk, [ref]$null)) {
    if ([int]$sdk -ge 34) { Write-Host "  store   : APEX (/apex/com.android.conscrypt/cacerts) - cert-stores.md" }
    elseif ([int]$sdk -ge 24) { Write-Host "  store   : system or static patch" }
    else { Write-Host "  store   : user store trusted" }
  }
}

Write-Host "`nNext: read references/00-triage.md and turn this into a one-line plan."
