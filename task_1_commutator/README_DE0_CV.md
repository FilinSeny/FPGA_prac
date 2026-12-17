# Terasic DE0-CV

Целевая плата: DE0-CV, Cyclone V 5CEBA4F23C7 (маркировка корпуса 5CEBA4F23C7N).
В Quartus должен быть установлен пакет поддержки Cyclone V.
Это отдельная плата, не DE0-Nano и не DE0-Nano-SoC.

## Сборки

| Режим | Открыть QPF | SOF после полной компиляции |
|---|---|---|
| Проверка разводки | fpga/de0_cv_bringup/de0_cv_bringup.qpf | build/de0_cv_bringup/de0_cv_bringup.sof |
| Автономный | fpga/de0_cv_standalone/de0_cv_standalone.qpf | build/de0_cv_standalone/de0_cv_standalone.sof |
| Сетевой | fpga/de0_cv/commutator_network.qpf | build/de0_cv/commutator_master.sof или commutator_slave.sof |

В сетевом проекте выбрать Project -> Revisions -> commutator_master/slave.
Все пути относительно task_1_commutator. Готовых SOF в архиве нет.
Открыть QPF, выполнить полную компиляцию, добавить соответствующий SOF
в Programmer, включить Program/Configure и Start. Переключатель RUN/PROG
платы должен стоять в RUN для JTAG-проверки.

## Кнопки и индикаторы

RESET_N — отдельная штатная кнопка сброса (активный 0, FPGA P22).
KEY[0]/KEY[1] — прежние кнопки коммутатора (активный 0).
SW[1:0] — обычный двоичный ввод 0..3, включённый SW означает 1.
KEY[2:3], SW[2:9] этим проектом не используются.
LEDR[1:0] — введённое значение, LEDR[2] — внутренний сброс.
В сетевой сборке LEDR[9]=1 для master, =0 для slave; LEDR[8] — нажатие RESET_N.
LEDR[7:4] выключены. LEDR[3] зарезервирован прежней обёрткой.

Коммутатор использует HEX3,HEX2,HEX1,HEX0 слева направо. HEX5 и HEX4 выключены.
Порядок четырёх цифр сохранён относительно OMDAZZ/DE0-Nano.
Сегменты встроенных HEX активны нулём; HEX[n][0]=a, HEX[n][6]=g.
Внешние индикаторы, транзисторы и резисторы для этой платы не нужны.
Обёртка переводит прежний мультиплексированный интерфейс в независимые
выходы четырёх штатных HEX; ядро и прежние драйверы плат не менялись.

Диагностика bringup постоянно показывает 8 на HEX0, остальные HEX выключены.
Для восьмёрки такт/кнопки не нужны. LEDR0 дополнительно мигает от местных 50 МГц
с переключением состояния примерно каждые 0.67 секунды.

## Такт и параметры

Standalone: CLOCK_50 (M9), 50 МГц непосредственно в ядро, фильтр кнопок 20 мс.
Сеть: параметры в rtl/de0_cv_wrapper.sv. По умолчанию:
ENABLE_CLOCK_DIVIDER=1, CLOCK_DIVIDE=10000000 -> 5 Гц только у master;
ENABLE_SHORT_KEY_FILTER=1, SHORT_KEY_CYCLES=4.
Slave использует NET_CLK_IN напрямую. Местные 50 МГц нужны для индикаторов
и в роли slave. Нажатие и отпускание кнопок при 5 Гц удерживать по 1.5–2 с.
Роль CLOCK_MASTER задаётся выбранной ревизией; остальные параметры — в SV.
clock_settings.tcl читает литеральные значения из de0_cv_wrapper.sv.
Для 5 Гц сохранена более строгая модель STA 1 кГц из общего проекта:
это обход предела периода TimeQuest, а не физическая частота сети.
Собственный адрес: data/config.mem, hex-цифра 1..3. После изменения пересобрать.

## Сетевое подключение GPIO-0 (JP1)

