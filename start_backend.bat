@echo off
echo Starting PetScan Backend...
cd /d "%~dp0backend"
uvicorn main:app --reload --port 8000
