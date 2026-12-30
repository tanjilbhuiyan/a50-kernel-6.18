echo 0x0650,0xffe27bf3 > /sys/module/exynos9610_sleep/parameters/poke && echo "hook: poke $(cat /sys/module/exynos9610_sleep/parameters/poke)"
