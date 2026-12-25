# GuppyForge

**English** | [Українською](#українською)

A visual editor for [GuppyScreen](https://github.com/ballaswag/guppyscreen), the Klipper touch interface used on Creality printers. Arrange the screen with your mouse in the browser and install it on the printer right away.

![GuppyForge](docs/screenshot.png)

## Features

- Layout of eight screens: home, Tune, settings, homing, extruder, Fine Tune, files, printing
- Your own buttons that run G-code or a macro, with an optional confirmation
- See which command each stock button sends, and use it as a ready-made command for your own
- Label, icon and color of every button
- Order and position of the tabs, lists of sensors, fans and lights
- Value range of every fan: 0–255, 0–1, only 0 or 1, or taken from Klipper's own config; a fan without PWM always gets only 0 or 1
- Color themes: built-in, saved, or loaded from a file
- Your own boot logo on the CR-10 SE, and the original back with one button
- An animation builder for the time the printer starts: text, nozzle, bar, dots, pictures and GIFs
- English by default, Ukrainian with the switch at the top of the page; the console windows and printer messages follow it
- One button to install, one button to go back to the old look

Stock GuppyScreen reads only two colors from a theme, and its layout is hardcoded. GuppyForge therefore ships its own build that reads the layout and the other colors from JSON.

## Requirements

- A printer with the small-screen version of GuppyScreen already installed, and root access over SSH
- Windows 10 or 11 with the OpenSSH client

Tested on a Creality CR-10 SE. Use it on other models at your own risk. The installer refuses to put this build on screens of 800 pixels and up.

## Usage

1. Download the repository (**Code → Download ZIP**) and unpack it.
2. Back up the printer, using your own address:
   ```powershell
   ssh root@192.168.1.50 "tar czf /usr/data/backup.tgz -C / usr/data/guppyscreen usr/data/printer_data/config"
   scp -O root@192.168.1.50:/usr/data/backup.tgz .
   ```
3. Copy the GuppyScreen config into the project folder:
   ```powershell
   scp -O root@192.168.1.50:/usr/data/guppyscreen/guppyconfig.json .
   ```
4. Run `start.cmd`. Keep the black window open while you work.
5. Enter the printer address in **Printer**, arrange the screen in **Screen** and press **Install on printer**. You type the root password in a separate window, and it is not stored anywhere.

Touch calibration and other printer settings stay as they are. Installation does not start during a print.

## Going back

Press **Restore the old look**, or run:

```powershell
ssh root@192.168.1.50 "sh /usr/data/guppy-custom/rollback.sh"
```

The first installation saves the original on the printer in `/usr/data/guppy-backup`.

## Boot logo

CR-10 SE only. In **Startup**, **Logo**, choose a picture or draw one, and press **Write the logo**. It replaces both pictures shown before GuppyScreen appears: the one inside the boot program and the one Linux shows after it. **Restore CREALITY** brings the originals back.

- A small editor is built in: move, scale and turn the picture, draw with a brush and shapes, erase, add text, undo.
- The picture becomes 480×272 and has to fit into 10,899 bytes, so simple shapes and lettering work best. The preview shows the final result.
- The script checks the model, the firmware image and the picture before writing, reads the result back, and undoes a bad write. If the firmware is unknown, it changes only the second picture.
- **Do not switch the printer off while it writes.** A damaged boot program stops the printer before Linux, and it then has to be recovered over USB with the BOOT and RESET buttons on the screen's board.
- A firmware update can bring the CREALITY logo back.

What is known about the boot program comes from [nocry](https://github.com/destinal/nocry).

## Boot animation

CR-10 SE only. In **Startup**, **Animation**, start from a preset or stack your own layers, and give each one an entrance and a motion. **Install the animation** shows it live on the printer for a few seconds and then turns it on for every start; it plays from the start of Linux until Klipper is ready, or goes away at once if Klipper reports an error. **Turn the animation off** puts everything back.

- Up to 4 seconds of intro and 8 of loop, 20 frames per second. A frame has to fit into 11,000 bytes.
- Creality's own player shows the frames. Its original frames stay on the printer.
- Restarting with `reboot` leaves the other boards of the printer in shutdown, and Klipper reports `key298`. After its own restarts GuppyForge clears that by itself; otherwise run `FIRMWARE_RESTART` or switch the printer off and on.

### Both at once

**Install the logo and the animation** does both with one password and one restart. What was installed last is kept in the `boot` folder (`logo.json`, `logo.png`, `animation.json`), with the pictures and GIFs, and opens by itself next time. **Open the last installed** brings it back at any moment. The folder is in `.gitignore`.

## Maintenance

- **Restart the camera** restarts the video stream (`S50usb_camera`). If the camera is missing on USB, the USB port is reset first.
- **Restart the screen** restarts GuppyScreen.
- **Restart Klipper** sends `FIRMWARE_RESTART`, which helps after `Can not update MCU`. The heaters turn off and the axes need homing again.
- **Turn on login without a password** creates the key `guppyforge_ecdsa` in your `.ssh` folder and adds it to the printer. The root password is needed one last time. Anyone with access to your Windows account can then log in to the printer. **Remove the key** deletes it from the printer and the computer.

The buttons do not work during a print, except for the key ones.

## Diagnostics

**Read the printer log** takes the end of `klippy.log` and explains the errors in plain words: lost connection to a board, `key298`, `Invalid pin value`, heaters, homing and others. It also warns when a board has to send data again often. It only reads. A `klippy.log` file can be opened without the printer too.

## Packs

A pack is one file with the colors, layout, logo and animation. Sensors, fans, lights and the printer address are left out, so it can be shared. Packs live in the `packs` folder. Custom buttons can hold any G-code, so the page lists their commands when a pack is opened: read them before installing a pack from someone else.

## Backup

**Make a full backup** saves the Klipper configs, GuppyScreen, the logo and the animation as one archive in the `backup` folder. **Restore the selected** puts back only the parts you tick and restarts the printer; the state before that stays on the printer in `/usr/data/guppyforge-before-restore.tgz`. The archive is checked in full before anything is changed. Do not share it: the configs may hold your keys. Print files and print history are not included.

## Good to know

- Labels can use Latin and Cyrillic letters. **Ukrainian labels on all screens** names all stock buttons at once. Text inside GuppyScreen itself stays English.
- **Update Guppy** on the printer replaces this build with the official one. Install again to get your look back.
- Macros, console and the service screens (WiFi, Bed Mesh, Input Shaper, Limits, TMC, Power) only change their colors.

## Layout format

The editor writes a `layout` section into `guppyconfig.json`. Screens that are not listed there stay stock.

```json
"layout": {
  "nav": "left",
  "tabs": ["home", "macros", "console", "tune", "settings"],
  "screens": {
    "home": {
      "cols": 4, "rows": 3,
      "items": [
        { "id": "sensors", "x": 0, "y": 0, "w": 2, "h": 2 },
        { "id": "homing", "x": 2, "y": 0, "label": "Move", "color": "0xFFC857" },
        { "id": "macro", "x": 3, "y": 0, "label": "PLA", "icon": "extruder", "gcode": "M104 S200", "confirm": true }
      ]
    }
  }
}
```

Extra theme colors: `panel_color`, `background_color`, `text_color`, `line_color`, `icon_color`.

Fans on an `output_pin` can have a value range in the `fans` list. Without it the range comes from `scale` and `pwm` in the Klipper config.

```json
"fans": [
  { "id": "output_pin fan0", "display_name": "Toolhead", "max": 255 },
  { "id": "output_pin MainBoardFan", "display_name": "Board", "on_off": true }
]
```

## Building

`printer/guppyscreen` is built from GuppyScreen (commit `07409cb`) with the patches in `source`. To rebuild it on Linux:

```bash
bash source/build.sh
```

## License

[GPL-3.0](LICENSE), same as GuppyScreen. GuppyScreen is made by [ballaswag](https://github.com/ballaswag). The icons come from GuppyScreen and [Material Design Icons](https://pictogrammers.com/library/mdi/) (Apache 2.0).

This is an unofficial project, not affiliated with Creality or the authors of GuppyScreen.

---

## Українською

Конструктор вигляду для [GuppyScreen](https://github.com/ballaswag/guppyscreen), сенсорного інтерфейсу Klipper на принтерах Creality. Складаєте екран мишею у браузері й одразу встановлюєте його на принтер.

### Можливості

- Розкладка восьми екранів: головний, Tune, налаштування, рух осей, екструдер, Fine Tune, файли, друк
- Свої кнопки з G-code або макросом, за бажанням із підтвердженням
- Видно, яку команду надсилає кожна стандартна кнопка, і її можна взяти для своєї
- Підпис, іконка й колір кожної кнопки
- Порядок і розташування вкладок, списки датчиків, вентиляторів і світла
- Діапазон значень кожного вентилятора: 0–255, 0–1, лише 0 або 1, або з налаштувань Klipper; вентилятор без ШІМ завжди має лише 0 або 1
- Кольорові теми: готові, збережені, з файлу
- Своє лого завантаження на CR-10 SE і повернення рідного однією кнопкою
- Конструктор анімації на час запуску принтера: написи, сопло, смужка, крапки, картинки й GIF
- За замовчуванням англійська; українська вмикається вгорі сторінки, чорні вікна й повідомлення принтера беруть ту саму мову
- Встановлення й повернення старого вигляду однією кнопкою

Стандартний GuppyScreen читає з теми лише два кольори, а розкладка зашита в його код. Тому тут є власна збірка, яка бере розкладку й решту кольорів із JSON.

### Що потрібно

- Принтер зі встановленим GuppyScreen у версії для малих екранів і доступом root через SSH
- Windows 10 або 11 з клієнтом OpenSSH

Перевірено на Creality CR-10 SE. На інших моделях користуйтеся на власний ризик. На екрани від 800 пікселів інсталятор цю збірку не поставить.

### Як користуватися

1. Завантажте репозиторій (**Code → Download ZIP**) і розпакуйте.
2. Зробіть резервну копію принтера, замінивши адресу на свою:
   ```powershell
   ssh root@192.168.1.50 "tar czf /usr/data/backup.tgz -C / usr/data/guppyscreen usr/data/printer_data/config"
   scp -O root@192.168.1.50:/usr/data/backup.tgz .
   ```
3. Скопіюйте в папку проєкту конфіг GuppyScreen:
   ```powershell
   scp -O root@192.168.1.50:/usr/data/guppyscreen/guppyconfig.json .
   ```
4. Запустіть `start.cmd`. Чорне вікно не закривайте, поки працюєте.
5. Вкажіть адресу в розділі **«Принтер»**, складіть екран у розділі **«Екран»** і натисніть **«Встановити на принтер»**. Пароль root вводиться в окремому вікні й ніде не зберігається.

Калібрування дотику та інші налаштування принтера не змінюються. Під час друку встановлення не почнеться.

### Повернути як було

Кнопка **«Повернути старий вигляд»** або вручну:

```powershell
ssh root@192.168.1.50 "sh /usr/data/guppy-custom/rollback.sh"
```

Оригінал зберігається на принтері в `/usr/data/guppy-backup` під час першого встановлення.

### Лого завантаження

Лише для CR-10 SE. У розділі **«Завантаження»**, **«Лого»**, виберіть або намалюйте картинку й натисніть **«Записати лого»**. Замінюються обидві заставки, які видно до появи GuppyScreen: та, що в програмі завантаження, і та, яку після неї показує Linux. Кнопка **«Повернути CREALITY»** повертає рідні.

- Є простий редактор: рухати, масштабувати й повертати картинку, малювати пензлем і фігурами, стирати, додавати написи, скасовувати кроки.
- Картинка стає 480×272 і має вміститися в 10 899 байтів, тому найкраще виглядають прості форми й написи. На зразку видно кінцевий результат.
- Перед записом скрипт перевіряє модель, образ прошивки й картинку, після запису перечитує результат і скасовує невдалий запис. Якщо прошивка йому невідома, він змінює лише другу заставку.
- **Не вимикайте принтер під час запису.** З пошкодженою програмою завантаження він зупиниться ще до Linux, і відновлювати доведеться через USB кнопками BOOT і RESET на платі екрана.
- Оновлення прошивки може повернути лого CREALITY.

Відомості про програму завантаження взято з проєкту [nocry](https://github.com/destinal/nocry).

### Анімація завантаження

Лише для CR-10 SE. У розділі **«Завантаження»**, **«Анімація»**, візьміть готову або складіть свою із шарів і задайте кожному появу й рух. **«Встановити анімацію»** кілька секунд показує її на принтері наживо, а потім вмикає для кожного запуску: вона грає від старту Linux, доки Klipper не буде готовий, а якщо він повідомить про помилку, зникає одразу. **«Вимкнути анімацію»** повертає все як було.

- До 4 секунд вступу і 8 секунд циклу, 20 кадрів на секунду. Кадр має вміститися в 11 000 байтів.
- Кадри показує рідна програма Creality. Її власні кадри лишаються на принтері.
- Після команди `reboot` решта плат принтера лишається в стані shutdown, і Klipper пише `key298`. Після власних перезавантажень GuppyForge знімає це сам, в інших випадках виконайте `FIRMWARE_RESTART` або вимкніть і ввімкніть принтер.

### Усе разом

**«Встановити лого й анімацію»** робить обидві справи з одним паролем і одним перезавантаженням. Встановлене останнім зберігається в папці `boot` (`logo.json`, `logo.png`, `animation.json`) разом із картинками та GIF і саме відкривається наступного разу. **«Відкрити останні встановлені»** повертає його будь-коли. Папка внесена в `.gitignore`.

### Обслуговування

- **«Перезапустити камеру»** перезапускає трансляцію (`S50usb_camera`). Якщо камери немає на USB, спершу перепідключається порт.
- **«Перезапустити екран»** перезапускає GuppyScreen.
- **«Перезапустити Klipper»** надсилає `FIRMWARE_RESTART`: допомагає після `Can not update MCU`. Нагрів вимкнеться, осі треба буде знову відправити додому.
- **«Увімкнути вхід без пароля»** створює ключ `guppyforge_ecdsa` у вашій папці `.ssh` і додає його на принтер. Пароль root потрібен востаннє. Хто має доступ до вашого облікового запису Windows, зможе зайти й на принтер. **«Прибрати ключ»** видаляє його з принтера й комп'ютера.

Під час друку працюють лише кнопки ключа.

### Діагностика

**«Прочитати журнал принтера»** бере кінець `klippy.log` і пояснює помилки простими словами: втрата зв'язку з платою, `key298`, `Invalid pin value`, нагрівачі, рух додому та інше. Також попереджає, якщо плата часто передає дані повторно. Лише читає. Файл `klippy.log` можна відкрити й без принтера.

### Набори

Набір — один файл із кольорами, розкладкою, лого й анімацією. Датчики, вентилятори, світло й адреса принтера до нього не входять, тому ним можна ділитися. Набори лежать у папці `packs`. Власні кнопки можуть містити будь-який G-code, тому після відкриття набору сторінка показує їхні команди: прочитайте їх, перш ніж встановлювати чужий набір.

### Резервна копія

**«Зробити повну копію»** зберігає конфіги Klipper, GuppyScreen, лого й анімацію одним архівом у папку `backup`. **«Відновити вибране»** повертає лише позначені частини й перезавантажує принтер; стан перед цим лишається на принтері у `/usr/data/guppyforge-before-restore.tgz`. Архів повністю перевіряється до будь-яких змін. Не діліться ним: у конфігах можуть бути ваші ключі. Файли друку та історія друку до копії не входять.

### Варто знати

- Підписи можуть бути латиницею й кирилицею. **«Українські підписи на всіх екранах»** називає всі стандартні кнопки одразу. Решта тексту GuppyScreen лишається англійською.
- Кнопка **Update Guppy** на екрані замінить цю збірку офіційною. Щоб повернути свій вигляд, встановіть його ще раз.
- Макроси, консоль і службові екрани (WiFi, Bed Mesh, Input Shaper, Limits, TMC, Power) змінюють лише кольори.

### Формат розкладки

Конструктор пише в `guppyconfig.json` розділ `layout`. Екрани, яких у ньому немає, лишаються стандартними.

Приклад є в [англійській частині](#layout-format).

Додаткові кольори теми: `panel_color`, `background_color`, `text_color`, `line_color`, `icon_color`.

### Збирання

Файл `printer/guppyscreen` зібрано з GuppyScreen (коміт `07409cb`) з патчами з папки `source`. Відтворити збірку можна на Linux:

```bash
bash source/build.sh
```

### Ліцензія

[GPL-3.0](LICENSE), як і GuppyScreen. Автор GuppyScreen: [ballaswag](https://github.com/ballaswag). Іконки взято з GuppyScreen і [Material Design Icons](https://pictogrammers.com/library/mdi/) (Apache 2.0).

Проєкт неофіційний і не пов'язаний із Creality чи авторами GuppyScreen.
