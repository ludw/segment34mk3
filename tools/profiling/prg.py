"""Loader for the sections of a Connect IQ .prg that the interpreter needs."""
import struct
import xml.etree.ElementTree as ET

# opcode -> (name, operand format); formats use struct codes, big-endian
OPS = {}
_names = ("NOP INCSP POPV ADD SUB MUL DIV AND OR MOD SHL SHR XOR GETV PUTV INVOKE AGETV APUTV LGETV "
          "LPUTV NEWA NEWC RETURN RET NEWS GOTO EQ LT LTE GT GTE NE ISNULL ISA CANHAZPLZ JSR TS IPUSH "
          "FPUSH SPUSH BT BF FRPUSH BPUSH NPUSH INV DUP NEWD GETM LPUSH DPUSH THROW CPUSH ARGC NEWBA "
          "IPUSHZ IPUSH1 IPUSH2 IPUSH3 FPUSHZ LPUSHZ DPUSHZ BTPUSH BFPUSH APUSH BAPUSH HPUSH GETSELFV "
          "GETSELF GETMV GETLOCALV GETSV INVOKEMZ APUTVDUP ARGCINCSP ISNOTNULL LGOTO").split()
_fmt = {"INCSP": "b", "INVOKE": "B", "LGETV": "B", "LPUTV": "B", "NEWS": "i", "GOTO": "h", "JSR": "h",
        "IPUSH": "i", "FPUSH": "f", "SPUSH": "I", "BT": "h", "BF": "h", "BPUSH": "b", "DUP": "B",
        "LPUSH": "q", "DPUSH": "d", "CPUSH": "I", "ARGC": "B", "IPUSH1": "b", "IPUSH2": "h",
        "IPUSH3": "3", "APUSH": "I", "BAPUSH": "I", "HPUSH": "I", "GETSELFV": "I", "GETMV": "II",
        "GETLOCALV": "BI", "GETSV": "I", "ARGCINCSP": "BB", "LGOTO": "I"}
for i, n in enumerate(_names):
    OPS[i] = (n, _fmt.get(n, ""))

T_NULL, T_INT, T_FLOAT, T_STRING, T_OBJECT, T_ARRAY, T_METHOD, T_CLASSDEF, T_SYMBOL, T_BOOL, \
    T_MODULE, T_HASH = range(12)
T_LONG, T_DOUBLE, T_CHAR = 14, 15, 19

CLASS_MAGIC = 0xC2A55DEF


class Field:
    def __init__(self, sym, flags, typ, value):
        self.sym, self.flags, self.type, self.value = sym, flags, typ, value


class ClassDef:
    def __init__(self, offset):
        self.offset = offset
        self.extends = self.statics = self.parent_module = self.module_id = None
        self.fields = {}


class Prg:
    def __init__(self, path):
        d = open(path, "rb").read()
        o, sec = 0, {}
        while o + 8 <= len(d):
            tag, ln = struct.unpack(">II", d[o:o + 8])
            sec[tag] = d[o + 8:o + 8 + ln]
            o += 8 + ln
        self.sections = sec
        self.data = sec[0xDA7ABABE]
        self.code = {0x10000000: sec[0xC0DEBABE], 0x50000000: sec.get(0xC0DE7AB1, b"")}
        self._classes = {}
        self._decoded = {}
        self._load_debug(path + ".debug.xml")

    def class_at(self, off):
        c = self._classes.get(off)
        if c:
            return c
        data = self.data
        magic, flags = struct.unpack(">IB", data[off:off + 5])
        assert magic == CLASS_MAGIC, "no classdef at %d" % off
        p = off + 5
        c = ClassDef(off)
        for bit, attr in ((1, "extends"), (2, "statics"), (4, "parent_module"), (8, "module_id")):
            if flags & bit:
                setattr(c, attr, struct.unpack(">I", data[p:p + 4])[0])
                p += 4
        app_types, n = struct.unpack(">HH", data[p:p + 4])
        p += 4
        for _ in range(n):
            w, typ, val = struct.unpack(">IBI", data[p:p + 9])
            p += 9
            c.fields[w >> 8] = Field(w >> 8, (w >> 4) & 0xF, typ, val)
        self._classes[off] = c
        return c

    def string_at(self, off):
        # string records in the data section: type byte, u16 length, utf-8, NUL
        data = self.data
        ln = struct.unpack(">H", data[off + 1:off + 3])[0]
        return data[off + 3:off + 3 + ln].decode("utf-8")

    def decode(self, pc):
        """Return (opname, args, next_pc) for the instruction at pc."""
        r = self._decoded.get(pc)
        if r:
            return r
        base = pc & 0xF0000000
        code, i = self.code[base], pc & 0x0FFFFFFF
        name, fmt = OPS[code[i]]
        i += 1
        args = []
        for f in fmt:
            if f == "3":
                v = int.from_bytes(code[i:i + 3], "big", signed=True)
                i += 3
            else:
                sz = struct.calcsize(">" + f)
                v = struct.unpack(">" + f, code[i:i + sz])[0]
                i += sz
            args.append(v)
        r = (name, args, base + i)
        self._decoded[pc] = r
        return r

    def _load_debug(self, path):
        root = ET.parse(path).getroot()
        self.symbols = {}
        for e in root.find("symbolTable"):
            self.symbols[int(e.get("id"))] = e.get("symbol")
        self.sym_ids = {v: k for k, v in self.symbols.items()}
        self.pc_info = []
        for e in root.find("pcToLineNum"):
            self.pc_info.append((int(e.get("pc")), e.get("parent"), e.get("symbol"),
                                 e.get("filename").rsplit("/", 1)[-1], int(e.get("lineNum"))))
        self.pc_info.sort()
        self.data_entries = {}
        for e in root.iter("dataEntry"):
            self.data_entries[e.get("label")] = int(e.get("offset"))

    def locate(self, pc):
        import bisect
        if not hasattr(self, "_pcs"):
            self._pcs = [p[0] for p in self.pc_info]
        i = bisect.bisect_right(self._pcs, pc) - 1
        return self.pc_info[i] if i >= 0 else (0, "?", "?", "?", 0)

    def name(self, sym):
        return self.symbols.get(sym, "sym%x" % sym)
