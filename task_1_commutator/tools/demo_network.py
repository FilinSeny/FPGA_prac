#!/usr/bin/env python3
"""Prepare isolated 3-FPGA images; build with Quartus; program one selected cable."""
from pathlib import Path
import argparse
import copy
import hashlib
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import check_pins

ROOT = Path(__file__).resolve().parents[1]
BOARDS = {'omdazz': 'omdazz_wrapper', 'de0_cv': 'de0_cv_wrapper'}
FORMAT = 1


def digest(paths):
    h = hashlib.sha256()
    for path in sorted(set(map(str, paths))):
        p = Path(path)
        if not p.is_file():
            raise ValueError(f'Missing dependency: {p}; run prepare again')
        h.update(path.encode()); h.update(b'\0'); h.update(p.read_bytes())
    return h.hexdigest()


def qsf_string(value):
    if any(c in value for c in '\n\r\0'):
        raise ValueError('Newline/NUL in project path')
    return '"' + value.replace('\\', '/').replace('"', '\\"') + '"'


def tcl_string(value):
    return '"' + value.replace('\\', '/').replace('"', '\\"').replace('$', '\\$').replace('[', '\\[').replace(']', '\\]') + '"'


def validate(config):
    nodes = config['nodes']
    if len(nodes) != 3 or sorted(n['id'] for n in nodes) != [1, 2, 3]:
        raise ValueError('Exactly node IDs 1,2,3 are required')
    if sorted(n['address'] for n in nodes) != [1, 2, 3]:
        raise ValueError('Addresses must be unique 1,2,3')
    if sum(n['role'] == 'master' for n in nodes) != 1:
        raise ValueError('Exactly one FPGA must be master; ESP32 is a separate test')
    graph = {}
    by_id = {n['id']: n for n in nodes}
    by_addr = {n['address']: n['id'] for n in nodes}
    for n in nodes:
        if n['board'] not in BOARDS or n['role'] not in ('master', 'slave'):
            raise ValueError('Board must be omdazz/de0_cv; role master/slave')
        routes = n['routes']
        if len(routes) != 4 or any(type(v) is not int or v not in range(4) for v in routes):
            raise ValueError('Routes: four integer port values 0..3 indexed by destination')
        if routes[0] != 0 or routes[n['address']] != 0:
            raise ValueError('Unused destination 0 and own route entries must be zero')
    for edge in config['links']:
        a, b = edge['a'], edge['b']
        pa, pb = edge['a_port'], edge['b_port']
        if a not in by_id or b not in by_id or a == b or pa not in (1, 2, 3) or pb not in (1, 2, 3):
            raise ValueError('Invalid data link')
        for endpoint, remote in (((a, pa), b), ((b, pb), a)):
            if endpoint in graph:
                raise ValueError('A physical port cannot connect to two peers')
            graph[endpoint] = remote
    for n in nodes:
        for destination in (1, 2, 3):
            current, seen = n['id'], set()
            while current != by_addr[destination]:
                if current in seen:
                    raise ValueError('Routing loop in demo configuration')
                seen.add(current)
                port = by_id[current]['routes'][destination]
                if (current, port) not in graph:
                    raise ValueError(f'No connected route from node {current} to address {destination}')
                current = graph[current, port]
    return config


