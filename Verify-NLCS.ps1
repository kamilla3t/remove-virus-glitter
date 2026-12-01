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

Write-Host "`n=== VARREDURA ADICIONAL (nlcs / eduiq / pbtmp) ===" -ForegroundColor Cyan
$hits = 0
Get-ChildItem 'C:\Windows', 'C:\ProgramData', 'C:\Users' -Recurse -Force -Include '*nlcs*', '*pbtmp*', '*eduiq*' -File |
    ForEach-Object {
        $hits++
        Write-Host "  ARQ: $($_.FullName)" -ForegroundColor Red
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
