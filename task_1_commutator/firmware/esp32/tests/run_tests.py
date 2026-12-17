#!/usr/bin/env python3
"""Host tests only. Requires g++/clang++; no ESP32 SDK or physical GPIO validation."""
from pathlib import Path
import os, shutil, subprocess, tempfile
root=Path(__file__).resolve().parent
compiler=os.environ.get('CXX') or shutil.which('g++') or shutil.which('clang++')
if not compiler: raise SystemExit('Install g++/clang++, or set CXX')
with tempfile.TemporaryDirectory() as tmp:
    cases=[('test_packet_link.cpp',[])]
    for target in ('CONFIG_IDF_TARGET_ESP32', 'CONFIG_IDF_TARGET_ESP32S3'):
        for api in (2,3):
            cases.append(('test_serial_sketch.cpp',[f'-D{target}=1',f'-DESP_ARDUINO_VERSION_MAJOR={api}']))
    for i,(name,flags) in enumerate(cases):
        exe=str(Path(tmp)/f'test_{i}')
        subprocess.run([compiler,'-std=c++11','-O2','-Wall','-Wextra','-Werror',
                        '-I'+str(root/'stubs'),*flags,str(root/name),'-o',exe],check=True)
        subprocess.run([exe],check=True)
print(f'{len(cases)}/{len(cases)} host tests passed; classic + S3, APIs mocked; not a target SDK build')