def connection_text(config):
    by_id = {n['id']: n for n in config['nodes']}
    master = next(n for n in config['nodes'] if n['role'] == 'master')
    def endpoint(n, signal):
        maps = {
            'omdazz': {'clk_in':'FPGA PIN_24', 'clk_out':'FPGA PIN_141',
                       'tx1':'FPGA PIN_144','tx2':'FPGA PIN_3','tx3':'FPGA PIN_2',
                       'rx1':'FPGA PIN_143','rx2':'FPGA PIN_142','rx3':'FPGA PIN_1'},
            'de0_cv': {'clk_in':'JP1-1 (N16)', 'clk_out':'JP1-2 (B16)',
                       'tx1':'JP1-4 (C16)','tx2':'JP1-5 (D17)','tx3':'JP1-6 (K20)',
                       'rx1':'JP1-7 (K21)','rx2':'JP1-8 (K22)','rx3':'JP1-9 (M20)'}}
        return f"node{n['id']} {n['board']} {maps[n['board']][signal]}"
    lines = ['THREE FPGA CONNECTIONS / 3.3V ONLY',
             'Connect GND of all boards. ESP32 is NOT connected in this demo.',
             'OMDAZZ PIN = FPGA package pin, not connector position.',
             'DE0-CV JP1 = physical pin on GPIO-0; GND JP1-12 or JP1-30.', '', 'CLOCK:']
    for n in config['nodes']:
        if n['role'] == 'slave': lines.append(endpoint(master,'clk_out')+' -> '+endpoint(n,'clk_in'))
    lines += ['Leave NET_CLK_OUT of slave boards disconnected.', '', 'DATA (two wires per link):']
    used = set()
    for e in config['links']:
        a, b = by_id[e['a']], by_id[e['b']]
        pa, pb = e['a_port'], e['b_port']
        lines += [endpoint(a,f'tx{pa}')+' -> '+endpoint(b,f'rx{pb}'),
                  endpoint(b,f'tx{pb}')+' -> '+endpoint(a,f'rx{pa}')]
        used.update(((a['id'],pa),(b['id'],pb)))
    lines += ['', 'Unused DATA_IN: 10k pull-down to GND recommended.']
    for n in config['nodes']:
        for p in (1,2,3):
            if (n['id'],p) not in used:lines.append(endpoint(n,f'rx{p}')+' -> 10k -> GND')
    return '\n'.join(lines)+'\n'


def prepare(out, config_path, boards=None):
    config = json.loads(config_path.read_text(encoding='utf-8-sig'))
    config = copy.deepcopy(config)
    config['nodes'].sort(key=lambda n: n['id'])
    if boards:
        for node, board in zip(config['nodes'], boards):
            node['board'] = board
    validate(config)
    for board in {n['board'] for n in config['nodes']}:
        wrapper = (ROOT/'rtl'/f'{BOARDS[board]}.sv').read_text()
        divider = re.search(r"parameter\s+int\s+CLOCK_DIVIDE\s*=\s*([0-9_]+)", wrapper)
        enabled = re.search(r"parameter\s+bit\s+ENABLE_CLOCK_DIVIDER\s*=\s*1'b([01])", wrapper)
        if not divider or not enabled or enabled[1] != '1' or int(divider[1].replace('_','')) != 10000000:
            raise ValueError(f'{board}: demo requires default 5 Hz (divider enabled, CLOCK_DIVIDE=10000000)')
    out.mkdir(parents=True, exist_ok=True)
    if (out/'network_manifest.json').exists():
        old = json.loads((out/'network_manifest.json').read_text())
        if old.get('generator') != 'demo_network.py':
            raise ValueError('Output directory is not a generated demo')
    elif any(out.iterdir()):
        raise ValueError('Choose an empty output directory; refusing to overwrite unrelated files')
    result = {'generator': 'demo_network.py', 'format': FORMAT, 'root': str(ROOT),
              'clock_hz': 5, 'links': config['links'], 'nodes': []}
    for n in config['nodes']:
        board, role, number = n['board'], n['role'], n['id']
        revision = f"node{number}_{board}_addr{n['address']}_{role}"
        dest = out/f'node{number}'
        dest.mkdir(exist_ok=True)
        (dest/'data').mkdir(exist_ok=True)
        (dest/'data/config.mem').write_text(f"{n['address']:x}\n")
        (dest/'data/routes.mem').write_text(''.join(f'{v:x}\n' for v in n['routes']))
        source = ROOT/'fpga'/board
        common = source/'common.qsf'
        dependencies = [Path(__file__), ROOT/'tools/check_pins.py', common]
        qsf = ['# Generated by demo_network.py; edit demo JSON, then prepare again.']
        for line in common.read_text().splitlines():
            if any(f'-name {key} ' in line for key in ('PROJECT_OUTPUT_DIRECTORY', 'MISC_FILE', 'SDC_FILE')):
                continue
            if '-name SYSTEMVERILOG_FILE ' in line:
                rel = shlex.split(line)[-1]
                path = (source/rel).resolve()
                if not path.is_file(): raise ValueError(f'Missing RTL {path}')
                dependencies.append(path)
                line = 'set_global_assignment -name SYSTEMVERILOG_FILE ' + qsf_string(path.as_posix())
            qsf.append(line)
        # SDC copies remain per-node; its parameter reader points to the actual wrapper.
        sdc_original = source/f'{role}.sdc'
        settings_original = source/'clock_settings.tcl'
        io_original = source/'link_io.sdc'
        dependencies.extend((sdc_original, settings_original, io_original))
        (dest/f'{role}.sdc').write_text(sdc_original.read_text())
        settings = settings_original.read_text().splitlines()
        for i, line in enumerate(settings):
            if line.startswith('set h [open '):
                settings[i] = 'set h [open ' + tcl_string((ROOT/'rtl'/f'{BOARDS[board]}.sv').as_posix()) + ' r]'
        (dest/'clock_settings.tcl').write_text('\n'.join(settings)+'\n')
        (dest/'link_io.sdc').write_text(io_original.read_text())
        qsf.extend(['set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files',
                    f'set_global_assignment -name SDC_FILE {role}.sdc',
                    f"set_parameter -name CLOCK_MASTER {int(role == 'master')}",
                    'set_parameter -name CONFIG_FILE '+qsf_string('"data/config.mem"'),
                    'set_parameter -name ROUTE_FILE '+qsf_string('"data/routes.mem"'),
                    'set_global_assignment -name MISC_FILE data/config.mem',
                    'set_global_assignment -name MISC_FILE data/routes.mem'])
        (dest/f'{revision}.qsf').write_text('\n'.join(qsf)+'\n')
        (dest/f'{revision}.qpf').write_text(f'QUARTUS_VERSION = "21.1"\nPROJECT_REVISION = "{revision}"\n')
        dependencies.extend(dest/p for p in (f'{revision}.qsf', f'{revision}.qpf', f'{role}.sdc',
                                             'clock_settings.tcl', 'link_io.sdc', 'data/config.mem', 'data/routes.mem'))
        item = dict(n, directory=str(dest), revision=revision,
                    sof=str(dest/'output_files'/f'{revision}.sof'),
                    pin=str(dest/'output_files'/f'{revision}.pin'),
                    inputs=list(map(str, dependencies)))
        item['prepared_sha256'] = digest(item['inputs'])
        result['nodes'].append(item)
    (out/'connections.txt').write_text(connection_text(config))
    (out/'network_manifest.json').write_text(json.dumps(result, indent=2)+'\n')
    show(result)
    return result


