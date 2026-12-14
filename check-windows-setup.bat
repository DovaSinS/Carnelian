@echo off
rem Read-only Windows preflight and debug check for Carnelian (RX 7900 XTX).
rem Makes NO changes, installs nothing, and requires NO admin rights.
rem Double-click to run, or pass --no-pause from a script/terminal.

setlocal EnableExtensions
set "NOPAUSE=0"
if /I "%~1"=="--no-pause" set "NOPAUSE=1"

set "REPO=%~dp0"
if "%REPO:~-1%"=="\" set "REPO=%REPO:~0,-1%"
set "DRIVE=%REPO:~0,1%"

echo ================================================================
echo  Carnelian Windows Setup ^& Debug Preflight (Read-Only)
echo ================================================================
echo Repo folder: %REPO%
echo.

echo [1/6] Path check (must have no spaces)
if not "%REPO: =%"=="%REPO%" (
    echo   [FAIL] Path contains spaces: "%REPO%"
    echo          Move the repo to a space-free path like C:\AI\Carnelian
) else (
    echo   [OK]   Space-free path
)
echo.

echo [2/6] Git ^& Python
where git >nul 2>nul
if errorlevel 1 (
    echo   [FAIL] Git not found in PATH
) else (
    for /f "delims=" %%v in ('git --version') do echo   [OK]   %%v
)
set "PY_FOUND=0"
py -3 --version >nul 2>nul
if not errorlevel 1 (
    for /f "delims=" %%v in ('py -3 --version') do echo   [OK]   %%v ^(via py -3^)
    set "PY_FOUND=1"
)
if "%PY_FOUND%"=="0" (
    python --version >nul 2>nul
    if not errorlevel 1 (
        for /f "delims=" %%v in ('python --version') do echo   [OK]   %%v ^(via python^)
        set "PY_FOUND=1"
    )
)
if "%PY_FOUND%"=="0" echo   [FAIL] Python 3.10+ not found
echo.

echo [3/6] Visual Studio 2022 C++ Build Tools
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if exist "%VSWHERE%" (
    set "VS_PATH="
    for /f "delims=" %%i in ('"%VSWHERE%" -latest -products * -requires Microsoft.VisualStudio.Workload.VCTools -property installationPath') do (
        set "VS_PATH=%%i"
        echo   [OK]   VS C++ Build Tools found: %%i
    )
    if not defined VS_PATH (
        echo   [WARN] VS Installer found, but Desktop development with C++ workload was not detected
    )
) else (
    echo   [WARN] vswhere.exe not found ^(install VS 2022 Build Tools with C++ ^& CMake tools^)
)
echo.

echo [4/6] System RAM ^& Free Disk Space ^(Drive %DRIVE%:^)
powershell -NoProfile -Command "$ram=[math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory/1GB,1); $d=Get-PSDrive -Name '%DRIVE%' -ErrorAction SilentlyContinue; $free=if($d){[math]::Round($d.Free/1GB,1)}else{'?'}; Write-Output ('  [INFO] RAM: {0} GB (64 GB recommended for 256K-1M) | Free on {1}: {2} GB' -f $ram, '%DRIVE%:', $free)"
echo.

echo [5/6] Display Adapters ^(check AMD iGPU vs discrete GPU index^)
powershell -NoProfile -Command "$idx=0; Get-CimInstance Win32_VideoController | ForEach-Object { Write-Output ('  [GPU]  #{0}: {1} (Driver {2})' -f $idx, $_.Name, $_.DriverVersion); $idx++ }"
echo   [TIP]  If an AMD Ryzen iGPU is enabled alongside your RX 7900 XTX,
echo          set "gpu": 1 instead of 0 in your config JSON if 0 picks the iGPU.
echo.

echo [6/6] Local Carnelian Repo Artifacts
if exist "%REPO%\.venv\Scripts\python.exe" (echo   [OK]   .venv present) else (echo   [INFO] .venv not created yet ^(WINDOWS_GUIDE.md step 3^))
if exist "%REPO%\.rocm-win" (echo   [OK]   .rocm-win cache present) else (echo   [INFO] .rocm-win not downloaded yet ^(created on first build^))
if exist "%REPO%\dist\eng\strata.exe" (echo   [OK]   dist\eng\strata.exe ready) else (echo   [INFO] dist\eng\strata.exe not copied yet ^(build + step 5^))
if exist "%REPO%\terminal\config-256k-bf16.json" (echo   [OK]   terminal\config-256k-bf16.json present) else (echo   [INFO] terminal\config-256k-bf16.json not created yet ^(step 7^))
echo.

if "%NOPAUSE%"=="0" pause
endlocal
exit /b 0
