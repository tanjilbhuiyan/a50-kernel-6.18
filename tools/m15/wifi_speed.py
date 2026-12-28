#!/usr/bin/env python3
"""M15.2: raw TCP speed in both directions, the same on stock 4.14 and on 6.18. Prints no names or addresses.

  phone:   python3 -I wifi_speed.py serve 120          (ends by itself after 120 s; ports 5301 and 5302)
  laptop:  python3 -I wifi_speed.py run PHONE_IP 60    (laptop on cable, phone on Wi-Fi, same place for both kernels)
"""
import socket
import statistics
import sys
import threading
import time

PIECE = 4  # seconds per direction


def serve(seconds):
    def listen(port, handler):
        server = socket.socket()
        server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        server.bind(('', port))
        server.listen(4)
        while True:
            threading.Thread(target=handler, args=(server.accept()[0],), daemon=True).start()

    def sink(conn):
        buffer = bytearray(262144)
        while conn.recv_into(buffer):
            pass

    def source(conn):
        try:
            while True:
                conn.sendall(bytes(262144))
        except OSError:
            pass

    for port, handler in ((5301, sink), (5302, source)):
        threading.Thread(target=listen, args=(port, handler), daemon=True).start()
    time.sleep(seconds)


def measure(ip, port):
    out, buffer = bytes(131072), bytearray(262144)
    with socket.create_connection((ip, port), 5) as conn:
        conn.settimeout(8)
        start, total, marks = time.time(), 0, [0]
        while len(marks) <= PIECE:
            total += conn.recv_into(buffer) if port == 5302 else conn.send(out)
            if time.time() - start >= len(marks):
                marks.append(total)
    return [(b - a) * 8 / 1e6 for a, b in zip(marks, marks[1:])]


def run(ip, seconds):
    results, end = {5301: [], 5302: []}, time.time() + seconds
    while time.time() < end:
        for port, values in results.items():
            values += measure(ip, port)
    for port, name in ((5301, 'to phone'), (5302, 'from phone')):
        v = results[port]
        print(f'{name}: median {statistics.median(v):.0f}, mean {statistics.mean(v):.0f}, lowest {min(v):.0f}, '
              f'highest {max(v):.0f} Mbit/s ({len(v)} s)')


if sys.argv[1] == 'serve':
    serve(float(sys.argv[2]))
else:
    run(sys.argv[2], float(sys.argv[3]))