| Сигнал | Контакт JP1 | FPGA |
|---|---:|---|
| NET_CLK_IN slave | 1 | N16 (CLK6P) |
| NET_CLK_OUT master | 2 | B16 |
| DATA_OUT[0] | 4 | C16 |
| DATA_OUT[1] | 5 | D17 |
| DATA_OUT[2] | 6 | K20 |
| DATA_IN[0] | 7 | K21 |
| DATA_IN[1] | 8 | K22 |
| DATA_IN[2] | 9 | M20 |
| GND | 12 или 30 | — |

Это физические контакты GPIO-0/JP1, не GPIO-1/JP2. Контакт 3 не используется.
Найти метку контакта 1 на плате; не считать контакты по виду снизу.
Уровни только 3.3 В. Не подавать такт на M9: там выход местного генератора.
В сети один master, его OUT подключается к IN до трёх slave с общей землёй.
OUT slave оставить неподключёнными. Выходы такта разных плат не соединять.
DATA_OUT одного узла соединить с DATA_IN другого. Для неиспользуемых входов
данных желательно 10 кОм к GND. Сеть не имеет внешних ready/ACK.
В текущем формате адреса 2-битные. Если используются только адреса 1..3,
четырём узлам не хватит уникальных ненулевых адресов без расширения формата.

## Проверка с ESP32

Открыть firmware/esp32/esp32_master_emulator/esp32_master_emulator.ino.
Arduino ESP32 Dev Module (WROOM-32); Serial 115200, Newline.
ESP32 адрес 2. Для примера задать DE0-CV адрес 3, прошить commutator_slave.

| ESP32 | DE0-CV JP1 |
|---|---:|
| GPIO25 CLK -> | 1 |
| GPIO26 TX -> | 7 |
| GPIO27 RX <- | 4 |
| GND | 12 или 30 |

JP1 контакт 2 не подключать: DE0-CV в роли slave, единственный master — ESP32.
После запуска такта нажать/отпустить RESET_N.
KEY1 -> TXRX_MODE, KEY0 -> LISTEN; ожидание на HEX3..0 = A000.
В Serial: send 3 1 -> через несколько секунд AD36.
send 3 2 -> AD3A; send 3 3 -> AD3E. raw FFF должен сохранить прежнее значение.
TX_DONE в Serial означает выдачу битов, а не подтверждение FPGA.
Для обратной отправки настроить в RAM маршрут 2 -> порт 1, затем создать
пакет в режиме LISTEN кнопкой KEY0 (назначение 2, данные 0..3).
echo on на ESP32 включает ответ на корректный пакет, адресованный узлу 2.
Полные команды: firmware/esp32/README_RU.txt.

## Проверки

python run_tests.py
python run_tests.py tb_de0_cv_network
python run_tests.py --esp32
python tools/check_pins.py --qsf fpga/de0_cv/commutator_slave.qsf --pin build/de0_cv/commutator_slave.pin

Для диагностики в check_pins использовать
--qsf fpga/de0_cv_bringup/de0_cv_bringup.qsf
--pin build/de0_cv_bringup/de0_cv_bringup.pin

В .pin ожидается правильное размещение и User Assignment=Y.
Восстановление/проверка путей и RTL-симуляция выполнены; Quartus и физические
DE0-CV/ESP32 в этой среде недоступны. Полная сборка/STA и испытание обязательны.

## Документация производителя

Terasic DE0-CV User Manual v1.1.2, Tables 3-2..3-7, Figure 3-12:
https://www.digitalelectronicsdeeds.com/learningmaterials/LM/Tutorials/DE0CV/DE0_CV_User_Manual_112.pdf

Схема Terasic DE0-CV, sheet 6 (N16=CLK6P), sheets 12/14 (GPIO/HEX):
https://edu-mmcs.sfedu.ru/pluginfile.php/19909/mod_folder/content/0/DE0-CV_v.1.2.1_SystemCD/Schematic/DE0-CV.pdf?forcedownload=1
