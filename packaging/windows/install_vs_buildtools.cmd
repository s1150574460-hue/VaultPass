@echo off
chcp 65001 >nul
setlocal

net session >nul 2>&1
if %errorlevel% neq 0 (
    echo [错误] 需要管理员权限才能安装 Visual Studio Build Tools 2022。
    echo 请右键点击本文件，选择“以管理员身份运行”。
    pause
    exit /b 1
)

echo === 准备在 E 盘安装 Visual Studio Build Tools 2022 ===
if not exist "E:\DevTools\tmp" mkdir "E:\DevTools\tmp"
if not exist "E:\DevTools\VisualStudioBuildTools" mkdir "E:\DevTools\VisualStudioBuildTools"

if not exist "E:\DevTools\tmp\vs_BuildTools.exe" (
    echo 正在下载 vs_BuildTools.exe 到 E:\DevTools\tmp\vs_BuildTools.exe ...
    powershell -NoProfile -ExecutionPolicy Bypass -Command "Invoke-WebRequest -Uri 'https://aka.ms/vs/17/release/vs_BuildTools.exe' -OutFile 'E:\DevTools\tmp\vs_BuildTools.exe' -UseBasicParsing"
    if %errorlevel% neq 0 (
        echo [错误] 下载 vs_BuildTools.exe 失败，请检查网络连接。
        pause
        exit /b 1
    )
)

echo 正在启动安装程序，目标目录: E:\DevTools\VisualStudioBuildTools ...
echo 将安装工作负载与组件: VCTools, MSVC x64/x86, CMake, ATL, Windows SDK
"E:\DevTools\tmp\vs_BuildTools.exe" ^
  --installPath "E:\DevTools\VisualStudioBuildTools" ^
  --nocache ^
  --passive ^
  --wait ^
  --norestart ^
  --add Microsoft.VisualStudio.Workload.VCTools ^
  --add Microsoft.VisualStudio.Component.VC.Tools.x86.x64 ^
  --add Microsoft.VisualStudio.Component.VC.CMake.Project ^
  --add Microsoft.VisualStudio.Component.VC.ATL ^
  --includeRecommended

set "INSTALL_EXIT=%errorlevel%"
echo.
echo 安装程序退出码: %INSTALL_EXIT% (0 或 3010 表示安装成功；若为 3010 建议稍后重启电脑)

if exist "E:\DevTools\tmp\vs_BuildTools.exe" del /f /q "E:\DevTools\tmp\vs_BuildTools.exe"
rmdir "E:\DevTools\tmp" 2>nul

echo.
echo === 运行 flutter doctor 检查环境 ===
call "E:\DevTools\flutter\bin\flutter.bat" doctor
echo.
pause
endlocal
