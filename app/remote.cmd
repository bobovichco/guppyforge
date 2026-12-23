@echo off
setlocal
chcp 65001 >nul
set "KIND=%~1"
set "ADDR=%~2"
set "DIR=/usr/data/guppy-custom"
title GuppyForge: %KIND% %ADDR%
where ssh >nul 2>nul || (echo У Windows не знайдено ssh. Увімкніть "Клієнт OpenSSH" у додаткових компонентах. & set RC=9 & goto end)
echo.
if "%KIND%"=="rollback" goto rollback
echo  Встановлення на принтер %ADDR%.
echo  Введіть пароль root принтера. Символи під час введення не показуються.
echo.
tar --format ustar -cf - -C "%~dp0..\printer" . | ssh root@%ADDR% "rm -rf %DIR% && mkdir -p %DIR% && tar xf - -C %DIR% && sh %DIR%/install.sh"
set RC=%errorlevel%
goto end
:rollback
echo  Повернення старого вигляду на принтері %ADDR%.
echo  Введіть пароль root принтера. Символи під час введення не показуються.
echo.
ssh root@%ADDR% "sh %DIR%/rollback.sh"
set RC=%errorlevel%
:end
echo.
if "%RC%"=="0" (echo  Успішно. Вікно закриється саме.& timeout /t 4 >nul) else (echo  Не вийшло, код %RC%. Текст вище пояснює причину.& pause)
exit %RC%
