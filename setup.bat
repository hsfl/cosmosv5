@echo off
:: Initialize cosmosv5 submodules for a specific layer.
:: Usage: setup.bat [kernel|micro-agent|simulator|agent|modules|ground-station|all]
:: Default: agent

set LAYER=%~1
if "%LAYER%"=="" set LAYER=agent

set MODULES=
if "%LAYER%"=="kernel"         set MODULES=kernel
if "%LAYER%"=="micro-agent"    set MODULES=kernel micro-agent
if "%LAYER%"=="simulator"      set MODULES=kernel micro-agent simulator
if "%LAYER%"=="agent"          set MODULES=kernel micro-agent simulator agent realms
if "%LAYER%"=="modules"        set MODULES=thirdparty kernel micro-agent simulator agent modules realms
if "%LAYER%"=="ground-station" set MODULES=thirdparty kernel micro-agent simulator agent modules ground-station realms
if "%LAYER%"=="all"            set MODULES=thirdparty kernel micro-agent simulator agent modules ground-station realms

if "%MODULES%"=="" (
    echo Usage: setup.bat [kernel^|micro-agent^|simulator^|agent^|modules^|ground-station^|all]
    echo.
    echo   kernel          -- math, time, JSON, serial
    echo   micro-agent     -- adds networking, file transfer, hardware drivers
    echo   simulator       -- adds orbital mechanics
    echo   agent           -- full COSMOS: agents, physics, propagation  [default]
    echo   modules         -- adds pluggable modules
    echo   ground-station  -- adds ground station hardware and agents
    echo   all             -- everything, including physics resource files
    exit /b 1
)

echo Initializing submodules for layer: %LAYER%
git submodule update --init %MODULES%

:: resources is marked update=none in .gitmodules to prevent accidental pulls.
:: Override that setting explicitly when the user requests 'all'.
if "%LAYER%"=="all" (
    echo Initializing resources submodule...
    git -c submodule.resources.update=checkout submodule update --init resources
)

:: Refuse workspace pushes that reference unpushed submodule commits
:: (otherwise other users' pulls fail with "upload-pack: not our ref").
git config push.recurseSubmodules check
git submodule foreach --quiet "git config push.recurseSubmodules check"

:: Qt's build tools on PATH: CMake, Ninja and the MinGW compiler. Qt Creator finds these by itself,
:: but a plain command prompt does not, so "cmake -S . -B build -G Ninja" / "cmake --install build"
:: fail there. Qt's CMake is also recent enough for --install (3.15+). To use other copies, set
:: COSMOS_CMAKE_DIR / COSMOS_NINJA_DIR / COSMOS_MINGW_DIR (folders holding the .exe) beforehand.
for %%D in ("C:\Qt\Tools\CMake_64\bin" "%USERPROFILE%\Qt\Tools\CMake_64\bin" "D:\Qt\Tools\CMake_64\bin" "%ProgramFiles%\CMake\bin") do (
    if not defined COSMOS_CMAKE_DIR if exist "%%~D\cmake.exe" set "COSMOS_CMAKE_DIR=%%~D"
)
for %%D in ("C:\Qt\Tools\Ninja" "%USERPROFILE%\Qt\Tools\Ninja" "D:\Qt\Tools\Ninja") do (
    if not defined COSMOS_NINJA_DIR if exist "%%~D\ninja.exe" set "COSMOS_NINJA_DIR=%%~D"
)
:: mingw<version>_64; with several installed, the last one listed wins
for %%Q in ("C:\Qt" "%USERPROFILE%\Qt" "D:\Qt") do if not defined COSMOS_MINGW_DIR if exist "%%~Q\Tools" (
    for /d %%D in ("%%~Q\Tools\mingw*_64") do if exist "%%~D\bin\g++.exe" set "COSMOS_MINGW_DIR=%%~D\bin"
)
if not defined COSMOS_CMAKE_DIR echo WARNING: Qt's CMake not found (C:\Qt\Tools\CMake_64). Add it with the Qt Maintenance Tool, or set COSMOS_CMAKE_DIR and run setup.bat again.
if not defined COSMOS_NINJA_DIR echo WARNING: Qt's Ninja not found (C:\Qt\Tools\Ninja). Add it with the Qt Maintenance Tool, or set COSMOS_NINJA_DIR.
if not defined COSMOS_MINGW_DIR echo WARNING: Qt's MinGW not found (C:\Qt\Tools\mingw*_64). Add it with the Qt Maintenance Tool, or set COSMOS_MINGW_DIR.
:: This terminal (only sticks when setup.bat is run from cmd, not by double-clicking)
if defined COSMOS_MINGW_DIR set "PATH=%COSMOS_MINGW_DIR%;%PATH%"
if defined COSMOS_NINJA_DIR set "PATH=%COSMOS_NINJA_DIR%;%PATH%"
if defined COSMOS_CMAKE_DIR set "PATH=%COSMOS_CMAKE_DIR%;%PATH%"
:: New terminals: prepend to the user PATH in the registry, keeping it REG_EXPAND_SZ and any
:: %VAR% entries intact; setting the COSMOS_*_DIR variables through .NET broadcasts the change.
powershell -NoProfile -ExecutionPolicy Bypass -Command "$k=[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment',$true); foreach ($n in 'COSMOS_MINGW_DIR','COSMOS_NINJA_DIR','COSMOS_CMAKE_DIR') { $d=[Environment]::GetEnvironmentVariable($n); if (-not $d) { continue }; $p=[string]$k.GetValue('Path','',[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames); if (($p -split ';') -contains $d) { Write-Host ('PATH: ' + $d + ' already on your user PATH') } else { $k.SetValue('Path', ($d + ';' + $p).TrimEnd(';'), [Microsoft.Win32.RegistryValueKind]::ExpandString); Write-Host ('PATH: added ' + $d + ' to your user PATH (applies to new terminals)') }; [Environment]::SetEnvironmentVariable($n, $d, 'User') }"
:: The system PATH comes before the user PATH, so older copies there would still win
if defined COSMOS_CMAKE_DIR for /f "delims=" %%C in ('where cmake 2^>nul') do if /i not "%%~dpC"=="%COSMOS_CMAKE_DIR%\" echo NOTE: another cmake is also on PATH: %%C -- if "cmake --version" is older than 3.20, remove it from the system PATH.
if defined COSMOS_MINGW_DIR for /f "delims=" %%C in ('where g++ 2^>nul') do if /i not "%%~dpC"=="%COSMOS_MINGW_DIR%\" echo NOTE: another g++ is also on PATH: %%C
cmake --version | findstr /b "cmake"
ninja --version
g++ --version | findstr /b "g++"

echo Done.
