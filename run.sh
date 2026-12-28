#!/usr/bin/env bash
# Start Exam Trainer on macOS and Linux.  (Windows: double-click run.bat)
set -e
cd "$(dirname "$0")"

if command -v python3 >/dev/null 2>&1; then
    PY=python3
elif command -v python >/dev/null 2>&1; then
    PY=python
else
    echo "Python 3 was not found. Install Python 3.9+ from https://www.python.org/downloads/"
    exit 1
fi

if ! "$PY" -c "import tkinter" >/dev/null 2>&1; then
    echo "Tkinter is missing (it is the standard Python GUI toolkit)."
    echo "On Debian/Ubuntu:  sudo apt install python3-venv python3-tk"
    echo "On Fedora:  sudo dnf install python3-tkinter"
    echo "On macOS install Python from https://www.python.org/downloads/ (it includes Tkinter)."
    exit 1
fi

if [ ! -x ".venv/bin/python" ]; then
    echo "First start: setting up - this takes a minute..."
    "$PY" -m venv .venv
    .venv/bin/python -m pip install --upgrade pip
    .venv/bin/python -m pip install -r requirements.txt
fi

exec .venv/bin/python main.py "$@"
