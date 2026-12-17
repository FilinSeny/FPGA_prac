# Учебный коммутатор: OMDAZZ и DE0-Nano

## Структура

* rtl/ — общий синтезируемый RTL и две обёртки плат.
* rtl/omdazz_wrapper.sv — OMDAZZ EP4CE6E22C8: исходные кнопки, SW, SEG/DIG.
* rtl/de0_nano_wrapper.sv — DE0-Nano EP4CE22F17C6: свои KEY/SW/LED и пины.
* rtl/top.sv — совместимый верхний модуль для обычных тестов и автономного OMDAZZ.
* rtl/legacy/ — старые неиспользуемые модули, автоматически не компилируются.
* tb/ — актуальные тестбенчи.
* tb/legacy/ — три исторических теста с несовместимыми ожиданиями.
* fpga/omdazz/ — сетевой проект Quartus для OMDAZZ.
* fpga/de0_nano/ — сетевой проект Quartus для DE0-Nano (не SoC).
* fpga/omdazz_standalone/ — автономный OMDAZZ от локальных 50 МГц.
* data/config.mem — собственный адрес конкретной платы.
* build/ — результаты симуляции и синтеза, не входят в архив.
* verification/ — результаты проверок.
* legacy/fpga_original/ — нерабочие исходные настройки для справки, расширения
  переименованы в *.txt, чтобы их не открыть как актуальные проекты.

## Обёртки и настройки

Обе платы используют общий network_top/network_node/commutator, но подключение
внешних сигналов и полярность принадлежат только их собственной обёртке.
В исходном top сохранены порты и поведение; добавлен только параметр CONFIG_FILE.

В каждой обёртке одинаковые параметры режима:

```systemverilog
parameter bit CLOCK_MASTER = 1'b1,
parameter bit ENABLE_CLOCK_DIVIDER = 1'b1,
parameter bit ENABLE_SHORT_KEY_FILTER = 1'b1,
parameter int CLOCK_DIVIDE = 10_000_000,
parameter int SHORT_KEY_CYCLES = 4
```

По умолчанию: ведущий делит 50 МГц до 5 Гц, ведомые не делят; кнопки требуют
4 стабильных такта. С учётом синхронизации держите/отпускайте кнопку около 1,5–2 с.
Индикатор сканируется от локальных 50 МГц каждой платы. Снимок значений передаётся
через CDC с подтверждением. При выключенных ENABLE-параметрах — 50 МГц и 20 мс
обычного фильтра. Роль выбирайте ревизией проекта: commutator_master или
commutator_slave. Параметры скорости/фильтра меняйте в обёртке выбранной платы;
её clock_settings.tcl читает литеральные значения для SDC автоматически.
На всех узлах одной сети настройки скорости должны совпадать.

## Проекты Quartus

OMDAZZ: fpga/omdazz/commutator_network.qpf, top = omdazz_wrapper.
DE0-Nano: fpga/de0_nano/commutator_network.qpf, top = de0_nano_wrapper.
Автономный OMDAZZ: fpga/omdazz_standalone/commutator.qpf, top = top.

Файлы QSF ссылаются на ../../rtl и ../../data/config.mem. Старые QPF/QSF из
каталогов OMDAZZ_* больше не являются путями запуска. Все результаты сборки идут
в build/ выбранной платы. Установите свой data/config.mem перед сборкой каждого
образа и сохраняйте прошивки под отдельными именами. Адреса 0..3, уникальные.

CONFIG_FILE — параметр, передаваемый от обёртки до RAM. Для Quartus его значение
по умолчанию ../../data/config.mem (от каталога fpga/плата). Для обычных тестов
сохранён ../data/config.mem (от build). Скрипт не меняет исходный config.mem при
переборе адресов, создавая отдельные рабочие каталоги для каждой симуляции.
Для прямой симуляции обёртки задавайте CONFIG_FILE="../data/config.mem" при запуске
из build. Это показано в tb_omdazz_keys и tb_de0_nano_wrapper.

## Запуск тестов

Нужны Python 3 и iverilog/vvp в PATH. Команды работают из любого каталога,
если указать путь к скрипту; примеры из корня task_1_commutator:

