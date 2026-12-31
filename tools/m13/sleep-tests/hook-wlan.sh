echo 0x20000 > /sys/module/exynos9610_sleep/parameters/extra_wake_mask && echo "hook: extra_wake_mask $(cat /sys/module/exynos9610_sleep/parameters/extra_wake_mask)"
