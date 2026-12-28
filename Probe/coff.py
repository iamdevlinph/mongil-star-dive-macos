"""Use the LLVM assembler to target Windows COFF where MinGW isn't installed."""
from ctypes import CDLL, POINTER, c_int, c_void_p, c_char_p, byref
from ctypes.util import find_library
from pathlib import Path
import re, sys

llvm = CDLL(find_library("LLVM-19") or find_library("LLVM-17"))
ptr = c_void_p
string = c_char_p
def api(name, returns, *types):
    fn = getattr(llvm, 'LLVM' + name)
    fn.argtypes, fn.restype = types, returns
    return fn

for part in ('TargetInfo', 'Target', 'TargetMC', 'AsmParser', 'AsmPrinter'):
    api('InitializeX86'+part, None)()
triple = b'x86_64-w64-windows-gnu'
target, err = ptr(), string()
if api('GetTargetFromTriple', c_int, string, POINTER(ptr), POINTER(string))(triple, byref(target), byref(err)):
    raise SystemExit(err.value)
machine = api('CreateTargetMachine', ptr, ptr, string, string, string, c_int, c_int, c_int)(
    target, triple, b'generic', b'', 2, 0, 0)
module = api('ModuleCreateWithName', ptr, string)(b'graphics-check')
api('SetTarget', None, ptr, string)(module, triple)
asm = Path(sys.argv[1]).read_text()
asm = re.sub(r'^\s*\.(type|size|file)\s+.*$|^\s*\.section\s+\.note.*$', '', asm, flags=re.M)
asm = re.sub(r'\.section\s+\.rodata.*', '.section .rdata,"dr"', asm)
asm = asm.replace('@PLT', '').replace('.string', '.asciz')
api('SetModuleInlineAsm', None, ptr, string)(module, asm.encode())
if api('TargetMachineEmitToFile', c_int, ptr, ptr, string, c_int, POINTER(string))(
        machine, module, sys.argv[2].encode(), 1, byref(err)):
    raise SystemExit(err.value)
