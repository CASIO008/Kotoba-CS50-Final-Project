@echo off
setlocal

rem Use a path without a trailing backslash so it is never passed with a quote.
cd /d "%~dp0."

if exist "%ProgramFiles%\LOVE\love.exe" (
    "%ProgramFiles%\LOVE\love.exe" .
    goto :end
)

where love >nul 2>nul
if %errorlevel%==0 (
    love .
    goto :end
)

echo LOVE 11.5 was not found.
echo Install it from https://love2d.org/ and try again.
pause

:end
endlocal
