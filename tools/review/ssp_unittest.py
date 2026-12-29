#!/usr/bin/env python3
"""Sensor hub packets (review M16-R1): the driver's own handle_packet() and parse_dataframe() on the host, under AddressSanitizer.

ssp_unittest.py KERNEL_TREE: valid packets must be reported, every truncated or oversized one rejected without a bad memory access,
and a valid packet must still work afterwards.
"""
from pathlib import Path
import re
import subprocess
import sys
import tempfile

D = Path(sys.argv[1]) / "drivers/sensorhub"


def func(text, name):
    m = re.search(r"^[a-z][^\n;]*\b%s\([^;{]*\)\n\{.*?^\}\n" % name, text, re.S | re.M)
    return m.group(0) if m else ""


data, comm, debug = ((D / f).read_text() for f in ("ssp_data.c", "ssp_comm.c", "ssp_debug.c"))
code = "".join([func(debug, "print_mcu_debug"), func(debug, "print_dataframe"), func(data, "get_timestamp"), func(data, "get_sensordata"),
                func(data, "show_system_info"), func(data, "handle_sensor_spec"), func(data, "frame_has"), func(data, "parse_dataframe"),
                func(comm, "handle_packet")])
defines = "\n".join(re.findall(r"^#define SSP2AP_.*$", data, re.M) + re.findall(r"^#define SSP_(?:MSG_HEADER_SIZE|CMD_SIZE).*$", comm, re.M))
SRC = r'''
#include <assert.h>
#include <errno.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
typedef uint8_t u8; typedef uint16_t u16; typedef uint32_t u32; typedef uint64_t u64; typedef int16_t s16;
#define SENSOR_TYPE_MAX 40
#define PAGE_SIZE 4096
#define SSP_LOG_MAX_BYTE 200
#define SUCCESS 0
#define ERROR -1
#define GFP_KERNEL 0
#define CMD_GETVALUE 4
#define CMD_REPORT 5
#define RESET_TYPE_HUB_NO_EVENT 1
#define SENSOR_TYPE_ACCELEROMETER 1
#define MAKE_WORD(H, L) ((((u16)(H)) << 8) & 0xff00) | ((((u16)(L))) & 0x00ff)
#define ssp_info(...) snprintf(logbuf, sizeof(logbuf), "" __VA_ARGS__)
#define ssp_infof(...) snprintf(logbuf, sizeof(logbuf), " " __VA_ARGS__)
#define ssp_errf(...) do { errors++; snprintf(logbuf, sizeof(logbuf), "" __VA_ARGS__); } while (0)
#define scnprintf snprintf
#define kfree free
#define kzalloc(n, f) calloc(1, n)
#define mutex_lock(x)
#define mutex_unlock(x)
static char logbuf[4096]; static int errors, reports, library;
struct sensor_value { union { s16 v[8]; u8 raw[64]; struct { int what, sensor; } meta_data; }; u64 timestamp; };
struct sensor_spec_t { u8 uid; char name[15]; u8 vendor; } __attribute__((packed));
struct done { int x; };
struct ssp_msg { u8 cmd, type, subcmd; u16 length; char *buffer; int res; struct done *done; int list; };
struct ssp_data { struct { int get_data_len; } info[SENSOR_TYPE_MAX]; struct sensor_value buf[SENSOR_TYPE_MAX]; u64 latest_timestamp[SENSOR_TYPE_MAX];
	int sensor_spec_size; char *sensor_spec; bool is_probe_done; struct ssp_msg *pending_list; u16 prox_thresh[2]; int ssp_wake_lock; };
#define list_empty(l) (!*(l))
#define list_del(l) (data->pending_list = NULL)
#define list_for_each_entry_safe(m, n, head, member) for (m = *(head), n = NULL; m != n; m = NULL)
#define completion_done(d) 0
#define complete(d) ((d)->x++)
static void *kmemdup(const void *s, size_t n, int f) { void *p = malloc(n); memcpy(p, s, n); return p; }
static bool is_sensorhub_working(struct ssp_data *d) { return true; }
static u64 get_current_timestamp(void) { return 1000000; }
static void report_sensor_data(struct ssp_data *d, int t, struct sensor_value *e) { reports++; }
static void report_scontext_data(struct ssp_data *d, char *b, u32 n) { u32 s = 0; for (u32 i = 0; i < n; i++) s += b[i]; library += 1 + (s & 0); }
static void report_meta_data(struct ssp_data *d, struct sensor_value *e) { reports++; }
static void reset_mcu(struct ssp_data *d, int t) { }
@DEFINES@
@CODE@
static struct ssp_data D;
/* exact-size heap copy, so that any read behind the packet is caught */
static void feed(const u8 *p, int n) { char *h = malloc(n); memcpy(h, p, n); handle_packet(&D, h, n); free(h); }
static int report(u8 *p, const u8 *frame, int n, int declared) { memset(p, 0, 13); p[0] = CMD_REPORT; p[3] = declared; p[4] = declared >> 8; memcpy(p + 13, frame, n); return 13 + n; }
int main(int argc, char **argv)
{
	u8 p[1024], f[800]; int n, i, k, len = 0, test = atoi(argv[1]);
	for (i = 0; i < SENSOR_TYPE_MAX; i++) D.info[i].get_data_len = 6;
	memset(f, 0, sizeof(f));
	/* one frame with everything: 2 accelerometer events, a library block, a meta event, a debug text, a sensor description */
	f[len++] = 0x37; f[len++] = 1; f[len++] = 2; f[len++] = 0; len += 2 * 14;
	f[len++] = 0x01; f[len++] = 5; f[len++] = 0; len += 5;
	f[len++] = 0x05; f[len++] = 1; f[len++] = 3;
	f[len++] = 0x03; f[len++] = 4; memcpy(f + len, "text", 4); len += 4;
	f[len++] = 0x41; f[len++] = 1; f[len] = 1; memcpy(f + len + 1, "name", 5); len += sizeof(struct sensor_spec_t);
#define VALID() do { reports = library = errors = 0; feed(p, report(p, f, len, len)); assert(reports == 3 && library == 1 && !errors); } while (0)
	if (test == 0) { VALID(); }
	if (test == 1) for (i = 1; i < len; i++) { feed(p, report(p, f, i, i)); VALID(); }			/* frame cut at every byte */
	if (test == 2) for (i = 0; i < len; i++) { errors = reports = 0; feed(p, report(p, f, i, len)); assert(errors && !reports); }	/* length larger than the packet */
	if (test == 3) for (i = 0; i <= 13; i++) feed(p, i);
	if (test == 4) { srand(1); for (k = 0; k < 200000; k++) { n = 1 + rand() % 120; for (i = 0; i < n; i++) f[600 + i] = rand() % 3 ? rand() : "\x37\x01\x05\x03\x41\x31\x0a\x07"[rand() % 8]; feed(p, report(p, f + 600, n, n)); } VALID(); }
	if (test == 5) { memset(f + 400, 0xff, 300); feed(p, report(p, f + 400, 300, 300)); }			/* the dump of a rejected frame */
	if (test == 6) for (k = 0; k < 2; k++) {								/* answer to a command */
		struct done d = { 0 }; struct ssp_msg m = { CMD_GETVALUE, 2, 3, 0, NULL, 0, &d, 0 }; D.pending_list = &m;
		memset(p, 0, 40); p[0] = CMD_GETVALUE; p[1] = 2; p[2] = 3; p[3] = k ? 200 : 8; p[13] = 42; feed(p, 21);
		if (!k) { assert(d.x == 1 && m.length == 8 && m.buffer[0] == 42); free(m.buffer); } else assert(!m.buffer && !d.x);
	}
	return 0;
}
'''
NAMES = ["valid frame", "frame cut at every byte", "declared length beyond the packet", "packet shorter than its header", "200000 random frames",
         "dump of a rejected frame", "answer to a command, right and too long"]
with tempfile.TemporaryDirectory() as t:
    c = Path(t) / "t.c"
    c.write_text(SRC.replace("@DEFINES@", defines).replace("@CODE@", code))
    subprocess.run(["cc", "-g", "-O1", "-w", "-funsigned-char", "-fsanitize=address", "-fno-sanitize-recover=all", "-o", f"{t}/t", str(c)], check=True)
    bad = 0
    for i, name in enumerate(NAMES):
        r = subprocess.run([f"{t}/t", str(i)], capture_output=True, text=True, errors="replace", env={"ASAN_OPTIONS": "detect_leaks=0"}, timeout=50)
        why = re.search(r"ERROR: AddressSanitizer: \S+|Assertion `[^']*'", r.stderr)
        print("PASS" if not r.returncode else "FAIL", name, "" if not r.returncode else why.group(0) if why else r.returncode)
        bad += bool(r.returncode)
sys.exit(bad and 1)
