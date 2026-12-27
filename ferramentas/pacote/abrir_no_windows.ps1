# Extrai o .zip como um jogador faria, abre o jogo, entra na carreira e fotografa a tela.
# Falha se o processo morrer, se a carreira não for criada ou se o registro do jogo tiver erro.
# Roda no GitHub Actions, sem placa de vídeo: D3D12 por software, pedido direto porque lá não há Vulkan.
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

# A foto também sai no registro da execução, em texto: dá para ver sem baixar o artefato.
function Imprimir([string]$nome) {
	$img = [System.Drawing.Image]::FromFile((Join-Path (Resolve-Path fotos) "$nome.png"))
	$menor = New-Object System.Drawing.Bitmap $img, 512, ([int](512 * $img.Height / $img.Width))
	$fluxo = New-Object System.IO.MemoryStream
	$menor.Save($fluxo, [System.Drawing.Imaging.ImageFormat]::Jpeg)
	Write-Host "FOTO $nome $([Convert]::ToBase64String($fluxo.ToArray()))"
}

$jogo = Start-Process $exe -ArgumentList "--windowed", "--resolution", "640x360", "--audio-driver", "Dummy", "--rendering-driver", "d3d12" -PassThru
$teclas = @{ 30 = " "; 150 = "{ENTER}"; 270 = " " }
for ($t = 15; $t -le 420; $t += 15) {
	Start-Sleep 15
	if ($jogo.HasExited) { break }
	$nome = "{0:d3}" -f $t
	Fotografar $nome
	if ($t -in 30, 150, 270, 345, 420) { Imprimir $nome }
	if ($teclas.ContainsKey($t)) { [System.Windows.Forms.SendKeys]::SendWait($teclas[$t]) }
}
$morreu = $jogo.HasExited
if ($morreu) { Write-Host "O jogo fechou sozinho, codigo $($jogo.ExitCode)" } else { $jogo.Kill(); $jogo.WaitForExit() }
Copy-Item $registro fotos/ -ErrorAction SilentlyContinue
Get-Content $registro -ErrorAction SilentlyContinue
$entrou = Test-Path (Join-Path $dados "carreira.json")
Write-Host "Carreira criada: $entrou"
if ($morreu -or -not $entrou -or (Select-String -Path $registro -Pattern "^\s*(SCRIPT )?ERROR" -Quiet)) { exit 1 }
