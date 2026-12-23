"""Small interpreter for Connect IQ bytecode that counts executed instructions.

It runs the real compiled .prg against Python stand-ins for the Toybox API (toybox.py).
Counted per function: bytecode instructions. Counted globally: calls into the API.
"""
import math
import struct
from collections import Counter

import prg as P_


class Sym:
    __slots__ = ("id",)

    def __init__(self, i):
        self.id = i

    def __hash__(self):
        return hash((Sym, self.id))

    def __eq__(self, o):
        return type(o) is Sym and o.id == self.id

    def __repr__(self):
        return ":%d" % self.id


class Char(str):
    pass


class Long(int):
    pass


class Double(float):
    pass


class CIQError(Exception):
    def __init__(self, value):
        Exception.__init__(self, repr(value))
        self.value = value


class Method:
    """A bytecode method: its address, name and the object it was read from."""
    __slots__ = ("pc", "name")

    def __init__(self, pc, name):
        self.pc, self.name = pc, name


class Native:
    __slots__ = ("fn", "name")

    def __init__(self, fn, name):
        self.fn, self.name = fn, name


class Obj:
    """Instance, class or module of the app."""

    def __init__(self, vm, cdef, name, kind="object"):
        self.vm, self.cdef, self.name, self.kind = vm, cdef, name, kind
        self.fields = {}
        self.api_super = None


class Host:
    """Base for mocked API objects and modules. Members are Python attributes."""
    ciq_name = "Host"

    def get(self, name):
        if hasattr(self, "n_" + name):
            return Native(getattr(self, "n_" + name), self.ciq_name + "." + name)
        if hasattr(self, name):
            return getattr(self, name)
        raise KeyError("%s has no %s" % (self.ciq_name, name))

    def has(self, name):
        return hasattr(self, "n_" + name) or hasattr(self, name)


def wrap32(v):
    v &= 0xFFFFFFFF
    return v - 0x100000000 if v & 0x80000000 else v