def show(manifest):
    print('node  board     address role    routes(dst 0,1,2,3)')
    for n in manifest['nodes']:
        print(f"{n['id']:4}  {n['board']:9} {n['address']:7} {n['role']:7} {n['routes']}")
        print('      SOF:', n['sof'])
    print('Own-address entry is local delivery; value 0 in routes.mem is ignored for self.')


def load(out):
    path = out/'network_manifest.json'
    if not path.exists(): raise ValueError('Run prepare first; no manifest at '+str(path))
    m = json.loads(path.read_text())
    if m.get('generator') != 'demo_network.py' or m.get('format') != FORMAT:
        raise ValueError('Invalid generated manifest')
    if m.get('root') != str(ROOT): raise ValueError('Project moved: run prepare again in an empty output directory')
    return m


def select(m, which):
    return m['nodes'] if which == 'all' else [n for n in m['nodes'] if n['id'] == int(which)]


def find_tool(name, bin_dir=None, dry=False):
    folder = bin_dir or os.environ.get('QUARTUS_BIN')
    if folder:
        for basename in (name+'.exe', name):
            path = Path(folder)/basename
            if path.is_file(): return str(path)
        if dry: return str(Path(folder)/(name+'.exe' if os.name == 'nt' else name))
    path = shutil.which(name) or shutil.which(name+'.exe')
    if path: return path
    if dry: return name
    raise ValueError(f'{name} not found; use --quartus-bin or QUARTUS_BIN (Quartus bin64 directory)')


def run_process(args, cwd=None, log=None):
    print('RUN', subprocess.list2cmdline(list(map(str, args))), flush=True)
    if log:
        with Path(log).open('w', encoding='utf-8') as f:
            subprocess.run(args, cwd=cwd, stdout=f, stderr=subprocess.STDOUT, check=True)
    else:
        subprocess.run(args, cwd=cwd, check=True)


def ensure_prepared(n):
    if digest(n['inputs']) != n['prepared_sha256']:
        raise ValueError(f"node{n['id']}: sources/config changed since prepare; run prepare again")


def validate_pin(qsf, pin):
    expected = check_pins.expected_pins(qsf)
    actual = check_pins.actual_pins(pin)
    if not expected: raise ValueError('No QSF locations')
    bad = [name for name, pos in expected.items() if actual.get(name) != (pos, 'Y')]
    if bad: raise ValueError('Compiled pin assignments missing/ignored: '+', '.join(bad))


