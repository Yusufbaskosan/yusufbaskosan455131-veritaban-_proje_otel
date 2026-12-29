@echo off
setlocal
cd /d "%~dp0backend"
if not exist ".env" (
 echo Once eski backend klasorundeki .env dosyasini burada backend icine kopyalayin.
 goto end
)
echo DataGrip'te mevcut OtelDB icin 09_GUNCELLE.sql tamamlanmis olmalidir.
if not exist "node_modules\mssql\package.json" (
 call npm.cmd install
 if errorlevel 1 goto end
)
call npm.cmd run seed
if errorlevel 1 goto end
call npm.cmd run rapor
if errorlevel 1 echo Rapor komutunun sonucunu kontrol edin.
echo Tarayicida http://localhost:3000 adresini acin.
call npm.cmd start
:end
pause
