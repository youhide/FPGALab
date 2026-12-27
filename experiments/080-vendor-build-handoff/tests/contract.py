"""Synthetic contract tests: no fake report is evidence of an actual build."""
import importlib.util
from pathlib import Path
import tempfile
import unittest

spec = importlib.util.spec_from_file_location("build", Path(__file__).resolve().parents[1]/"build.py")
build = importlib.util.module_from_spec(spec)
spec.loader.exec_module(build)
TOOL = "Quartus Prime Shell Version 17.0.2 Build 602 SJ Lite Edition"

class Contract(unittest.TestCase):
    def test_version(self):
        self.assertTrue(build.qualified_version(TOOL))
        self.assertTrue(build.qualified_version(TOOL.replace("Lite", "Standard")))
        for bad in ("17.0.1", "Pro Edition", "Build 601"):
            v = TOOL.replace("17.0.2", bad) if bad == "17.0.1" else TOOL.replace("Lite Edition", bad) if bad == "Pro Edition" else TOOL.replace("Build 602", bad)
            self.assertFalse(build.qualified_version(v))
    def test_inventory_mutation(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d).resolve(); f=p/"source.sv";f.write_text("first")
            i={"source.sv":build.digest(f)};build.verify_inputs(p,i)
            f.write_text("different")
            with self.assertRaises(ValueError):build.verify_inputs(p,i)
    def test_unexpected_input(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d).resolve();f=p/"new.sv";f.write_text("x")
            with self.assertRaises(ValueError):build.verify_inputs(p,{})
    def test_symlink_input(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d).resolve();(p/"a").write_text("a");(p/"b").symlink_to(p/"a")
            with self.assertRaises(ValueError):build.verify_inputs(p,{})
    def test_missing_reports(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d).resolve()
            row=build.evidence(p,0,TOOL)
            self.assertEqual(row["stage"],"compile_incomplete")
            self.assertEqual(len(row["missing_outputs"]),len(build.REQUIRED))
            self.assertFalse(row["programming_allowed"])
    def test_outputs_are_review_only(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d).resolve();o=p/"output_files";o.mkdir()
            for f in build.REQUIRED:(o/f).write_text("SYNTHETIC FIXTURE ONLY")
            row=build.evidence(p,0,TOOL)
            self.assertEqual(row["stage"],"compile_finished_review_required")
            self.assertFalse(row["hardware_qualified"])
            self.assertFalse(row["programming_allowed"])
            self.assertEqual(build.evidence(p,1,TOOL)["stage"],"compile_incomplete")
            self.assertEqual(build.evidence(p,0,"wrong version")["stage"],"compile_incomplete")
            (o/build.REQUIRED[0]).write_text("")
            self.assertEqual(build.evidence(p,0,TOOL)["stage"],"compile_incomplete")
            f=o/build.REQUIRED[0];f.unlink();f.symlink_to(o/build.REQUIRED[1])
            self.assertIn(build.REQUIRED[0],build.evidence(p,0,TOOL)["missing_outputs"])
if __name__=="__main__":unittest.main()
