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
# Só para esta máquina sem placa: o jogo lê este arquivo se ele estiver ao lado do executável.
Set-Content (Join-Path $pasta "ATOLEIRO/override.cfg") @"
[rendering]
anti_aliasing/quality/msaa_3d=0
lights_and_shadows/directional_shadow/size=1024
lights_and_shadows/directional_shadow/soft_shadow_filter_quality=0
lights_and_shadows/positional_shadow/atlas_size=1024
environment/volumetric_fog/volume_size=32
environment/volumetric_fog/volume_depth=32
"@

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
$carreira = Join-Path $dados "carreira.json"
$fim = 0
# Espaço pula a abertura e o prólogo; Enter escolhe "Nova carreira", que já vem marcada no menu. Insiste até o jogo salvar.
for ($t = 15; $t -le 1200; $t += 15) {
	Start-Sleep 15
	if ($jogo.HasExited) { break }
	$nome = "{0:d4}" -f $t
	Fotografar $nome
	if ($t % 120 -eq 0) { Imprimir $nome }
	if ($fim -eq 0 -and (Test-Path $carreira)) {
		Write-Host "Carreira criada aos $t s"
		$fim = $t + 120
	}
	if ($fim -gt 0 -and $t -ge $fim) { Imprimir $nome; break }
	if ($fim -eq 0 -and $t % 30 -eq 0) { [System.Windows.Forms.SendKeys]::SendWait($(if ($t % 60 -eq 0) { "{ENTER}" } else { " " })) }
}
$morreu = $jogo.HasExited
if ($morreu) { Write-Host "O jogo fechou sozinho, codigo $($jogo.ExitCode)" } else { $jogo.Kill(); $jogo.WaitForExit() }
Copy-Item $registro fotos/ -ErrorAction SilentlyContinue
Get-Content $registro -ErrorAction SilentlyContinue
$entrou = Test-Path $carreira
Write-Host "Carreira criada: $entrou"
if ($morreu -or -not $entrou -or (Select-String -Path $registro -Pattern "^\s*(SCRIPT )?ERROR" -Quiet)) { exit 1 }
