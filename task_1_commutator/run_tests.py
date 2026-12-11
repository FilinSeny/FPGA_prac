#!/usr/bin/env python3
"""Run tests: python3 run_tests.py [test_name ...] [--all | --list]. Requires Icarus."""
from pathlib import Path
import argparse, os, re, shlex, shutil, subprocess, sys
ROOT = Path(__file__).resolve().parent
SOURCES = ['top', 'commutator', 'ram', 'seven_seg_disp', 'key_handler',
           'txrx', 'transmitter', 'receiver', 'pac_maker', 'fifo', 'wrapper']
CURRENT = ['tb_ram', 'tb_top_ram', 'tb_transmitter', 'tb_tx_rx',
           'tb_one_top_manual', 'tb_two_tops', 'tb_two_tops_fsm',
           'tb_self_packets', 'tb_txrx_reject_ones', 'tb_txrx_headers']

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('tests', nargs='*', help='test filenames or names, e.g. tb_self_packets')
    parser.add_argument('--all', action='store_true', help='also audit obsolete/failing original testbenches')
    parser.add_argument('--list', action='store_true', help='list available tests without running')
    args=parser.parse_args()
    available=sorted({x.stem for x in ROOT.glob('tb*.sv')} | {x.stem for x in ROOT.glob('testbanch*.sv')})
    if args.list:
        print('\n'.join(available)); return 0
    if args.all and args.tests: parser.error('Choose test names or --all, not both.')
    requested=[Path(name).stem for name in args.tests]
    for name in requested:
        if name not in available: parser.error('Unknown test: '+name+' (use --list)')
    tests=list(dict.fromkeys(requested)) if requested else available if args.all else CURRENT
    iv=os.environ.get('IVERILOG','iverilog'); vv=os.environ.get('VVP','vvp')
    if not shutil.which(iv) or not shutil.which(vv):
        parser.error('Install iverilog and vvp, or set IVERILOG/VVP paths.')
    build=ROOT/'build';build.mkdir(exist_ok=True)
    failures=[]; summary=[]
    for name in tests:
        text=(ROOT/(name+'.sv')).read_text()
        match=re.search(r'^\s*module\s+(\w+)',text,re.M)
        if not match: raise RuntimeError('No testbench module in '+name)
        # Independent simulation/images: only the own address changes in config.
        cases=[1,2,3] if name=='tb_self_packets' else [None]
        for self_addr in cases:
            label=name if self_addr is None else f'{name}_addr{self_addr}'
            workdir=build
            parameters=[]
            if self_addr is not None:
                case_root=build/'self_packets'/f'addr{self_addr}'
                data_dir=case_root/'data'; data_dir.mkdir(parents=True,exist_ok=True)
                (data_dir/'config.mem').write_text(f'{self_addr:x}\n')
                workdir=case_root/'run';workdir.mkdir(exist_ok=True)
                parameters=[f'-P{match[1]}.SELF_ADDR={self_addr}']
            cmd=[iv,*shlex.split(os.environ.get('IVERILOG_FLAGS','')),'-g2012','-s',match[1],
                 *parameters,'-o',str(build/(label+'.vvp'))]
            cmd += [str(ROOT/(s+'.sv')) for s in SOURCES]+[str(ROOT/(name+'.sv'))]
            comp=subprocess.run(cmd,capture_output=True,text=True)
            log=comp.stdout+comp.stderr
            status='COMPILE_FAIL' if comp.returncode else 'PASS'
            if not comp.returncode:
                try:
                    sim=subprocess.run([vv,str(build/(label+'.vvp'))],cwd=workdir,
                                       capture_output=True,text=True,timeout=30)
                    log+='\n'+sim.stdout+sim.stderr
                    if sim.returncode or re.search(r'(?m)^ERROR:',sim.stdout): status='FAIL'
                except subprocess.TimeoutExpired: status='TIMEOUT';log+='\nTIMEOUT'
            (build/(label+'.log')).write_text(log)
            line=f'{label}: {status}'
            print(line);summary.append(line)
            if status!='PASS': failures.append(label)
    (build/'test_summary.txt').write_text('\n'.join(summary)+'\n')
    print(f'{len(summary)-len(failures)}/{len(summary)} passed; logs: build/*.log')
    return bool(failures)
if __name__=='__main__': sys.exit(main())
