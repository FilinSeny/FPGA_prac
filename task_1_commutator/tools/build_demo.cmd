@echo off
python "%~dp0demo_network.py" build %*
exit /b %errorlevel%
