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

:: CMake on PATH. Qt Creator finds its bundled CMake by itself, but a plain command prompt does
:: not, so "cmake --install ." fails there. Prefer Qt's CMake (recent enough for --install, which
:: needs 3.15+; an old CMake elsewhere on PATH says "--install" is not an option). Set
:: COSMOS_CMAKE_DIR to the folder holding cmake.exe beforehand to use a different one.
for %%D in ("C:\Qt\Tools\CMake_64\bin" "%USERPROFILE%\Qt\Tools\CMake_64\bin" "D:\Qt\Tools\CMake_64\bin" "%ProgramFiles%\CMake\bin") do (
    if not defined COSMOS_CMAKE_DIR if exist "%%~D\cmake.exe" set "COSMOS_CMAKE_DIR=%%~D"
)
if not defined COSMOS_CMAKE_DIR echo WARNING: no CMake found in C:\Qt\Tools\CMake_64\bin or %ProgramFiles%\CMake\bin. Install it with the Qt Maintenance Tool, or set COSMOS_CMAKE_DIR and run setup.bat again.
:: This terminal (only sticks when setup.bat is run from cmd, not by double-clicking)
if defined COSMOS_CMAKE_DIR set "PATH=%COSMOS_CMAKE_DIR%;%PATH%"
:: New terminals: prepend to the user PATH in the registry, keeping it REG_EXPAND_SZ and any
:: %VAR% entries intact; setting COSMOS_CMAKE_DIR through .NET broadcasts the change.
if defined COSMOS_CMAKE_DIR powershell -NoProfile -ExecutionPolicy Bypass -Command "$d=$env:COSMOS_CMAKE_DIR; $k=[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment',$true); $p=[string]$k.GetValue('Path','',[Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames); if (($p -split ';') -contains $d) { Write-Host ('CMake: ' + $d + ' is already on your user PATH') } else { $k.SetValue('Path', ($d + ';' + $p).TrimEnd(';'), [Microsoft.Win32.RegistryValueKind]::ExpandString); Write-Host ('CMake: added ' + $d + ' to your user PATH (applies to new terminals)') }; [Environment]::SetEnvironmentVariable('COSMOS_CMAKE_DIR', $d, 'User')"
:: The system PATH comes before the user PATH, so an older CMake there would still win
if defined COSMOS_CMAKE_DIR for /f "delims=" %%C in ('where cmake 2^>nul') do if /i not "%%~dpC"=="%COSMOS_CMAKE_DIR%\" echo NOTE: another cmake is also on PATH: %%C -- if "cmake --version" is older than 3.20, remove it from the system PATH.
cmake --version

echo Done.
