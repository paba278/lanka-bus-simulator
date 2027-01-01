@echo off
rem Starts the game's server if it is not running yet, then opens the game in the browser.
cd /d "%~dp0"
curl -s -o nul http://localhost:5378/ || (start "Lanka Bus server" /min node serve.mjs 5378 & timeout /t 2 /nobreak >nul)
start "" http://localhost:5378/
