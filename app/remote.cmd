@echo off
setlocal
chcp 65001 >nul
set "KIND=%~1"
set "ADDR=%~2"
set "LNG=%~3"
set "DIR=/usr/data/guppy-custom"
title GuppyForge: %KIND% %ADDR%
if "%LNG%"=="uk" goto uk
set "LNG=en"
set "T_SSH=Windows has no ssh. Turn on OpenSSH Client in Optional features."
set "T_INSTALL=Installing on the printer %ADDR%."
set "T_ROLLBACK=Restoring the old look on the printer %ADDR%."
set "T_LOGO-INSTALL=Writing the logo to the printer %ADDR%. Do not switch the printer off."
set "T_LOGO-RESTORE=Restoring the original logo on the printer %ADDR%. Do not switch the printer off."
set "T_LOGO-STATUS=Checking the logo on the printer %ADDR%. Nothing is changed."
set "T_ANIM-INSTALL=Installing the animation on the printer %ADDR%. Watch the printer screen."
set "T_ANIM-BOTH=Installing the logo and the animation on the printer %ADDR%. Do not switch the printer off."
set "T_ANIM-REMOVE=Turning the animation off on the printer %ADDR%."
set "T_PASS=Type the printer's root password. The characters are not shown as you type."
set "T_OK=Done. This window will close by itself."
set "T_FAIL=It did not work. The text above explains why. Code:"
set "T_KEY=Press any key to close this window."
goto run
:uk
set "T_SSH=У Windows не знайдено ssh. Увімкніть Клієнт OpenSSH у додаткових компонентах."
set "T_INSTALL=Встановлення на принтер %ADDR%."
set "T_ROLLBACK=Повернення старого вигляду на принтері %ADDR%."
set "T_LOGO-INSTALL=Запис лого на принтер %ADDR%. Не вимикайте принтер."
set "T_LOGO-RESTORE=Повернення рідного лого на принтер %ADDR%. Не вимикайте принтер."
set "T_LOGO-STATUS=Перевірка лого на принтері %ADDR%. Нічого не змінюється."
set "T_ANIM-INSTALL=Встановлення анімації на принтер %ADDR%. Дивіться на екран принтера."
set "T_ANIM-BOTH=Встановлення лого й анімації на принтер %ADDR%. Не вимикайте принтер."
set "T_ANIM-REMOVE=Вимкнення анімації на принтері %ADDR%."
set "T_PASS=Введіть пароль root принтера. Символи під час введення не показуються."
set "T_OK=Успішно. Вікно закриється саме."
set "T_FAIL=Не вийшло. Текст вище пояснює причину. Код:"
set "T_KEY=Натисніть будь-яку клавішу, щоб закрити вікно."
:run
echo.
where ssh >nul 2>nul
if errorlevel 1 (echo  %T_SSH%& set RC=9& goto end)
if "%KIND%"=="rollback" goto rollback
if "%KIND:~0,5%"=="logo-" goto logo
if "%KIND:~0,5%"=="anim-" goto logo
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
goto end
:logo
call echo  %%T_%KIND%%%
echo  %T_PASS%
echo.
if not exist "%~dp0bootlogo.tmp" (echo  bootlogo.tmp?& set RC=8& goto end)
ssh root@%ADDR% "python3 -" < "%~dp0bootlogo.tmp"
set RC=%errorlevel%
:end
echo.
if "%KIND%"=="logo-status" (echo  %T_KEY%& pause >nul& exit %RC%)
if "%RC%"=="0" (echo  %T_OK%& timeout /t 4 >nul) else (echo  %T_FAIL% %RC%& echo  %T_KEY%& pause >nul)
exit %RC%
