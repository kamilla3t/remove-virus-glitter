<#
.SYNOPSIS
    Remove o agente de monitoramento/filtragem "NLCS Agent" (EduIQ.com) e o arquivo
    C:\ProgramData\pbtmp245.html gerado por ele.

.DESCRIPTION
    Script removedor idempotente. Executa as seguintes operacoes:
      1. Para o servico "NLCS Agent"
      2. Encerra os processos csp_ctrlagent / csp_ctrlagentsvc / csp_agtconfig
      3. Descarrega/remove o driver WinDivert, se registrado
      4. Remove o servico (sc delete)
      5. Remove o diretorio C:\Windows\SysWOW64\nlcspro
      6. Remove os arquivos C:\ProgramData\pbtmp*.html
      7. Remove residuos (nlcspro.ini e chave de servico no registro)
      8. Executa verificacao final

    Requer elevacao (Administrator). O script eleva-se automaticamente.

.EXAMPLE
    .\Remove-NLCS.ps1
.EXAMPLE
    iwr https://github.com/kamilla3t/remove-virus-glitter/raw/main/Remove-NLCS.ps1 | iex
#>

$ErrorActionPreference = 'Continue'

$ScriptUrl  = 'https://github.com/kamilla3t/remove-virus-glitter/raw/main/Remove-NLCS.ps1'
$LogPath    = Join-Path $env:PUBLIC 'remocao_nlcs.log'

function Write-Log([string]$Message) {
    $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
    Add-Content -Path $LogPath -Value $line -Encoding UTF8
}

# ------------------------------------------------------------------ elevacao
$identity  = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
$isAdmin   = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
    Write-Host 'Elevacao necessaria - clique em SIM no prompt do UAC...' -ForegroundColor Yellow

    if ($PSCommandPath) {
        $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $PSCommandPath)
    }
    else {
        # Executado via iwr | iex: nao ha arquivo em disco, entao rebaixamos o conteudo.
        try {
            $web = New-Object System.Net.WebClient
            $web.Encoding = [System.Text.Encoding]::UTF8
            $source = $web.DownloadString($ScriptUrl)
        }
        catch {
            Write-Host "Falha ao obter o script remoto: $($_.Exception.Message)" -ForegroundColor Red
            exit 1
        }
        $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($source))
        $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-EncodedCommand', $encoded)
    }

    Start-Process -FilePath 'powershell.exe' -ArgumentList $argList -Verb RunAs -Wait
    exit
}

# ------------------------------------------------------------------ execucao
Write-Log '=== INICIO DA REMOCAO - NLCS Agent / pbtmp245.html ==='
Write-Log "Maquina: $env:COMPUTERNAME  Usuario: $env:USERNAME"

Write-Host "`n[1/8] Parando servico 'NLCS Agent'..." -ForegroundColor Cyan
Write-Log '[1/8] Parando servico NLCS Agent...'
if (Get-CimInstance Win32_Service -Filter "Name='NLCS Agent'" -ErrorAction SilentlyContinue) {
    Stop-Service -Name 'NLCS Agent' -Force -ErrorAction SilentlyContinue
    & sc.exe stop 'NLCS Agent' 2>&1 | Out-Null
    Start-Sleep -Seconds 3
    Write-Log '        Servico parado.'
}
else { Write-Log '        Servico nao encontrado.' }

Write-Host '[2/8] Encerrando processos csp_*...' -ForegroundColor Cyan
Write-Log '[2/8] Encerrando processos csp_*...'
Get-Process -Name 'csp_ctrlagent', 'csp_ctrlagentsvc', 'csp_agtconfig' -ErrorAction SilentlyContinue |
    ForEach-Object {
        Write-Log "        Encerrando $($_.ProcessName) (PID $($_.Id))"
        Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue
    }
Start-Sleep -Seconds 2
if (Get-Process -Name 'csp_ctrlagent', 'csp_ctrlagentsvc', 'csp_agtconfig' -ErrorAction SilentlyContinue) {
    Write-Log '        AVISO: algum processo csp_* continua ativo.'
}
else { Write-Log '        Processos csp_* encerrados.' }

Write-Host '[3/8] Verificando driver WinDivert...' -ForegroundColor Cyan
Write-Log '[3/8] Verificando driver WinDivert...'
$drivers = Get-CimInstance Win32_SystemDriver -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match 'WinDivert' -or ($_.PathName -and $_.PathName -match 'nlcs') }
if ($drivers) {
    $drivers | ForEach-Object {
        Write-Log "        Driver $($_.Name) encontrado - removendo"
        & sc.exe stop $_.Name 2>&1 | Out-Null
        Start-Sleep -Seconds 1
        & sc.exe delete $_.Name 2>&1 | Out-Null
    }
}
else { Write-Log '        Nenhum driver registrado no SCM.' }