```sh
python run_tests.py
python run_tests.py --list
python run_tests.py tb_self_packets
python run_tests.py tb/tb_txrx_headers.sv
python run_tests.py tb_omdazz_keys tb_de0_nano_wrapper
python run_tests.py tb_network_top tb_display_cdc
python run_tests.py --all
```

Скрипт собирает rtl/*.sv, исключая rtl/legacy. Тесты ищутся в tb/ и tb/legacy.
Выбирается module с именем файла, а не первый вспомогательный module в файле.
Каждый тест имеет собственный -s; лишние тесты не запускаются одновременно.
Логи/VCD/бинарники — build. Таймаут каждого запуска — 30 с. Обычный набор: 20/20 PASS.

Два старых теста txrx исправлены под актуальные интерфейсы: next_hop -> port,
номера маршрутов 1..3 вместо физических индексов 0..2, импульс keys длиной 1 такт,
stoped как событие завершения вместо уровня IDLE и корректные диагностические пути.
Теперь tb_txrx_single и tb_txrx_source_relay входят в обычный успешный набор.

--all включает tb/legacy: результат 20/23 PASS. tb_receiver требует приём без пауз
и отдельный выходной буфер, которых текущий receiver не реализует; testbanch_mem
и testbanch_mem_top ожидают прежние RAM/FSM. Это исторические проверки, не ошибки
путей или компиляции. RTL приёмника ради переноса структуры не менялся.

Проверены пути всех активных QPF/QSF/SDC, отсутствие дубликатов назначений пинов,
Tcl с заглушками API и 16 сочетаний board/role/enable через elaboration Icarus.
Quartus/Fitter/STA и реальные платы в этой среде НЕ проверялись. Проверьте
TimeQuest clocks/setup/hold/unconstrained paths перед аппаратным запуском.

## Переход со старой структуры

Архив содержит полную замену task_1_commutator. Распакуйте в отдельный каталог,
затем замените содержимое рабочей папки проекта, сохранив свой config.mem и .git.
Не оставляйте старые *.sv в корне или вложенную копию task_1_commutator: иначе
ручная сборка может подключить дубликаты модулей. Git покажет переносы файлов.
Старые базы Quartus и готовые SOF в архив не включены; нужна полная пересборка.


## Исправление импорта QSF (125048)

QSF использует ограниченный Tcl-синтаксис. Ревизии подключают настройки строкой
`source common.qsf`, без подстановок [file join ...]. В common.qsf находятся только
назначения. clock_settings.tcl загружается только из master.sdc/slave.sdc,
а не из QSF. Это сохраняет чтение параметров частоты из обёртки для TimeQuest.
Проверка обычным Tcl не заменяет проверку настоящим парсером Quartus.

## Внешний индикатор DE0-Nano

Подключение FYQ-2841A (при подтверждении маркировки), диагностика, standalone и
сеть описаны в [README_DE0_NANO_DISPLAY.md](README_DE0_NANO_DISPLAY.md).

## DE0-CV и ESP32

* [DE0-CV: сборки и подключения](README_DE0_CV.md).
* Эмулятор master на ESP32: `firmware/esp32/esp32_master_emulator/esp32_master_emulator.ino`.
* Команды Serial и проверка slave: [инструкция ESP32](firmware/esp32/README_RU.txt).
* `python run_tests.py --esp32` запускает отдельные host-тесты эмулятора.
* Четыре DE0-CV теста включены в обычный FPGA-прогон.

## ESP32-S3 и три FPGA для сдачи

* [ESP32-S3: подключение и отдельная проверка slave](ESP32_S3_WIRING.txt).
* [Три FPGA: сборка, маршруты, кабели и демонстрация](THREE_FPGA_GUIDE.txt).
* `python tools/demo_network.py prepare --boards omdazz de0_cv de0_cv`
  создаёт три независимых проекта с адресами/таблицами.
* `python tools/demo_network.py build` собирает SOF, `program --node N --cable C`
  загружает одну выбранную плату. Подробные команды в гайде.
* `ROUTE_FILE=""` сохраняет старое обнуление таблицы; непустой путь задаёт
  прошитую таблицу и её восстановление после RESET.
