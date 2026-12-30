"""Host-only guards for the deliberately restricted IR adapter."""
from pathlib import Path
import importlib.util
import tempfile
import unittest
ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location("blood_dos",ROOT/"blood-dos.py")
mod=importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
BASE='target triple = "wasm32-unknown-unknown"\n' \
     'define hidden fastcc noundef i8 @blood$hello_hello.main$1234() {\n ret i8 0\n}\n'
class GuardTests(unittest.TestCase):
    def run_ir(self,src):
        with tempfile.TemporaryDirectory() as d:
            Path(d,"one.ll").write_text(src)
            return mod.retarget(Path(d),"hello")
    def test_entry(self):
        s,n=self.run_ir(BASE)
        self.assertEqual(n,1)
        self.assertIn("define dso_local noundef i8 @blood_main()",s)
        self.assertIn("ret i8 0",s)
        self.assertNotIn("target triple",s)
    def test_wrong_target(self):
        with self.assertRaises(ValueError): self.run_ir(BASE.replace("wasm32","wasm64"))
    def test_wrong_entry_abi(self):
        with self.assertRaises(ValueError): self.run_ir(BASE.replace("noundef i8","noundef i32",1))
    def test_foreign_function(self):
        with self.assertRaises(ValueError): self.run_ir(BASE+'define i8 @foreign() { ret i8 0 }\n')
    def test_wasm_intrinsic(self):
        with self.assertRaises(ValueError): self.run_ir(BASE+'declare i32 @llvm.wasm.memory.size.i32(i32)\n')
if __name__=="__main__": unittest.main()
