# GuppyForge

Конструктор вигляду для [GuppyScreen](https://github.com/ballaswag/guppyscreen), сенсорного інтерфейсу Klipper на принтерах Creality. Складаєте екран мишею у браузері й одразу встановлюєте його на принтер.

![GuppyForge](docs/screenshot.png)

## Можливості

- Розкладка восьми екранів: головний, Tune, налаштування, рух осей, екструдер, Fine Tune, файли, друк
- Свої кнопки з G-code або макросом, за бажанням із підтвердженням
- Підпис, іконка й колір кожної кнопки
- Порядок і розташування вкладок, списки датчиків, вентиляторів і світла
- Кольорові теми: готові, збережені, з файлу
- Встановлення й повернення старого вигляду однією кнопкою

Стандартний GuppyScreen читає з теми лише два кольори, а розкладка зашита в його код. Тому тут є власна збірка, яка бере розкладку й решту кольорів із JSON.

## Що потрібно

- Принтер зі встановленим GuppyScreen у версії для малих екранів і доступом root через SSH
- Windows 10 або 11 з клієнтом OpenSSH

Перевірено на Creality CR-10 SE. На інших моделях користуйтеся на власний ризик. На екрани від 800 пікселів інсталятор цю збірку не поставить.

## Як користуватися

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
5. Складіть екран, унизу сторінки вкажіть адресу принтера й натисніть **«Встановити на принтер»**. Пароль root вводиться в окремому вікні й ніде не зберігається.

Калібрування дотику та інші налаштування принтера не змінюються. Під час друку встановлення не почнеться.

## Повернути як було

Кнопка **«Повернути старий вигляд»** або вручну:

```powershell
ssh root@192.168.1.50 "sh /usr/data/guppy-custom/rollback.sh"
```

Оригінал зберігається на принтері в `/usr/data/guppy-backup` під час першого встановлення.

## Варто знати

- Підписи лише латиницею: у шрифті GuppyScreen немає кирилиці.
- Кнопка **Update Guppy** на екрані замінить цю збірку офіційною. Щоб повернути свій вигляд, встановіть його ще раз.
- Макроси, консоль і службові екрани (WiFi, Bed Mesh, Input Shaper, Limits, TMC, Power) змінюють лише кольори.

## Формат розкладки

Конструктор пише в `guppyconfig.json` розділ `layout`. Екрани, яких у ньому немає, лишаються стандартними.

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

Додаткові кольори теми: `panel_color`, `background_color`, `text_color`, `line_color`, `icon_color`.

## Збирання

Файл `printer/guppyscreen` зібрано з GuppyScreen (коміт `07409cb`) з патчами з папки `source`. Відтворити збірку можна на Linux:

```bash
bash source/build.sh
```

## Ліцензія

[GPL-3.0](LICENSE), як і GuppyScreen. Автор GuppyScreen: [ballaswag](https://github.com/ballaswag). Іконки взято з GuppyScreen і [Material Design Icons](https://pictogrammers.com/library/mdi/) (Apache 2.0).

Проєкт неофіційний і не пов'язаний із Creality чи авторами GuppyScreen.
