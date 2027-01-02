FROM mcr.microsoft.com/windows/server:ltsc2025 AS base

# Set Shell to PowerShell for all subsequent RUN commands
SHELL ["powershell", "-Command", "$ErrorActionPreference = 'Stop';"]

RUN reg add "HKLM\SYSTEM\CurrentControlSet\Control\FileSystem" /v LongPathsEnabled /t REG_DWORD /d 1 /f

# 1. Install Chocolatey
RUN Set-ExecutionPolicy Bypass -Scope Process -Force; \
    [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor 3072; \
    iex ((New-Object System.Net.WebClient).DownloadString('https://community.chocolatey.org/install.ps1'))

# 2. Install git (the engine build clones with it). Only what the engine build needs goes in base, as
# any change to base rebuilds every engine; the other tools are installed in the final stage.
RUN choco install -y --no-progress git
RUN git config --system core.longpaths true

# 3. Install VS 2026 Build Tools (exit code 3010 = installed, reboot required)
RUN mkdir C:\TEMP
COPY .vsconfig C:/TEMP/.vsconfig
COPY run-installer.ps1 C:/TEMP/run-installer.ps1

RUN curl.exe -fSL --retry 5 -o C:\TEMP\vs_buildtools.exe https://aka.ms/vs/stable/vs_buildtools.exe; \
    if ($LASTEXITCODE -ne 0) { throw ('vs_buildtools download failed, curl exit code ' + $LASTEXITCODE) }; \
    C:\TEMP\run-installer.ps1 -FilePath C:\TEMP\vs_buildtools.exe -TimeoutMinutes 90 -ArgumentList @( \
        '--quiet', '--wait', '--norestart', '--nocache', \
        '--installPath', 'C:\BuildTools', \
        '--config', 'C:\TEMP\.vsconfig', \
        '--remove', 'Microsoft.VisualStudio.Component.Windows10SDK.10240', \
        '--remove', 'Microsoft.VisualStudio.Component.Windows10SDK.10586', \
        '--remove', 'Microsoft.VisualStudio.Component.Windows10SDK.14393', \
        '--remove', 'Microsoft.VisualStudio.Component.Windows81SDK'); \
    if (-not (Test-Path C:\BuildTools\VC\Tools\MSVC\*\bin\Hostx64\x64\cl.exe)) { throw 'cl.exe missing after installing VS Build Tools' }; \
    Remove-Item C:\TEMP\vs_buildtools.exe
# The VS Windows SDK component does not include the SDK's "Debugging Tools for Windows" feature, which is
# the only thing that ships PDBCopy.exe. The installed build's Win64 strip step needs it
# ("Unable to find installed PDBCOPY.EXE, which is required to strip symbols"), so install just that
# feature from the matching standalone SDK installer (10.0.22621.2428).
RUN curl.exe -fsSL --retry 5 -o C:\TEMP\winsdksetup.exe https://go.microsoft.com/fwlink/?linkid=2250105; \
    if ($LASTEXITCODE) { throw 'winsdksetup download failed' }; \
    C:\TEMP\run-installer.ps1 -FilePath C:\TEMP\winsdksetup.exe -TimeoutMinutes 30 -ArgumentList @( \
        '/features', 'OptionId.WindowsDesktopDebuggers', '/quiet', '/norestart', '/ceip', 'off'); \
    Remove-Item C:\TEMP\winsdksetup.exe; \
    if (-not (Test-Path 'C:\Program Files (x86)\Windows Kits\10\Debuggers\x64\PDBCopy.exe')) { throw 'PDBCopy.exe missing after installing Windows SDK debugging tools' }
RUN New-Item -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\rc.exe' -Force; New-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\rc.exe' -Name 'MitigationOptions' -Value 2 -PropertyType QWord -Force

ENV UE_ROOT="C:\UnrealEngine"

# Basic build dependencies of the agent's jobs; temurin25 is the JDK the agent runs on. Tools with a version of their own
# (CMake, Ninja, Rust, buf, ...) are not in the image: Jenkins installs the ones that a job asks for.
RUN choco install -y --no-progress curl temurin25 make python312 wget 7zip.install

# Setup Jenkins User
RUN net user jenkins /add /passwordreq:no; \
    net localgroup Administrators jenkins /add; \
    New-Item -ItemType Directory -Path C:\Users\jenkins\AppData\Local\Temp -Force; \
    icacls C:\Users\jenkins /grant 'jenkins:(OI)(CI)F' /T; \
    icacls C:\TEMP /grant 'jenkins:(OI)(CI)F' /T

# C:\Users\jenkins\.dotnet\tools is where `dotnet tool install -g` puts global tools for jenkins.
RUN [Environment]::SetEnvironmentVariable('Path', 'C:\ProgramData\chocolatey\bin;' + 'C:\Users\jenkins\.dotnet\tools;' + $env:Path, [EnvironmentVariableTarget]::Machine)

# Environment Configuration
ENV JENKINS_URL="" \
    AGENT_NAME="" \
    AGENT_SECRET="" \
    AGENT_WORKDIR="C:\Users\jenkins"
ENV USERPROFILE="C:\Users\jenkins" \
    LOCALAPPDATA="C:\Users\jenkins\AppData\Local" \
    APPDATA="C:\Users\jenkins\AppData\Roaming" \
    TEMP="C:\Users\jenkins\AppData\Local\Temp" \
    TMP="C:\Users\jenkins\AppData\Local\Temp" \
    GIT_TERMINAL_PROMPT=0

USER jenkins
WORKDIR C:\\Users\\jenkins

ENV DOTNET_SKIP_FIRST_TIME_EXPERIENCE="true"
ENV DOTNET_CLI_TELEMETRY_OPTOUT="true"
ENV DOTNET_NOLOGO="true"

# cloudflared, to reach the Perforce server. It is only reachable through Cloudflare, and Windows containers
# cannot run the WARP client the Linux agents use (they cannot load its tunnel driver), so the entrypoint
# runs `cloudflared access tcp` on 127.0.0.1:1666 instead: a userspace relay that carries each connection
# to the server through Cloudflare Access with a service token. Configured with cloudflared's
# TUNNEL_SERVICE_HOSTNAME, TUNNEL_SERVICE_TOKEN_ID and TUNNEL_SERVICE_TOKEN_SECRET; without
# TUNNEL_SERVICE_HOSTNAME the relay is not started.
ARG CLOUDFLARED_VERSION=2026.10.0
ARG CLOUDFLARED_SHA256=86AEE4017B26625CEE8484C113558F48EFFA4CD47F7AA05FCF425604E5D2B23C
RUN New-Item -ItemType Directory -Path C:\cloudflared -Force | Out-Null; \
    curl.exe -fSL --retry 5 -o C:\cloudflared\cloudflared.exe ('https://github.com/cloudflare/cloudflared/releases/download/' + $env:CLOUDFLARED_VERSION + '/cloudflared-windows-amd64.exe'); \
    if ($LASTEXITCODE -ne 0) { throw ('cloudflared download failed, curl exit code ' + $LASTEXITCODE) }; \
    if ((Get-FileHash C:\cloudflared\cloudflared.exe -Algorithm SHA256).Hash -ne $env:CLOUDFLARED_SHA256) { throw 'cloudflared SHA256 mismatch' }
ENV TUNNEL_SERVICE_URL="127.0.0.1:1666" \
    NO_AUTOUPDATE="true"
# Point the Perforce server's name at the relay. Docker ignores extra_hosts/--add-host for Windows
# containers and jenkins cannot write the hosts file at runtime, but Docker only appends its own entries to
# the image's hosts file when a container starts, so an entry made here stays.
ARG P4_HOSTNAME=p4.ohmvir.dev
USER ContainerAdministrator
RUN Add-Content C:\Windows\System32\drivers\etc\hosts ([Environment]::NewLine + '127.0.0.1    ' + $env:P4_HOSTNAME)
USER jenkins

# Outside C:\Users\jenkins (AGENT_WORKDIR), so a volume mounted there cannot hide it.
COPY jenkins-agent-entrypoint.ps1 C:/ProgramData/Jenkins/jenkins-agent-entrypoint.ps1
ENTRYPOINT ["powershell", "-NoLogo", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "C:\\ProgramData\\Jenkins\\jenkins-agent-entrypoint.ps1"]
