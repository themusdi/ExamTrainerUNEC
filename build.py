"""Build a standalone Exam Trainer for the current operating system.

Windows -> dist/ExamTrainer.exe, macOS -> dist/ExamTrainer.app, Linux -> dist/ExamTrainer.
PyInstaller makes a program for the system it runs on, so build once on each system.

    python build.py     (Windows: build.bat, macOS/Linux: ./build.sh)
"""
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
VENV = ROOT / '.venv'


def venv_python():
    return VENV / ('Scripts/python.exe' if os.name == 'nt' else 'bin/python')


def main():
    py = venv_python()
    if not py.exists():
        try:
            subprocess.check_call([sys.executable, '-m', 'venv', str(VENV)])
        except (subprocess.CalledProcessError, OSError) as e:
            print('Could not create the .venv environment.\n'
                  'On Debian/Ubuntu install the tools with:  sudo apt install python3-venv python3-tk\n'
                  'On Fedora:  sudo dnf install python3-tkinter\n'
                  f'({e})')
            raise SystemExit(1)
        py = venv_python()
        subprocess.check_call([str(py), '-m', 'pip', 'install', '--upgrade', 'pip'])
        subprocess.check_call([str(py), '-m', 'pip', 'install', '-r', str(ROOT / 'requirements.txt')])
    subprocess.check_call([str(py), '-m', 'pip', 'install', 'pyinstaller'])
    subprocess.check_call([
        str(py), '-m', 'PyInstaller', '--noconfirm', '--clean', '--windowed', '--onefile',
        '--name', 'ExamTrainer',
        '--distpath', str(ROOT / 'dist'),
        '--workpath', str(ROOT / 'build'),
        '--specpath', str(ROOT / 'build'),
        '--collect-all', 'pdfplumber', '--collect-all', 'pypdfium2', '--collect-submodules', 'pdfminer',
        str(ROOT / 'main.py'),
    ], cwd=ROOT)
    if sys.platform == 'win32':
        out = 'dist\\ExamTrainer.exe'
    elif sys.platform == 'darwin':
        out = 'dist/ExamTrainer.app'
    else:
        out = 'dist/ExamTrainer'
    print(f'Done: {out}')


if __name__ == '__main__':
    main()
