<#
.SYNOPSIS
    Verifica se o agente "NLCS Agent" (EduIQ.com) e o arquivo
    C:\ProgramData\pbtmp245.html ainda existem na estacao.

.DESCRIPTION
    Script de verificacao pos-remocao. Nao altera nada no sistema
    e nao requer elevacao.

.EXAMPLE
    .\Verify-NLCS.ps1
.EXAMPLE
    iwr https://github.com/kamilla3t/remove-virus-glitter/raw/main/Verify-NLCS.ps1 | iex
#>

$ErrorActionPreference = 'SilentlyContinue'

$checks = [ordered]@{
    'Servico NLCS Agent' = [bool](Get-CimInstance Win32_Service -Filter "Name='NLCS Agent'")
    'Processos csp_*'    = [bool](Get-Process -Name 'csp_ctrlagent', 'csp_ctrlagentsvc', 'csp_agtconfig')
    'Diretorio nlcspro'  = [bool](Test-Path 'C:\Windows\SysWOW64\nlcspro')
    'nlcspro.ini'        = [bool](Test-Path 'C:\Windows\SysWOW64\nlcspro.ini')
    'Arquivos pbtmp'     = [bool](Get-ChildItem 'C:\ProgramData' -Filter 'pbtmp*' -Force)
    'Chave de servico'   = [bool](Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\NLCS Agent')
    'Driver WinDivert'   = [bool](Get-CimInstance Win32_SystemDriver | Where-Object { $_.Name -match 'WinDivert' })
}

Write-Host "`n=== VERIFICACAO POS-REMOCAO ===" -ForegroundColor Cyan

$clean = $true
foreach ($key in $checks.Keys) {
    if ($checks[$key]) {
        $clean = $false
        Write-Host ("  {0,-22} {1}" -f $key, 'PRESENTE') -ForegroundColor Red
    }
    else {
        Write-Host ("  {0,-22} {1}" -f $key, 'AUSENTE') -ForegroundColor Green
    }
}

Write-Host ''
if ($clean) { Write-Host 'RESULTADO: SISTEMA LIMPO' -ForegroundColor Green }
else { Write-Host 'RESULTADO: RESIDUOS ENCONTRADOS - execute Remove-NLCS.ps1' -ForegroundColor Red }

# --------------------------------------------------------------------------
# Varredura adicional de arquivos.
# Usa dir /s /b (nativo) em vez de Get-ChildItem -Recurse, que e muito mais
# lento em C:\Windows e C:\Users.
#
# Importante: varre APENAS as raizes onde o agente realmente se instala
# (C:\Windows e C:\ProgramData). Incluir C:\Users gera falsos positivos com
# documentos do usuario cujo nome contenha "nlcs" ou "pbtmp" (relatorios,
# logs e proprios scripts deste repositorio).
# --------------------------------------------------------------------------
Write-Host "`n=== VARREDURA ADICIONAL (raizes do sistema: C:\Windows, C:\ProgramData) ===" -ForegroundColor Cyan

$roots    = @('C:\Windows', 'C:\ProgramData')
$patterns = @('nlcs*', 'pbtmp*', 'eduiq*')

$hits = 0
foreach ($root in $roots) {
    if (-not (Test-Path $root)) { continue }
    foreach ($pat in $patterns) {
        $found = cmd /c "dir `"$root\$pat`" /s /b /a-d 2>nul"
        foreach ($line in $found) {
            if ($line -and $line.Trim()) {
                $hits++
                Write-Host "  ARQ: $($line.Trim())" -ForegroundColor Red
            }
        }
    }
}

$regHits = Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Services', 'HKLM:\SOFTWARE', 'HKCU:\SOFTWARE' -Recurse |
    Where-Object { $_.PSChildName -match 'nlcs|eduiq' }
$regHits | ForEach-Object {
    $hits++
    Write-Host "  REG: $($_.PSChildPath)" -ForegroundColor Red
}

if ($hits -eq 0) {
    Write-Host '  Nenhum arquivo ou registro correspondente encontrado.' -ForegroundColor Green
    Write-Host "`nRESULTADO FINAL: SISTEMA LIMPO`n" -ForegroundColor Green
}
else {
    Write-Host "`nRESULTADO FINAL: $hits OCORRENCIA(S) ENCONTRADA(S)`n" -ForegroundColor Red
}
