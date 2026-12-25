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
set "T_BACKUP=Copying the settings of the printer %ADDR% to this computer."
set "T_RESTORE=Restoring the backup on the printer %ADDR%. Do not switch the printer off."
set "T_BROKEN=The archive arrived damaged and was deleted. Try again."
set "T_KEY-ADD=Login without a password on the printer %ADDR%. The root password is needed one last time."
set "T_KEY-REMOVE=Removing the key from the printer %ADDR% and from this computer."
set "T_SVC-CAMERA=Restarting the camera on the printer %ADDR%."
set "T_SVC-SCREEN=Restarting the screen of the printer %ADDR%."
set "T_USEKEY=Logging in with the key. If you are still asked, type the root password."
set "T_KEYGEN=The key could not be created."
set "T_KEYBAD=The printer did not accept the key. The password still works as before."
set "T_KEYLEFT=The printer did not answer, so the line with the key is still on it. It is useless without the key file, which is deleted."
set "T_KEYNONE=There is no key on this computer."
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
set "T_BACKUP=Копіюю налаштування принтера %ADDR% на цей комп'ютер."
set "T_RESTORE=Відновлення копії на принтері %ADDR%. Не вимикайте принтер."
set "T_BROKEN=Архів дійшов пошкодженим, його видалено. Спробуйте ще раз."
set "T_KEY-ADD=Вхід без пароля на принтер %ADDR%. Пароль root потрібен востаннє."
set "T_KEY-REMOVE=Прибираю ключ із принтера %ADDR% і з цього комп'ютера."
set "T_SVC-CAMERA=Перезапуск камери на принтері %ADDR%."
set "T_SVC-SCREEN=Перезапуск екрана принтера %ADDR%."
set "T_USEKEY=Вхід за ключем. Якщо все ж з'явиться запит, введіть пароль root."
set "T_KEYGEN=Не вдалося створити ключ."
set "T_KEYBAD=Принтер не прийняв ключ. Вхід за паролем працює, як і раніше."
set "T_KEYLEFT=Принтер не відповів, тому рядок із ключем лишився на ньому. Без файлу ключа, який видалено, він не діє."
set "T_KEYNONE=Ключа на цьому комп'ютері немає."
set "T_PASS=Введіть пароль root принтера. Символи під час введення не показуються."
set "T_OK=Успішно. Вікно закриється саме."
set "T_FAIL=Не вийшло. Текст вище пояснює причину. Код:"
set "T_KEY=Натисніть будь-яку клавішу, щоб закрити вікно."
:run
echo.
where ssh >nul 2>nul
if errorlevel 1 (echo  %T_SSH%& set RC=9& goto end)
rem The key lives outside the project folder, so that it never gets into the repository
if not defined GF_KEY set "GF_KEY=%USERPROFILE%\.ssh\guppyforge_ecdsa"
set "SSH=ssh"
if exist "%GF_KEY%" set SSH=ssh -i "%GF_KEY%"
if exist "%GF_KEY%" set "T_PASS=%T_USEKEY%"
if "%KIND%"=="key-add" goto keyadd
if "%KIND%"=="key-remove" goto keyremove
if "%KIND:~0,4%"=="svc-" goto svc
if "%KIND%"=="rollback" goto rollback
if "%KIND%"=="backup" goto backup
if "%KIND%"=="restore" goto restore
if "%KIND:~0,5%"=="logo-" goto logo
if "%KIND:~0,5%"=="anim-" goto logo
echo  %T_INSTALL%
echo  %T_PASS%
echo.
tar --format ustar -cf - -C "%~dp0..\printer" . | %SSH% root@%ADDR% "rm -rf %DIR% && mkdir -p %DIR% && tar xf - -C %DIR% && GF_LANG=%LNG% sh %DIR%/install.sh"
set RC=%errorlevel%
goto end
:rollback
echo  %T_ROLLBACK%
echo  %T_PASS%
echo.
%SSH% root@%ADDR% "GF_LANG=%LNG% sh %DIR%/rollback.sh"
set RC=%errorlevel%
goto end
:logo
call echo  %%T_%KIND%%%
echo  %T_PASS%
echo.
if not exist "%~dp0bootlogo.tmp" (echo  bootlogo.tmp?& set RC=8& goto end)
%SSH% root@%ADDR% "python3 -" < "%~dp0bootlogo.tmp"
set RC=%errorlevel%
goto end
:backup
echo  %T_BACKUP%
echo  %T_PASS%
echo.
%SSH% root@%ADDR% "python3 -" < "%~dp0bootlogo.tmp" > "%GF_FILE%.part"
set RC=%errorlevel%
if "%RC%"=="0" tar -tzf "%GF_FILE%.part" >nul 2>nul
if "%RC%"=="0" if errorlevel 1 (echo  %T_BROKEN%& set RC=6)
if "%RC%"=="0" move /y "%GF_FILE%.part" "%GF_FILE%" >nul
if exist "%GF_FILE%.part" del /q "%GF_FILE%.part"
goto end
:restore
echo  %T_RESTORE%
echo  %T_PASS%
echo.
%SSH% root@%ADDR% "python3 -c 'import sys;i=sys.stdin.buffer;exec(i.read(int(i.readline())))'" < "%~dp0restore.tmp"
set RC=%errorlevel%
goto end
:svc
call echo  %%T_%KIND%%%
echo  %T_PASS%
echo.
%SSH% root@%ADDR% "sh -s %KIND:~4% %LNG%" < "%~dp0service.sh"
set RC=%errorlevel%
goto end
:keyadd
echo  %T_KEY-ADD%
echo.
set NEW=0
for %%D in ("%GF_KEY%") do if not exist "%%~dpD" mkdir "%%~dpD"
if not exist "%GF_KEY%" (set NEW=1& ssh-keygen -q -t ecdsa -b 256 -N "" -C guppyforge -f "%GF_KEY%")
if not exist "%GF_KEY%.pub" (echo  %T_KEYGEN%& set RC=7& goto end)
ssh root@%ADDR% "umask 077; IFS=; K=$(cat); F=$HOME/.ssh/authorized_keys; mkdir -p $HOME/.ssh; touch $F; grep -vxF -e $K $F > $F.new; echo $K >> $F.new && mv $F.new $F && chmod 700 $HOME/.ssh && chmod 600 $F" < "%GF_KEY%.pub"
set RC=%errorlevel%
if "%RC%"=="0" ssh -i "%GF_KEY%" -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=10 root@%ADDR% "true"
if "%RC%"=="0" if errorlevel 1 (echo  %T_KEYBAD%& set RC=7)
if not "%RC%"=="0" if "%NEW%"=="1" del /q "%GF_KEY%" "%GF_KEY%.pub"
goto end
:keyremove
echo  %T_KEY-REMOVE%
echo.
if not exist "%GF_KEY%" (echo  %T_KEYNONE%& set RC=0& goto end)
ssh -i "%GF_KEY%" -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=10 root@%ADDR% "umask 077; IFS=; K=$(cat); F=$HOME/.ssh/authorized_keys; grep -vxF -e $K $F > $F.new; mv $F.new $F" < "%GF_KEY%.pub"
if errorlevel 1 (echo  %T_KEYLEFT%& echo  %T_KEY%& pause >nul)
set RC=0
del /q "%GF_KEY%" "%GF_KEY%.pub"
if exist "%GF_KEY%" set RC=7
:end
echo.
if "%KIND%"=="logo-status" (echo  %T_KEY%& pause >nul& exit %RC%)
if "%RC%"=="0" (echo  %T_OK%& timeout /t 4 >nul) else (echo  %T_FAIL% %RC%& echo  %T_KEY%& pause >nul)
exit %RC%
