# M13.6: set the PMIC clock 100 s ahead, read it back, set it right again. About 8 s. Leaves the clock at system time.
import fcntl, struct, time

RD, SET = 0x80247009, 0x4024700A  # RTC_RD_TIME, RTC_SET_TIME (struct rtc_time: 9 ints)


def read(f):
    v = struct.unpack("9i", fcntl.ioctl(f, RD, bytes(36)))
    import calendar
    return calendar.timegm((v[5] + 1900, v[4] + 1, v[3], v[2], v[1], v[0]))


def write(f, t):
    g = time.gmtime(t)
    fcntl.ioctl(f, SET, struct.pack("9i", g.tm_sec, g.tm_min, g.tm_hour, g.tm_mday, g.tm_mon - 1,
                                    g.tm_year - 1900, (g.tm_wday + 1) % 7, 0, 0))


with open("/dev/rtc0", "rb") as f:
    print("start: rtc-system", read(f) - int(time.time()))
    try:
        write(f, int(time.time()) + 100)
        print("after +100:", read(f) - int(time.time()))
        time.sleep(3)
        print("3 s later:", read(f) - int(time.time()))
    finally:
        now = time.time()
        time.sleep(1 - now % 1)
        write(f, int(time.time()))
    print("set right:", read(f) - int(time.time()))
    time.sleep(3)
    print("3 s later:", read(f) - int(time.time()))
