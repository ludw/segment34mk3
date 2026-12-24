"""Decode the simulator's .PRF profiler log (length-prefixed protobuf records)."""


def varint(d, i):
    v = s = 0
    while True:
        b = d[i]
        i += 1
        v |= (b & 0x7F) << s
        if not b & 0x80:
            return v, i
        s += 7


def message(d):
    i, out = 0, {}
    while i < len(d):
        k, i = varint(d, i)
        f, w = k >> 3, k & 7
        if w == 0:
            out[f], i = varint(d, i)
        elif w == 2:
            n, i = varint(d, i)
            out[f] = d[i:i + n]
            i += n
        elif w == 5:
            out[f] = int.from_bytes(d[i:i + 4], "little")
            i += 4
        else:
            raise ValueError("wire %d" % w)
    return out


def records(path):
    d, i = open(path, "rb").read(), 0
    while i < len(d):
        n, i = varint(d, i)
        yield message(d[i:i + n])
        i += n
