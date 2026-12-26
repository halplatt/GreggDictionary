:: Portfolio CSV Upload Script
:: Uploads any selected CSV file to GitHub as finance/Portfolios.csv
@echo off
cd /d "%~dp0"
powershell.exe -ExecutionPolicy Bypass -File "%~dp0upload-portfolio.ps1"