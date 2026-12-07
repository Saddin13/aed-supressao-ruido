# Converte um audio .m4a (gravador do celular/Windows) para .wav PCM 16 bits,
# que e o formato que o Octave le. Usa o decodificador que ja vem no Windows
# (Media Foundation), entao nao precisa instalar nada.
#
# Uso (no PowerShell, dentro da pasta do projeto):
#   powershell -ExecutionPolicy Bypass -File converter_para_wav.ps1 audio\gravacao.m4a audio\entrada.wav

param(
    [Parameter(Mandatory = $true)][string]$Entrada,
    [Parameter(Mandatory = $true)][string]$Saida
)

$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null = [Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
$null = [Windows.Storage.StorageFolder, Windows.Storage, ContentType = WindowsRuntime]
$null = [Windows.Media.Transcoding.MediaTranscoder, Windows.Media.Transcoding, ContentType = WindowsRuntime]
$null = [Windows.Media.MediaProperties.MediaEncodingProfile, Windows.Media.MediaProperties, ContentType = WindowsRuntime]

# Helpers para esperar as operacoes assincronas do WinRT
$asTaskGeneric = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and
    $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
$asTaskProgress = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and
    $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncActionWithProgress`1' })[0]

function Wait-Op($op, [Type]$tipo) {
    $task = $asTaskGeneric.MakeGenericMethod($tipo).Invoke($null, @($op))
    $task.Wait() | Out-Null
    $task.Result
}

$caminhoEntrada = (Resolve-Path $Entrada).Path
$caminhoSaida = [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $Saida))
$pastaSaida = [System.IO.Path]::GetDirectoryName($caminhoSaida)
$nomeSaida = [System.IO.Path]::GetFileName($caminhoSaida)

$arqEntrada = Wait-Op ([Windows.Storage.StorageFile]::GetFileFromPathAsync($caminhoEntrada)) ([Windows.Storage.StorageFile])
$pasta = Wait-Op ([Windows.Storage.StorageFolder]::GetFolderFromPathAsync($pastaSaida)) ([Windows.Storage.StorageFolder])
$arqSaida = Wait-Op ($pasta.CreateFileAsync($nomeSaida, [Windows.Storage.CreationCollisionOption]::ReplaceExisting)) ([Windows.Storage.StorageFile])

# Perfil WAV mantendo a taxa de amostragem e o numero de canais do original
$origem = Wait-Op ([Windows.Media.MediaProperties.MediaEncodingProfile]::CreateFromFileAsync($arqEntrada)) ([Windows.Media.MediaProperties.MediaEncodingProfile])
$perfil = [Windows.Media.MediaProperties.MediaEncodingProfile]::CreateWav([Windows.Media.MediaProperties.AudioEncodingQuality]::High)
$perfil.Audio.SampleRate = $origem.Audio.SampleRate
$perfil.Audio.ChannelCount = $origem.Audio.ChannelCount
$perfil.Audio.BitsPerSample = 16

$conversor = New-Object Windows.Media.Transcoding.MediaTranscoder
$preparo = Wait-Op ($conversor.PrepareFileTranscodeAsync($arqEntrada, $arqSaida, $perfil)) ([Windows.Media.Transcoding.PrepareTranscodeResult])
if (-not $preparo.CanTranscode) {
    throw "Nao foi possivel converter: $($preparo.FailureReason)"
}
$task = $asTaskProgress.MakeGenericMethod([double]).Invoke($null, @($preparo.TranscodeAsync()))
$task.Wait() | Out-Null

Write-Output ("Convertido: {0} -> {1} ({2} Hz, {3} canal(is), 16 bits)" -f `
    $caminhoEntrada, $caminhoSaida, $perfil.Audio.SampleRate, $perfil.Audio.ChannelCount)
