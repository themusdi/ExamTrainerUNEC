"""Start Exam Trainer on Windows, macOS and Linux.

On the first start this creates a private virtual environment (.venv) and installs the packages
from requirements.txt. After that it only starts main.py.

    python run.py      (Windows: run.bat does the same)
    python3 run.py     (macOS / Linux: ./run.sh does the same)
"""
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
VENV = ROOT / '.venv'


def venv_python(console=True):
    if os.name == 'nt':
        scripts = VENV / 'Scripts'
        if not console and (scripts / 'pythonw.exe').exists():
            return scripts / 'pythonw.exe'
        return scripts / 'python.exe'
    return VENV / 'bin' / 'python'


def ensure_venv():
    py = venv_python()
    if py.exists():
        return py
    print('First start: setting up - this takes a minute...', flush=True)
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
    return py


def main():
    try:
        import tkinter  # noqa: F401
    except ImportError:
        print('Tkinter is missing (it is the standard Python GUI toolkit).\n'
              'On Debian/Ubuntu:  sudo apt install python3-tk\n'
              'On Fedora:  sudo dnf install python3-tkinter\n'
              'On macOS install Python from https://www.python.org/downloads/ (it includes Tkinter).')
        raise SystemExit(1)
    py = ensure_venv()
    args = [str(py), str(ROOT / 'main.py'), *sys.argv[1:]]
    if os.name == 'nt':
        subprocess.Popen(args)                 # pythonw.exe -> no console window
    else:
        os.chdir(ROOT)
        os.execv(str(py), args)


if __name__ == '__main__':
    main()
