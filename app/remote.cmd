@echo off
setlocal
chcp 65001 >nul
set "KIND=%~1"
set "ADDR=%~2"
set "LNG=%~3"
set "DIR=/usr/data/guppy-custom"
title GuppyForge: %KIND% %ADDR%
if "%LNG%"=="en" goto en
set "LNG=uk"
set "T_SSH=У Windows не знайдено ssh. Увімкніть Клієнт OpenSSH у додаткових компонентах."
set "T_INSTALL=Встановлення на принтер %ADDR%."
set "T_ROLLBACK=Повернення старого вигляду на принтері %ADDR%."
set "T_PASS=Введіть пароль root принтера. Символи під час введення не показуються."
set "T_OK=Успішно. Вікно закриється саме."
set "T_FAIL=Не вийшло. Текст вище пояснює причину. Код:"
goto run
:en
set "T_SSH=Windows has no ssh. Turn on OpenSSH Client in Optional features."
set "T_INSTALL=Installing on the printer %ADDR%."
set "T_ROLLBACK=Restoring the old look on the printer %ADDR%."
set "T_PASS=Type the printer's root password. The characters are not shown as you type."
set "T_OK=Done. This window will close by itself."
set "T_FAIL=It did not work. The text above explains why. Code:"
:run
echo.
where ssh >nul 2>nul
if errorlevel 1 (echo  %T_SSH%& set RC=9& goto end)
if "%KIND%"=="rollback" goto rollback
echo  %T_INSTALL%
echo  %T_PASS%
echo.
tar --format ustar -cf - -C "%~dp0..\printer" . | ssh root@%ADDR% "rm -rf %DIR% && mkdir -p %DIR% && tar xf - -C %DIR% && GF_LANG=%LNG% sh %DIR%/install.sh"
set RC=%errorlevel%
goto end
:rollback
echo  %T_ROLLBACK%
echo  %T_PASS%
echo.
ssh root@%ADDR% "GF_LANG=%LNG% sh %DIR%/rollback.sh"
set RC=%errorlevel%
:end
echo.
if "%RC%"=="0" (echo  %T_OK%& timeout /t 4 >nul) else (echo  %T_FAIL% %RC%& pause)
exit %RC%