Write-Host '[4/8] Removendo servico...' -ForegroundColor Cyan
Write-Log '[4/8] Removendo servico...'
if (Get-CimInstance Win32_Service -Filter "Name='NLCS Agent'" -ErrorAction SilentlyContinue) {
    $result = & sc.exe delete 'NLCS Agent' 2>&1
    Write-Log "        sc delete: $result"
}
else { Write-Log '        Servico ja inexistente.' }

Write-Host '[5/8] Removendo C:\Windows\SysWOW64\nlcspro ...' -ForegroundColor Cyan
Write-Log '[5/8] Removendo C:\Windows\SysWOW64\nlcspro...'
$dir = 'C:\Windows\SysWOW64\nlcspro'
if (Test-Path $dir) {
    Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    if (Test-Path $dir) {
        Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
    }
    if (Test-Path $dir) {
        Write-Log '        AVISO: diretorio parcialmente removido. Restos:'
        Get-ChildItem $dir -Recurse -Force -ErrorAction SilentlyContinue |
            ForEach-Object { Write-Log "          $($_.FullName)" }
    }
    else { Write-Log '        Diretorio removido com sucesso.' }
}
else { Write-Log '        Diretorio nao existe.' }

Write-Host '[6/8] Removendo arquivos pbtmp...' -ForegroundColor Cyan
Write-Log '[6/8] Removendo arquivos pbtmp em C:\ProgramData...'
$pb = Get-ChildItem 'C:\ProgramData' -Filter 'pbtmp*' -File -Force -ErrorAction SilentlyContinue
if ($pb) {
    $pb | ForEach-Object {
        Remove-Item $_.FullName -Force -ErrorAction SilentlyContinue
        if (Test-Path $_.FullName) { Write-Log "        FALHOU: $($_.FullName)" }
        else { Write-Log "        Removido: $($_.FullName)" }
    }
}
else { Write-Log '        Nenhum arquivo pbtmp encontrado.' }

Write-Host '[7/8] Verificando residuos...' -ForegroundColor Cyan
Write-Log '[7/8] Verificando residuos...'

$iniFile = 'C:\Windows\SysWOW64\nlcspro.ini'
if (Test-Path $iniFile) {
    Remove-Item $iniFile -Force -ErrorAction SilentlyContinue
    Write-Log '        nlcspro.ini removido.'
}
else { Write-Log '        nlcspro.ini inexistente.' }

$svcKey = 'HKLM:\SYSTEM\CurrentControlSet\Services\NLCS Agent'
if (Test-Path $svcKey) {
    Remove-Item $svcKey -Recurse -Force -ErrorAction SilentlyContinue
    Write-Log '        Chave de servico removida.'
}
else { Write-Log '        Chave de servico inexistente.' }

Write-Host '[8/8] Verificacao final...' -ForegroundColor Cyan
Write-Log '[8/8] VERIFICACAO FINAL'

$checks = [ordered]@{
    'Servico NLCS Agent' = [bool](Get-CimInstance Win32_Service -Filter "Name='NLCS Agent'" -ErrorAction SilentlyContinue)
    'Processos csp_*'    = [bool](Get-Process -Name 'csp_ctrlagent', 'csp_ctrlagentsvc', 'csp_agtconfig' -ErrorAction SilentlyContinue)
    'Diretorio nlcspro'  = [bool](Test-Path $dir)
    'nlcspro.ini'        = [bool](Test-Path $iniFile)
    'Arquivos pbtmp'     = [bool](Get-ChildItem 'C:\ProgramData' -Filter 'pbtmp*' -Force -ErrorAction SilentlyContinue)
    'Chave de servico'   = [bool](Test-Path $svcKey)
}

$found = 0
foreach ($key in $checks.Keys) {
    if ($checks[$key]) { $found++; $status = 'AINDA PRESENTE'; $color = 'Red' }
    else { $status = 'REMOVIDO'; $color = 'Green' }
    Write-Host ("  {0,-22} {1}" -f $key, $status) -ForegroundColor $color
    Write-Log ("  {0,-22} {1}" -f $key, $status)
}

Write-Host ''
if ($found -eq 0) {
    Write-Host 'RESULTADO: SISTEMA LIMPO - nenhum residuo encontrado.' -ForegroundColor Green
    Write-Log 'RESULTADO: SISTEMA LIMPO - nenhum residuo encontrado.'
}
else {
    Write-Host "RESULTADO: $found RESIDUO(S) ENCONTRADO(S). Revise manualmente." -ForegroundColor Red
    Write-Log "RESULTADO: $found RESIDUO(S) ENCONTRADO(S)."
}
Write-Log '=== FIM DA REMOCAO ==='

Write-Host "`nLog completo: $LogPath`n" -ForegroundColor DarkGray
