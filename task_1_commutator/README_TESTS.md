Инструкция по тестам, зависимостям и миграции перенесена в README.md.
Обычный набор: 20/20 PASS. Полный --all с историческими тестами: 20/23 PASS.

Новые тесты внешнего индикатора DE0-Nano: `tb_external_seven_seg`,
`tb_de0_nano_standalone`, `tb_de0_nano_bringup`. Они включены в обычный запуск.

DE0-CV: `tb_de0_cv_hex_adapter`, `tb_de0_cv_standalone`, `tb_de0_cv_bringup`,
`tb_de0_cv_network` включены в обычный прогон. Последний проверяет приём
трёх кадров ESP32-формата, перезапись буфера, отбрасывание FFF и внешний такт.
`python run_tests.py --esp32` — отдельный запуск C++ host-тестов (нужен g++/clang++).
Это не сборка Arduino SDK и не проверка физического GPIO.

Таблица из прошивки: `tb_ram_boot_routes`; три узла с настоящими обёртками:
`tb_three_fpga_demo`. Оба включены в обычный FPGA-прогон.
Инструменты подготовки/сборки/выбора SOF: `python tests/test_demo_network.py`.
Сборки Quartus/programmer в этих Python-тестах заменены заглушками.
ESP32 host-прогон теперь включает S3 и classic для ветвей Arduino API 2.x/3.x.
