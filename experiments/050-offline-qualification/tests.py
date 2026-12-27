#!/usr/bin/env python3
import unittest,tempfile,pathlib,hashlib
from audit import check_route,verify_files

def candidate():
    return dict(accepted=True,exit_code=0,timing_samples=[dict(mhz=52.1,met_target=True)],rbf_sha256='a'*64)
class Audit(unittest.TestCase):
    def test_pass(self):check_route(candidate())
    def test_exit_failure(self):
        r=candidate();r['exit_code']=1
        with self.assertRaises(ValueError):check_route(r)
    def test_false_timing(self):
        r=candidate();r['timing_samples'][0]['mhz']=49.9
        with self.assertRaises(ValueError):check_route(r)
    def test_intermediate_failure(self):
        r=candidate();r['timing_samples'].insert(0,dict(mhz=49.9,met_target=False))
        with self.assertRaises(ValueError):check_route(r)
    def test_missing_hash(self):
        r=candidate();r['rbf_sha256']=None
        with self.assertRaises(ValueError):check_route(r)
    def test_rejected_hash(self):
        r=candidate();r['accepted']=False
        with self.assertRaises(ValueError):check_route(r)
    def test_pinned_mismatch(self):
        with tempfile.TemporaryDirectory() as d:
            root=pathlib.Path(d);p=root/'source';p.write_text('expected')
            digest=hashlib.sha256(p.read_bytes()).hexdigest();verify_files(root,{'source':digest})
            p.write_text('changed')
            with self.assertRaises(ValueError):verify_files(root,{'source':digest})
if __name__=='__main__':unittest.main()
