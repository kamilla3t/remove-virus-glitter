# remove-virus-glitter

Scripts de remoção e verificação para o agente **`NLCS Agent`** (EduIQ.com) e do
arquivo **`C:\ProgramData\pbtmp245.html`** gerado por ele.

> **Classificação:** software não autorizado / indesejado (UAI) — **não é malware**.
> É um produto comercial assinado digitalmente, com finalidade legítima de gestão de
> laboratório de informática, implantado silenciosamente na estação.

---

## Uso rápido — apenas cole no PowerShell

### Remover

```powershell
iwr https://github.com/kamilla3t/remove-virus-glitter/raw/main/Remove-NLCS.ps1 | iex
```

### Verificar

```powershell
iwr https://github.com/kamilla3t/remove-virus-glitter/raw/main/Verify-NLCS.ps1 | iex
```

> O script de remoção **eleva-se automaticamente**: se o PowerShell não for
> administrador, aparecerá um prompt do UAC — clique em **Sim**.

**Se `iwr` retornar erro de TLS ou de configuração do Internet Explorer**, use a
forma equivalente (força TLS 1.2, exigido pelo GitHub em versões antigas do
PowerShell 5.1):

```powershell
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
iex (New-Object System.Net.WebClient).DownloadString('https://github.com/kamilla3t/remove-virus-glitter/raw/main/Remove-NLCS.ps1')
```

Para verificação:

```powershell
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
iex (New-Object System.Net.WebClient).DownloadString('https://github.com/kamilla3t/remove-virus-glitter/raw/main/Verify-NLCS.ps1')
```

---

## Uso local (baixando o repositório)

```powershell
git clone https://github.com/kamilla3t/remove-virus-glitter.git
cd remove-virus-glitter
.\Remove-NLCS.ps1
.\Verify-NLCS.ps1
```

Se a execução de scripts estiver bloqueada na máquina:

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
.\Remove-NLCS.ps1
```

---

## Atalho no PowerShell (opcional)

Para chamar o script digitando apenas um nome curto, adicione ao seu perfil
(`notepad $PROFILE`):

```powershell
function Remove-NLCS {
    iwr https://github.com/kamilla3t/remove-virus-glitter/raw/main/Remove-NLCS.ps1 | iex
}
function Verify-NLCS {
    iwr https://github.com/kamilla3t/remove-virus-glitter/raw/main/Verify-NLCS.ps1 | iex
}
```

Depois basta digitar:

```powershell
Remove-NLCS
Verify-NLCS
```

---

## O que o script faz

| Etapa | Ação |
|---|---|
| 1 | Para o serviço `NLCS Agent` |
| 2 | Encerra `csp_ctrlagent`, `csp_ctrlagentsvc`, `csp_agtconfig` |
| 3 | Descarrega/remove o driver `WinDivert`, se registrado |
| 4 | Remove o serviço (`sc delete`) |
| 5 | Remove `C:\Windows\SysWOW64\nlcspro\` |
| 6 | Remove `C:\ProgramData\pbtmp*.html` |
| 7 | Remove resíduos (`nlcspro.ini` e chave de serviço no registro) |
| 8 | Executa verificação final |

Os scripts são **idempotentes** — é seguro executar quantas vezes quiser.

O log é gravado em `C:\Users\Public\remocao_nlcs.log`.

---

## Indicadores de comprometimento (IOCs)

**Arquivos e diretórios**

```
C:\Windows\SysWOW64\nlcspro\
C:\Windows\SysWOW64\nlcspro.ini
C:\ProgramData\pbtmp*.html
C:\Windows\SysWOW64\nlcspro\bin\csp_ctrlagent.exe
C:\Windows\SysWOW64\nlcspro\bin\csp_ctrlagentsvc.exe
C:\Windows\SysWOW64\nlcspro\bin\csp_agtconfig.exe
C:\Windows\SysWOW64\nlcspro\bin\WinDivert32.sys
C:\Windows\SysWOW64\nlcspro\bin\WinDivert64.sys
C:\Windows\SysWOW64\nlcspro\config\wb.cfg
```

**Processos**

```
csp_ctrlagent.exe
csp_ctrlagentsvc.exe
csp_agtconfig.exe
```

**Serviço**

```
NLCS Agent
  ImagePath : C:\Windows\SysWOW64\nlcspro\bin\csp_ctrlagentsvc.exe
  Start     : 2 (Automático)
  StartName : LocalSystem
```

**Registro**

```
HKLM\SYSTEM\CurrentControlSet\Services\NLCS Agent
```

**Assinatura digital do software**

```
Subject     : CN=EduIQ.com Damjan Kriznik s.p., O=EduIQ.com Damjan Kriznik s.p., S=Hajdina, C=SI
Issuer      : CN=Sectigo Public Code Signing CA R36, O=Sectigo Limited, C=GB
Serial      : 00B2544DA99556BA7759D596954F35C226
Thumbprint  : 75773D5AE8DA18BDC6460B590DD7437B62BEF02D
```

---

## Consultas de caça (hunting)

```powershell
# Serviços apontando para pastas não padrão do sistema
Get-CimInstance Win32_Service | Where-Object { $_.PathName -match 'SysWOW64\\(?!system32)' }

# Pastas criadas recentemente em C:\Windows\SysWOW64
Get-ChildItem C:\Windows\SysWOW64 -Directory -Force |
    Where-Object { $_.CreationTime -gt (Get-Date).AddDays(-90) }

# Arquivos HTML em C:\ProgramData
Get-ChildItem C:\ProgramData -Filter *.html -File -Force

# Drivers WinDivert carregados
driverquery /v | Select-String -Pattern 'WinDivert'
```

**Eventos do Windows a monitorar**

| Fonte | ID | O que detecta |
|---|---|---|
| System | 7045 | Instalação de novo serviço |
| Security | 4697 | Instalação de serviço |
| Security | 4698/4699 | Criação/remoção de tarefa agendada |
| Sysmon | 1 | Criação de processo (`csp_ctrlagent.exe`) |
| Sysmon | 6 | Carregamento de driver (`WinDivert64.sys`) |
| Sysmon | 11 | Criação de arquivo (`pbtmp*.html` em `C:\ProgramData`) |
| Sysmon | 13 | Modificação de registro de serviço |

---

## Aviso

- Execute **apenas** em estações que você administra ou para as quais tenha
  autorização expressa.
- O software pode ser reinstalado automaticamente por política de grupo, ferramenta
  de gestão de endpoints (SCCM/Intune) ou implantação centralizada. Nesse caso,
  trate a causa na origem, e não apenas a estação.
- Este repositório não se responsabiliza por danos decorrentes do uso indevido.

---

## Licença

MIT
