@echo off
echo Starting Backend...
cd backend
call venv\Scripts\activate
start "Flask Backend" cmd /k python app.py
cd ..

echo Starting Frontend...
cd flutter_app
start "Flutter Frontend" cmd /k flutter run
cd ..
echo Done.