class VM:
    def __init__(self, path, api_db, toybox):
        self.prg = P_.Prg(path)
        self.api_names = {}
        for line in open(api_db):
            parts = line.split()
            if len(parts) == 2:
                self.api_names[int(parts[1])] = parts[0]
        self.toybox = toybox
        toybox.vm = self
        self.instr = Counter()     # function -> instructions executed
        self.api = Counter()       # api call -> times
        self.opcount = Counter()
        self.seen = None
        self.depth = 0
        self.modules = {}
        self.class_objs = {}
        self.globals = self._make_module(self.prg.data_entries["globals"], "globals")

    def start(self):
        """Run the static initialiser, which fills in resource ids and module variables."""
        f = self.globals.cdef.fields.get(8388632)
        if f is not None:
            self.invoke(Method(f.value, "<init>"), [self.globals])
        self.toybox.bind_resources()

    # ---- names ----
    def sym_name(self, sym):
        if sym in self.prg.symbols:
            return self.prg.symbols[sym]
        return self.api_names.get(sym, "sym%x" % sym)

    def app_module(self, sym):
        if not hasattr(self, "_by_module_id"):
            self._by_module_id = {}
            for label, off in self.prg.data_entries.items():
                cdef = self.prg.class_at(off)
                if cdef.module_id is not None:
                    self._by_module_id.setdefault(cdef.module_id, (off, label))
        if sym in self._by_module_id:
            return self._make_module(*self._by_module_id[sym])
        return self.member(self.globals, sym)[0]

    # ---- objects ----
    def _default(self, f):
        t, v = f.type, f.value
        if t == P_.T_NULL:
            return None
        if t == P_.T_INT:
            return wrap32(v)
        if t == P_.T_FLOAT:
            return struct.unpack(">f", struct.pack(">I", v))[0]
        if t == P_.T_STRING:
            return self.prg.string_at(v)
        if t == P_.T_BOOL:
            return bool(v)
        if t == P_.T_SYMBOL:
            return Sym(v)
        if t == P_.T_CHAR:
            return Char(chr(v))
        if t in (P_.T_ARRAY, P_.T_HASH):
            return self.constant(v)
        raise NotImplementedError("default of type %d" % t)

    def _load_fields(self, obj, cdef):
        for sym, f in cdef.fields.items():
            if f.type == P_.T_METHOD:
                continue
            if f.type == P_.T_CLASSDEF and f.value >= 0x40000000:  # class imported from the API
                obj.fields[sym] = self.toybox.toplevel(self.sym_name(sym))
            elif f.type == P_.T_CLASSDEF:
                obj.fields[sym] = ("classref", f.value, self.sym_name(sym))
            elif f.type == P_.T_MODULE and self.toybox.toplevel(self.sym_name(sym)) is not None:
                obj.fields[sym] = self.toybox.toplevel(self.sym_name(sym))
            elif f.type == P_.T_MODULE:
                label = "%s/%s" % (obj.name, self.sym_name(sym))
                obj.fields[sym] = ("moduleref", self.prg.data_entries.get(label, f.value), label)
            else:
                obj.fields[sym] = self._default(f)

    def _make_module(self, off, name):
        if off in self.modules:
            return self.modules[off]
        cdef = self.prg.class_at(off)
        m = Obj(self, cdef, name, "module")
        self.modules[off] = m
        self._load_fields(m, cdef)
        return m

    def class_obj(self, off, name):
        c = self.class_objs.get(off)
        if not c:
            if off + 5 > len(self.prg.data):
                raise KeyError("class %s at bad offset %d" % (name, off))
            cdef = self.prg.class_at(off)
            c = Obj(self, cdef, name, "class")
            self.class_objs[off] = c
            self._load_fields(c, cdef)
        return c

    def new_object(self, clsref):
        cdef = clsref.cdef
        o = Obj(self, cdef, clsref.name)
        self._load_fields(o, cdef)
        o.classref = clsref
        f = cdef.fields.get(self.prg.sym_ids.get("<init>", -1))
        init_sym = 8388632
        f = cdef.fields.get(init_sym) or f
        if f and f.type == P_.T_METHOD:
            self.invoke(Method(f.value, "<init>"), [o])
        return o

    # ---- member lookup ----
    def member(self, target, sym):
        """Return (value, this) for target.sym."""
        if isinstance(target, Obj):
            r = self._lookup(target, sym)
            if r is not None:
                return r
            name = self.sym_name(sym)
            if target.api_super is None and target.cdef.extends is not None:
                target.api_super = self.toybox.superclass_of(target)
            if target.api_super is not None and target.api_super.has(name):
                return target.api_super.get(name), target.api_super
            if target.kind != "module" or target is not self.globals:
                return self.member(self.globals, sym)
            top = self.toybox.toplevel(name)
            if top is not None:
                return top, target
            raise KeyError("no member %s on %s" % (name, target.name))
        name = self.sym_name(sym)
        if name.startswith("Toybox_"):
            name = name[7:]
        if isinstance(target, Host):
            return target.get(name), target
        return self.toybox.builtin(target, name), target

    def _lookup(self, obj, sym):
        if sym in obj.fields:
            v = obj.fields[sym]
            if type(v) is tuple:
                if v[0] == "classref":
                    v = self.class_obj(v[1], v[2])
                else:
                    v = self._make_module(v[1], v[2])
                obj.fields[sym] = v
            return v, obj
        f = obj.cdef.fields.get(sym)
        if f is not None and f.type == P_.T_METHOD:
            return Method(f.value, self.sym_name(sym)), obj
        if obj.cdef.statics is not None:
            off = self.prg.data_entries["globals/%s/<statics>" % obj.name]
            return self._lookup(self._make_module(off, obj.name + "/<statics>"), sym)
        return None

    def has(self, target, sym):
        name = self.sym_name(sym)
        if isinstance(target, Obj):
            return self._lookup(target, sym) is not None
        if isinstance(target, Host):
            return target.has(name)
        return False

    # ---- constants in the data section ----
    def constant(self, off):
        d = self.prg.data
        assert d[off] in (0x03,), "constant kind %d at %d" % (d[off], off)
        p = off + 5
        strings = b""
        magic = struct.unpack(">I", d[p:p + 4])[0]
        if magic == 0xABCDABCD:
            ln = struct.unpack(">I", d[p + 4:p + 8])[0]
            strings = d[p + 8:p + 8 + ln]
            p += 8 + ln
            magic = struct.unpack(">I", d[p:p + 4])[0]
        assert magic == 0xDA7ADA7A, hex(magic)
        p += 8

        queue = []

        def value():
            nonlocal p
            t = d[p]
            p += 1
            if t == 0:
                return None
            if t in (1, 2, 3, 8):
                raw = d[p:p + 4]
                p += 4
                if t == 1:
                    return struct.unpack(">i", raw)[0]
                if t == 2:
                    return struct.unpack(">f", raw)[0]
                if t == 8:
                    return Sym(struct.unpack(">I", raw)[0])
                so = struct.unpack(">I", raw)[0]
                n = struct.unpack(">H", strings[so:so + 2])[0]
                return strings[so + 2:so + 2 + n].rstrip(b"\0").decode()
            if t == 9:
                v = bool(d[p])
                p += 1
                return v
            if t in (5, 11):
                n = struct.unpack(">I", d[p:p + 4])[0]
                p += 4
                c = [] if t == 5 else {}
                queue.append((c, n, t))
                return c
            raise NotImplementedError("constant value type %d" % t)

        root = value()
        while queue:
            c, n, t = queue.pop(0)
            for _ in range(n):
                if t == 5:
                    c.append(value())
                else:
                    k = value()
                    c[k] = value()
        return root

    # ---- execution ----
    def invoke(self, fn, args):
        if type(fn) is Native:
            self.api[fn.name] += 1
            return fn.fn(*args[1:])
        if type(fn) is not Method:
            raise TypeError("cannot invoke %r" % (fn,))
        return self.run(fn, args)

    def call(self, obj, name, *args):
        fn, this = self.member(obj, self.prg.sym_ids[name])
        return self.invoke(fn, [this] + list(args))

    def run(self, fn, args):
        prg = self.prg
        decode = prg.decode
        pc = fn.pc
        loc = prg.locate(pc)
        fname = "%s.%s" % (loc[1].rsplit("/", 1)[-1], loc[2])
        local = list(args)
        st = []
        this = None
        n = 0
        ops = self.opcount
        self.depth += 1
        if self.depth > 60:
            raise RecursionError(fname)
        try:
            while True:
                name, a, nx = decode(pc)
                if self.seen is not None:
                    self.seen.add(pc)
                n += 1
                ops[name] += 1
                try:
                    if name == "LGETV":
                        st.append(local[a[0]])
                    elif name == "LPUTV":
                        local[a[0]] = st.pop()
                    elif name == "GETSELFV":
                        v, this = self.member(local[0], a[0])
                        st.append(v)
                    elif name == "GETSV":
                        v, this = self.member(st.pop(), a[0])
                        st.append(v)
                    elif name == "GETLOCALV":
                        v, this = self.member(local[a[0]], a[1])
                        st.append(v)
                    elif name == "GETMV":
                        mod = self.api_names.get(a[0])
                        target = self.toybox.module(mod) if mod else None
                        if target is None:
                            target = self.app_module(a[0])
                        v, this = self.member(target, a[1])
                        st.append(v)
                    elif name == "GETM":
                        sym = st.pop()
                        i = sym.id if type(sym) is Sym else sym
                        mod = self.api_names.get(i)
                        target = self.toybox.module(mod) if mod else None
                        st.append(target if target is not None else self.app_module(i))
                    elif name == "GETV":
                        key = st.pop()
                        v, this = self.member(st.pop(), key.id)
                        st.append(v)
                    elif name == "PUTV":
                        v = st.pop()
                        key = st.pop()
                        target = st.pop()
                        self.put(target, key.id, v)
                    elif name == "FRPUSH":
                        st.append(this)
                    elif name == "INVOKE":
                        cnt = a[0]
                        argv = st[-cnt:]
                        del st[-cnt:]
                        f = st.pop()
                        st.append(self.invoke(f, argv))
                    elif name == "INVOKEMZ":
                        f = st.pop()
                        st.append(self.invoke(f, [this]))
                    elif name == "RETURN":
                        return st.pop() if st else None
                    elif name == "ARGCINCSP":
                        assert len(local) == a[0], (fname, len(local), a)
                        local.extend([None] * a[1])
                    elif name == "ARGC":
                        assert len(local) == a[0], (fname, len(local), a)
                    elif name == "INCSP":
                        local.extend([None] * a[0])
                    elif name == "POPV":
                        st.pop()
                    elif name in ("IPUSH", "IPUSH1", "IPUSH2", "IPUSH3", "FPUSH"):
                        st.append(a[0])
                    elif name == "IPUSHZ":
                        st.append(0)
                    elif name == "FPUSHZ":
                        st.append(0.0)
                    elif name == "LPUSH":
                        st.append(Long(a[0]))
                    elif name == "LPUSHZ":
                        st.append(Long(0))
                    elif name == "DPUSH":
                        st.append(Double(a[0]))
                    elif name == "DPUSHZ":
                        st.append(Double(0.0))
                    elif name == "CPUSH":
                        st.append(Char(chr(a[0])))
                    elif name == "SPUSH":
                        st.append(Sym(a[0]))
                    elif name == "NPUSH":
                        st.append(None)
                    elif name == "BTPUSH":
                        st.append(True)
                    elif name == "BFPUSH":
                        st.append(False)
                    elif name == "NEWS":
                        st.append(prg.string_at(a[0]))
                    elif name in ("APUSH", "HPUSH", "BAPUSH"):
                        st.append(self.constant(a[0]))
                    elif name == "GETSELF":
                        st.append(local[0])
                    elif name == "DUP":
                        st.append(st[-1 - a[0]])
                    elif name == "BT":
                        if truthy(st.pop()):
                            nx += a[0]
                    elif name == "BF":
                        if not truthy(st.pop()):
                            nx += a[0]
                    elif name == "GOTO":
                        nx += a[0]
                    elif name == "LGOTO":
                        nx = a[0]
                    elif name == "EQ":
                        b = st.pop()
                        st.append(equals(st.pop(), b))
                    elif name == "NE":
                        b = st.pop()
                        st.append(not equals(st.pop(), b))
                    elif name in ("LT", "LTE", "GT", "GTE"):
                        b = st.pop()
                        x = st.pop()
                        if x is None or b is None:
                            raise CIQError("compare null")
                        st.append(x < b if name == "LT" else x <= b if name == "LTE"
                                  else x > b if name == "GT" else x >= b)
                    elif name in ("ADD", "SUB", "MUL", "DIV", "MOD", "AND", "OR", "XOR", "SHL", "SHR"):
                        b = st.pop()
                        st.append(arith(name, st.pop(), b))
                    elif name == "INV":
                        v = st.pop()
                        st.append((not v) if type(v) is bool else ~v)
                    elif name == "ISNULL":
                        st.append(st.pop() is None)
                    elif name == "ISNOTNULL":
                        st.append(st.pop() is not None)
                    elif name == "AGETV":
                        k = st.pop()
                        c = st.pop()
                        if isinstance(c, dict):
                            st.append(c.get(k))
                        else:
                            st.append(c[k])
                    elif name in ("APUTV", "APUTVDUP"):
                        v = st.pop()
                        k = st.pop()
                        c = st.pop() if name == "APUTV" else st[-1]
                        c[k] = v
                    elif name == "NEWA":
                        st.append([None] * st.pop())
                    elif name == "NEWD":
                        st.pop()
                        st.append({})
                    elif name == "NEWBA":
                        st.append(bytearray(st.pop()))
                    elif name == "NEWC":
                        cls = st.pop()
                        st.append(self.new_object(cls) if isinstance(cls, Obj) else cls.new())
                    elif name == "CANHAZPLZ":
                        sym = st.pop()
                        st.append(self.has(st.pop(), sym.id))
                    elif name == "ISA":
                        cls = st.pop()
                        v = st.pop()
                        st.append(self.toybox.isa(v, cls))
                    elif name == "NOP":
                        pass
                    elif name == "THROW":
                        raise CIQError(st.pop())
                    else:
                        raise NotImplementedError("opcode " + name)
                except (CIQError, NotImplementedError, KeyError, TypeError, AssertionError,
                        AttributeError, IndexError, ZeroDivisionError) as e:
                    if not getattr(e, "_where", None):
                        e._where = "%s line %d pc %x %s %r" % (fname, prg.locate(pc)[4], pc, name, a)
                    raise
                pc = nx
        finally:
            self.depth -= 1
            self.instr[fname] += n

    def put(self, target, sym, value):
        if isinstance(target, Obj):
            o = target
            while o is not None:
                if sym in o.fields or o is self.globals:
                    o.fields[sym] = value
                    return
                o = self.globals
        elif isinstance(target, Host):
            setattr(target, self.sym_name(sym), value)
        else:
            raise TypeError("cannot set %s on %r" % (self.sym_name(sym), target))


