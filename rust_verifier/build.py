"""Build script to compile rust_verifier/src/lib.rs via rustc directly (zero external crates)
and verify the zero-libm invariant on the compiled shared library."""

import argparse
import os
import platform
import shutil
import struct
import subprocess
import sys
from typing import List, Set


FORBIDDEN_LIBM_SYMBOLS: Set[str] = {
    "log", "logf", "log2", "log2f", "log10", "log10f",
    "exp", "expf", "exp2", "exp2f",
    "pow", "powf", "cbrt", "cbrtf",
    "sin", "sinf", "cos", "cosf", "tan", "tanf",
}


def _default_lib_path() -> str:
    here = os.path.dirname(os.path.abspath(__file__))
    sysname = platform.system()
    if sysname == "Windows":
        out_name = "cegis_bellman_v2.dll"
    elif sysname == "Darwin":
        out_name = "libcegis_bellman_v2.dylib"
    else:
        out_name = "libcegis_bellman_v2.so"
    return os.path.join(here, out_name)


def _pe_imported_symbols(pe_path: str) -> List[str]:
    """Pure-Python PE32/PE32+ import table parser (zero external tools required)."""
    with open(pe_path, "rb") as fh:
        data = fh.read()
    if data[:2] != b"MZ":
        raise RuntimeError(f"Not a valid PE file: {pe_path}")
    pe_off = struct.unpack_from("<I", data, 0x3C)[0]
    if data[pe_off : pe_off + 4] != b"PE\x00\x00":
        raise RuntimeError(f"Invalid PE signature in {pe_path}")
    coff_off = pe_off + 4
    n_sections, = struct.unpack_from("<H", data, coff_off + 2)
    opt_size, = struct.unpack_from("<H", data, coff_off + 16)
    opt_off = coff_off + 20
    magic, = struct.unpack_from("<H", data, opt_off)
    if magic == 0x20B:
        is_64 = True
        dd_off = opt_off + 112
    elif magic == 0x10B:
        is_64 = False
        dd_off = opt_off + 96
    else:
        raise RuntimeError(f"Unsupported PE optional magic 0x{magic:x}")

    import_rva, import_size = struct.unpack_from("<II", data, dd_off + 8)
    if import_rva == 0 or import_size == 0:
        return []

    sec_off = opt_off + opt_size
    sections = []
    for idx in range(n_sections):
        s_off = sec_off + idx * 40
        v_size, v_addr, r_size, r_ptr = struct.unpack_from("<IIII", data, s_off + 8)
        sections.append((v_addr, max(v_size, r_size), r_ptr))

    def _rva_to_off(rva: int) -> int:
        for va, vsz, rptr in sections:
            if va <= rva < va + vsz:
                return rptr + (rva - va)
        raise RuntimeError(f"RVA 0x{rva:x} outside PE sections")

    def _read_cstr(off: int) -> str:
        end = data.find(b"\x00", off)
        return data[off:end].decode("ascii", errors="replace")

    symbols: List[str] = []
    desc_off = _rva_to_off(import_rva)
    while True:
        orig_first_thunk, _ts, _fwd, name_rva, first_thunk = struct.unpack_from("<IIIII", data, desc_off)
        if name_rva == 0 and first_thunk == 0:
            break
        thunk_rva = orig_first_thunk or first_thunk
        thunk_off = _rva_to_off(thunk_rva)
        step = 8 if is_64 else 4
        fmt = "<Q" if is_64 else "<I"
        ord_mask = (1 << 63) if is_64 else (1 << 31)
        while True:
            val, = struct.unpack_from(fmt, data, thunk_off)
            if val == 0:
                break
            if (val & ord_mask) == 0:
                hint_off = _rva_to_off(val & 0xFFFFFFFF)
                symbols.append(_read_cstr(hint_off + 2))
            thunk_off += step
        desc_off += 20
    return symbols


def _unix_imported_symbols(lib_path: str) -> List[str]:
    if shutil.which("nm"):
        proc = subprocess.run(["nm", "-u", lib_path], capture_output=True, text=True, check=True)
        out = []
        for line in proc.stdout.splitlines():
            parts = line.strip().split()
            if parts:
                sym = parts[-1].split("@")[0].lstrip("_")
                out.append(sym)
        return out
    if shutil.which("objdump"):
        proc = subprocess.run(["objdump", "-T", lib_path], capture_output=True, text=True, check=True)
        out = []
        for line in proc.stdout.splitlines():
            if "*UND*" in line:
                parts = line.strip().split()
                if parts:
                    out.append(parts[-1].split("@")[0].lstrip("_"))
        return out
    raise RuntimeError("Neither `nm` nor `objdump` found to inspect shared library symbols.")


def verify_zero_libm(lib_path: str) -> None:
    """Verify the compiled shared library imports zero transcendental libm symbols."""
    if not os.path.isfile(lib_path):
        raise SystemExit(f"Shared library not found: {lib_path}")
    if platform.system() == "Windows":
        raw_syms = _pe_imported_symbols(lib_path)
    else:
        raw_syms = _unix_imported_symbols(lib_path)

    bad = sorted({s for s in raw_syms if s.lstrip("_") in FORBIDDEN_LIBM_SYMBOLS})
    if bad:
        raise SystemExit(f"[FAIL] Zero-libm invariant violated in {lib_path}: forbidden imports {bad}")
    print(f"[OK] Zero-libm check passed ({len(raw_syms)} external imports inspected, 0 transcendental symbols)")


def main() -> int:
    parser = argparse.ArgumentParser(description="Build & verify Paper 3 Rust TCB shared library")
    parser.add_argument("--check-only", action="store_true", help="Skip compilation and run zero-libm symbol check")
    args = parser.parse_args()

    here = os.path.dirname(os.path.abspath(__file__))
    src = os.path.join(here, "src", "lib.rs")
    out_path = _default_lib_path()

    if not args.check_only:
        cmd = [
            "rustc",
            "--edition", "2021",
            "--crate-type", "cdylib",
            "-C", "opt-level=3",
            "-C", "target-cpu=native",
            "-o", out_path,
            src,
        ]
        print("Building:", " ".join(cmd))
        res = subprocess.run(cmd)
        if res.returncode != 0:
            return res.returncode
        print(f"Built cleanly: {out_path} ({os.path.getsize(out_path):,} bytes)")

    verify_zero_libm(out_path)
    return 0


if __name__ == "__main__":
    sys.exit(main())
