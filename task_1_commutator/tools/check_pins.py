#!/usr/bin/env python3
"""Compare a compiled Quartus .pin against the selected .qsf (including source)."""
import argparse
from pathlib import Path
import re

def expected_pins(path, seen=None):
    seen = set() if seen is None else seen
    path = path.resolve()
    if path in seen:
        return {}
    seen.add(path)
    pins = {}
    for line in path.read_text(encoding="utf-8-sig").splitlines():
        source = re.fullmatch(r'\s*source\s+([^\s]+)\s*', line)
        if source:
            pins.update(expected_pins(path.parent / source[1].strip('"'), seen))
        match = re.fullmatch(r'\s*set_location_assignment\s+PIN_(\w+)\s+-to\s+(\S+)\s*', line)
        if match:
            pins[match[2].strip('{}"')] = match[1]
    return pins

def actual_pins(path):
    pins = {}
    for line in path.read_text(encoding="utf-8-sig", errors="replace").splitlines():
        fields = [x.strip() for x in line.split(':')]
        if len(fields) >= 7 and fields[2] in ('input', 'output', 'bidir'):
            pins[fields[0]] = (fields[1], fields[-1])
    return pins

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--qsf', type=Path, required=True)
    parser.add_argument('--pin', type=Path, required=True)
    args = parser.parse_args()
    expected = expected_pins(args.qsf)
    actual = actual_pins(args.pin)
    errors = []
    if not expected:
        errors.append('No explicit pin assignments found in QSF')
    for name, location in expected.items():
        if name not in actual:
            errors.append(f'{name}: absent from PIN report; expected PIN_{location}')
        elif actual[name][0] != location or actual[name][1] != 'Y':
            errors.append(f'{name}: actual PIN_{actual[name][0]}, User Assignment={actual[name][1]}; expected PIN_{location}, Y')
    for error in errors:
        print('ERROR:', error)
    if errors:
        print('FAIL: do not use this build until pin assignments are resolved')
        return 1
    print(f'PASS: {len(expected)} pin assignments match, all User Assignment=Y')
    return 0

if __name__ == '__main__':
    raise SystemExit(main())