def truthy(v):
    return v is not None and v is not False and not (type(v) is int and v == 0)


def equals(a, b):
    if a is None or b is None:
        return a is b
    if type(a) is bool or type(b) is bool:
        return type(a) is type(b) and a == b
    if isinstance(a, (int, float)) and isinstance(b, (int, float)):
        return a == b
    if isinstance(a, str) and isinstance(b, str):
        return a == b
    if type(a) is Sym and type(b) is Sym:
        return a.id == b.id
    return a is b


def arith(op, a, b):
    if op == "ADD" and (isinstance(a, str) or isinstance(b, str)):
        return to_str(a) + to_str(b)
    if type(a) is bool and type(b) is bool:
        return {"AND": a and b, "OR": a or b, "XOR": a != b}[op]
    if a is None or b is None:
        raise CIQError("arithmetic on null")
    flt = isinstance(a, float) or isinstance(b, float)
    if op == "ADD":
        r = a + b
    elif op == "SUB":
        r = a - b
    elif op == "MUL":
        r = a * b
    elif op == "DIV":
        if flt:
            r = a / b
        else:
            if b == 0:
                raise CIQError("divide by zero")
            q = abs(a) // abs(b)
            r = q if (a >= 0) == (b >= 0) else -q
    elif op == "MOD":
        r = math.fmod(a, b) if flt else int(math.fmod(a, b))
    elif op == "AND":
        r = a & b
    elif op == "OR":
        r = a | b
    elif op == "XOR":
        r = a ^ b
    elif op == "SHL":
        r = a << b
    elif op == "SHR":
        r = a >> b
    if flt:
        if isinstance(a, Double) or isinstance(b, Double):
            return Double(r)
        return float(r)
    if isinstance(a, Long) or isinstance(b, Long):
        return Long(r)
    return wrap32(r)


def to_str(v):
    if v is None:
        return "null"
    if type(v) is bool:
        return "true" if v else "false"
    if isinstance(v, float):
        return "%f" % v
    return str(v)
