# Extrai o .zip como um jogador faria, abre o jogo, entra na carreira e fotografa a tela.
# Falha se o processo morrer ou o registro do jogo tiver erro. Roda no GitHub Actions (sem placa de vídeo: D3D12 por software).
param([string]$Zip)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
New-Item -ItemType Directory -Force fotos | Out-Null
$pasta = Join-Path $env:RUNNER_TEMP "amigo"
Expand-Archive (Resolve-Path $Zip) $pasta
$exe = Join-Path $pasta "ATOLEIRO/ATOLEIRO.exe"
$dados = Join-Path $env:APPDATA "Godot/app_userdata/ATOLEIRO"
$registro = Join-Path $dados "logs/godot.log"
New-Item -ItemType Directory -Force $dados | Out-Null
Set-Content (Join-Path $dados "ajustes.cfg") "[imagem]`nqualidade=2"

function Fotografar([string]$nome) {
	$area = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
	$img = New-Object System.Drawing.Bitmap $area.Width, $area.Height
	[System.Drawing.Graphics]::FromImage($img).CopyFromScreen($area.Location, [System.Drawing.Point]::Empty, $area.Size)
	$img.Save((Join-Path (Resolve-Path fotos) "$nome.png"))
}

$jogo = Start-Process $exe -ArgumentList "--windowed", "--resolution", "640x360", "--audio-driver", "Dummy" -PassThru
$teclas = @{ 30 = " "; 150 = "{ENTER}"; 270 = " " }
for ($t = 15; $t -le 420; $t += 15) {
	Start-Sleep 15
	if ($jogo.HasExited) { break }
	Fotografar ("{0:d3}" -f $t)
	if ($teclas.ContainsKey($t)) { [System.Windows.Forms.SendKeys]::SendWait($teclas[$t]) }
}
$morreu = $jogo.HasExited
if ($morreu) { Write-Host "O jogo fechou sozinho, codigo $($jogo.ExitCode)" } else { $jogo.Kill(); $jogo.WaitForExit() }
Copy-Item $registro fotos/ -ErrorAction SilentlyContinue
Get-Content $registro -ErrorAction SilentlyContinue
if ($morreu -or (Select-String -Path $registro -Pattern "^\s*(SCRIPT )?ERROR" -Quiet)) { exit 1 }
