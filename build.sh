#!/usr/bin/env bash
# Build a standalone Exam Trainer for macOS (.app) or Linux (binary).  (Windows: build.bat)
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

exec "$PY" build.py
