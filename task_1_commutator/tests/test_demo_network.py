#!/usr/bin/env python3
"""Standard-library tests. Quartus/programmer are mocked: never touches hardware."""
from pathlib import Path
import contextlib
import copy
import io
import json
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tools'))
import demo_network as demo

class DemoTests(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory(prefix='fpga demo with spaces ')
        self.addCleanup(self.temp.cleanup)
        self.out=Path(self.temp.name)/'out'
        self.calls=[]
    def prepare(self, boards=None):
        with contextlib.redirect_stdout(io.StringIO()):
            return demo.prepare(self.out,ROOT/'demo/chain3_omdazz.json',boards)
    def fake_run(self,args,cwd=None,log=None):
        self.calls.append(args)
        if '--flow' in args:
            revision=args[3]
            output=Path(cwd)/'output_files';output.mkdir(exist_ok=True)
            (output/(revision+'.sof')).write_bytes(b'FAKE SOF FOR TOOL TEST ONLY')
            pins=demo.check_pins.expected_pins(Path(cwd)/(revision+'.qsf'))
            (output/(revision+'.pin')).write_text('\n'.join(f'{name} : {pin} : output : 3.3-V LVTTL : : 1 : Y' for name,pin in pins.items()))
    def test_prepare_addresses_routes_and_unchanged_sources(self):
        paths=[ROOT/'data/config.mem',ROOT/'fpga/omdazz/common.qsf',ROOT/'rtl/omdazz_wrapper.sv']
        before=[p.read_bytes() for p in paths]
        manifest=self.prepare(['omdazz','de0_cv','omdazz'])
        self.assertEqual([n['board'] for n in manifest['nodes']],['omdazz','de0_cv','omdazz'])
        for n in manifest['nodes']:
            d=Path(n['directory'])
            self.assertEqual((d/'data/config.mem').read_text(),str(n['address'])+'\n')
            self.assertEqual(list(map(int,(d/'data/routes.mem').read_text().split())),n['routes'])
            self.assertIn('set_parameter -name ROUTE_FILE "\\"data/routes.mem\\""', (d/(n['revision']+'.qsf')).read_text())
            demo.ensure_prepared(n)
        self.assertEqual(before,[p.read_bytes() for p in paths])
    def test_build_and_program_explicit_one_node(self):
        node=self.prepare()['nodes'][1]
        with patch.object(demo,'find_tool',return_value='mock_quartus'),patch.object(demo,'run_process',side_effect=self.fake_run),contextlib.redirect_stdout(io.StringIO()):
            demo.build_node(node)
            demo.program_node(node,'USB-Blaster [USB-7]',device=2)
        self.assertEqual(len(self.calls),2)
        self.assertIn('USB-Blaster [USB-7]',self.calls[1])
        self.assertTrue(self.calls[1][-1].endswith('.sof@2'))
        self.assertIn('addr2_slave',self.calls[1][-1])
    def test_reject_modified_sof(self):
        node=self.prepare()['nodes'][0]
        with patch.object(demo,'find_tool',return_value='mock'),patch.object(demo,'run_process',side_effect=self.fake_run),contextlib.redirect_stdout(io.StringIO()):
            demo.build_node(node)
            Path(node['sof']).write_bytes(b'changed')
            with self.assertRaisesRegex(ValueError,'modified image'):demo.program_node(node,'1')
        self.assertEqual(len(self.calls),1)
    def test_reject_modified_config_and_unbuilt(self):
        node=self.prepare()['nodes'][0]
        with self.assertRaisesRegex(ValueError,'Build this node first'):demo.program_node(node,'1')
        (Path(node['directory'])/'data/routes.mem').write_text('0\n0\n2\n2\n')
        with self.assertRaisesRegex(ValueError,'changed since prepare'):demo.build_node(node,dry=True)
    def test_bad_pins_no_stamp(self):
        node=self.prepare()['nodes'][0]
        def fake_bad(args,cwd=None,log=None):
            self.fake_run(args,cwd,log)
            p=Path(node['pin']);p.write_text(p.read_text().replace(' : Y',' : N'))
        with patch.object(demo,'find_tool',return_value='mock'),patch.object(demo,'run_process',side_effect=fake_bad),contextlib.redirect_stdout(io.StringIO()):
            with self.assertRaisesRegex(ValueError,'assignments missing/ignored'):demo.build_node(node)
        self.assertFalse((Path(node['directory'])/'build_stamp.json').exists())
    def test_validate_topology_loops_roles_and_addresses(self):
        original=json.loads((ROOT/'demo/chain3_omdazz.json').read_text())
        demo.validate(original)
        for mutation in ('loop','master','address'):
            c=copy.deepcopy(original)
            if mutation=='loop':c['nodes'][1]['routes'][3]=1
            elif mutation=='master':c['nodes'][1]['role']='master'
            else:c['nodes'][1]['address']=1
            with self.assertRaises(ValueError):demo.validate(c)
    def test_dry_runs_do_not_call_tools(self):
        node=self.prepare()['nodes'][0]
        with patch.object(demo,'run_process') as run,contextlib.redirect_stdout(io.StringIO()):
            demo.build_node(node,dry=True)
            demo.program_node(node,'1',dry=True)
        run.assert_not_called()
        self.assertFalse(Path(node['sof']).exists())
    def test_refuse_unrelated_output(self):
        self.out.mkdir();(self.out/'important.txt').write_text('keep')
        with self.assertRaisesRegex(ValueError,'empty output'):self.prepare()
        self.assertEqual((self.out/'important.txt').read_text(),'keep')

if __name__=='__main__':unittest.main(verbosity=2)
