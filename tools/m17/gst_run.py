#!/usr/bin/env python3
"""M17.1: small gst-launch (not installed on the phone). gst_run.py 'PIPELINE' [SECONDS]
Prints the elements decodebin/playbin picked, the caps of an element named "s", processor time, and PASS (end of stream) or FAIL."""
import ctypes
import resource
import sys
import time

g = ctypes.CDLL("libgstreamer-1.0.so.0")
o = ctypes.CDLL("libgobject-2.0.so.0")
P = ctypes.c_void_p
for name, res, args in (("gst_parse_launch", P, [ctypes.c_char_p, P]), ("gst_element_get_bus", P, [P]), ("gst_element_set_state", ctypes.c_int, [P, ctypes.c_int]),
                        ("gst_bus_timed_pop_filtered", P, [P, ctypes.c_uint64, ctypes.c_int]), ("gst_bin_iterate_recurse", P, [P]),
                        ("gst_message_parse_error", None, [P, P, P]), ("gst_bin_get_by_name", P, [P, ctypes.c_char_p]),
                        ("gst_element_get_static_pad", P, [P, ctypes.c_char_p]), ("gst_pad_get_current_caps", P, [P]), ("gst_caps_to_string", ctypes.c_char_p, [P]),
                        ("gst_message_get_structure", P, [P]), ("gst_iterator_next", ctypes.c_int, [P, P]), ("gst_element_get_factory", P, [P]),
                        ("gst_object_get_name", ctypes.c_char_p, [P])):
    f = getattr(g, name)
    f.restype, f.argtypes = res, args
o.g_value_get_object.restype, o.g_value_get_object.argtypes = P, [P]
o.g_value_reset.argtypes = [P]
g.gst_init(None, None)
pipe = g.gst_parse_launch(sys.argv[1].encode(), None)
if not pipe:
    raise SystemExit("FAIL parse")
bus = g.gst_element_get_bus(pipe)
r0, t0 = resource.getrusage(resource.RUSAGE_SELF), time.monotonic()
g.gst_element_set_state(pipe, 4)
msg = g.gst_bus_timed_pop_filtered(bus, int(float(sys.argv[2] if len(sys.argv) > 2 else 15) * 1e9), 1 | 2)  # EOS, ERROR
wall, r1 = time.monotonic() - t0, resource.getrusage(resource.RUSAGE_SELF)
it, value, names = g.gst_bin_iterate_recurse(pipe), (ctypes.c_uint64 * 3)(), []
while g.gst_iterator_next(it, value) == 1:
    fac = g.gst_element_get_factory(o.g_value_get_object(value))
    if fac:
        names.append(g.gst_object_get_name(fac).decode())
    o.g_value_reset(value)
print("elements:", " ".join(sorted(set(names))))
s = g.gst_bin_get_by_name(pipe, b"s")
if s:
    caps = g.gst_pad_get_current_caps(g.gst_element_get_static_pad(s, b"sink"))
    print("caps:", g.gst_caps_to_string(caps).decode()[:200] if caps else None)
kind = ctypes.cast(msg + 64, ctypes.POINTER(ctypes.c_uint32))[0] if msg else 0
if kind == 2:
    err, dbg = P(), ctypes.c_char_p()
    g.gst_message_parse_error(msg, ctypes.byref(err), ctypes.byref(dbg))
    print("error:", ctypes.cast(err.value + 8, ctypes.POINTER(ctypes.c_char_p))[0].decode(), "|", (dbg.value or b"").decode()[:300])
print("processor time %.2f s, clock time %.2f s" % (r1.ru_utime + r1.ru_stime - r0.ru_utime - r0.ru_stime, wall))
print("PASS end of stream" if kind == 1 else "FAIL " + ("error" if kind == 2 else "no end in time"))
g.gst_element_set_state(pipe, 1)