def build_node(n, bin_dir=None, dry=False):
    ensure_prepared(n)
    dest, rev = Path(n['directory']), n['revision']
    command = [find_tool('quartus_sh', bin_dir, dry), '--flow', 'compile', rev, '-c', rev]
    if dry:
        print('CWD', dest); print('DRY RUN', subprocess.list2cmdline(command)); return
    sof, pin = Path(n['sof']), Path(n['pin'])
    # Only generated products; prevents an old successful image from masking a failed build.
    sof.unlink(missing_ok=True); pin.unlink(missing_ok=True)
    stamp = dest/'build_stamp.json'; stamp.unlink(missing_ok=True)
    run_process(command, cwd=dest, log=dest/'compile.log')
    if not sof.is_file() or sof.stat().st_size == 0: raise ValueError('Quartus returned no SOF: '+str(sof))
    validate_pin(dest/f'{rev}.qsf', pin)
    ensure_prepared(n)
    stamp.write_text(json.dumps({'inputs_sha256': digest(n['inputs']),
                                'sof_sha256': hashlib.sha256(sof.read_bytes()).hexdigest()}, indent=2)+'\n')
    print('BUILT + PIN CHECK PASS:', sof)


def program_node(n, cable, device=1, bin_dir=None, dry=False):
    ensure_prepared(n)
    if device < 1: raise ValueError('JTAG device index starts at 1')
    sof = Path(n['sof'])
    if not dry:
        stamp_file = Path(n['directory'])/'build_stamp.json'
        if not stamp_file.is_file() or not sof.is_file(): raise ValueError('Build this node first')
        stamp = json.loads(stamp_file.read_text())
        if stamp['inputs_sha256'] != digest(n['inputs']) or stamp['sof_sha256'] != hashlib.sha256(sof.read_bytes()).hexdigest():
            raise ValueError('Stale/modified image: rebuild before programming')
    command = [find_tool('quartus_pgm', bin_dir, dry), '-c', str(cable), '-m', 'JTAG', '-o',
               f'p;{sof.as_posix()}@{device}']
    print(f"Selected node{n['id']}, {n['board']}, address {n['address']}, {n['role']}")
    if dry: print('DRY RUN', subprocess.list2cmdline(command))
    else: run_process(command, cwd=Path(n['directory']))


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='action', required=True)
    for name in ('prepare', 'build', 'program', 'show', 'cables', 'devices'):
        p = sub.add_parser(name)
        p.add_argument('--out', type=Path, default=ROOT/'build/demo')
        p.add_argument('--quartus-bin', help='directory containing quartus_sh, quartus_pgm, jtagconfig')
        if name == 'prepare':
            p.add_argument('--config', type=Path, default=ROOT/'demo/chain3_omdazz.json')
            p.add_argument('--boards', nargs=3, choices=BOARDS, metavar=('NODE1', 'NODE2', 'NODE3'))
        if name == 'build': p.add_argument('--node', choices=('1','2','3','all'), default='all')
        if name == 'program':
            p.add_argument('--node', choices=('1','2','3'), required=True)
            p.add_argument('--cable', required=True, help='explicit cable ID or exact name from cables/devices')
            p.add_argument('--device', type=int, default=1)
        if name in ('build','program'): p.add_argument('--dry-run', action='store_true')
    args = parser.parse_args(argv)
    out = args.out if args.out.is_absolute() else ROOT/args.out
    out = out.resolve()
    try:
        if args.action == 'prepare':
            config = args.config if args.config.is_absolute() else ROOT/args.config
            prepare(out, config, args.boards)
        elif args.action in ('cables', 'devices'):
            name = 'quartus_pgm' if args.action == 'cables' else 'jtagconfig'
            run_process([find_tool(name,args.quartus_bin)] + (['--list'] if args.action == 'cables' else []))
        else:
            m = load(out)
            if args.action == 'show': show(m)
            elif args.action == 'build':
                for n in select(m,args.node): build_node(n,args.quartus_bin,args.dry_run)
            else: program_node(select(m,args.node)[0],args.cable,args.device,args.quartus_bin,args.dry_run)
    except (ValueError, KeyError, OSError, subprocess.CalledProcessError) as e:
        parser.error(str(e)+'; compilation details, if any: node directory/compile.log')
    return 0

if __name__ == '__main__':
    sys.exit(main())
