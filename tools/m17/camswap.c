// SPDX-License-Identifier: GPL-2.0
/*
 * Test helper, preloaded into Samsung's camera provider: shows one of the cameras that only
 * Samsung's own framework knows (50 = wide, 52 = depth) in place of camera 2. Used by camera_hidden.sh.
 *
 *   armv7a-linux-androideabi30-clang -shared -fPIC -Os -Wall -o camswap.so camswap.c
 */
#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define SHOWN	2

struct methods {
	int (*open)(const void *module, const char *id, void **device);
};

struct camera_module {
	uint32_t tag;
	uint16_t module_version, hal_version;
	const char *id, *name, *author;
	struct methods *methods;
	void *dso;
	uint32_t reserved[32 - 7];
	int (*number)(void);
	int (*info)(int id, void *info);
};

static int (*real_open)(const void *module, const char *id, void **device);
static int (*real_info)(int id, void *info);
static struct methods swapped;
static const char *target;

static int swap_open(const void *module, const char *id, void **device)
{
	return real_open(module, atoi(id) == SHOWN ? target : id, device);
}

static int swap_info(int id, void *info)
{
	return real_info(id == SHOWN ? atoi(target) : id, info);
}

__attribute__((constructor)) static void setup(void)
{
	void *lib = dlopen("/vendor/lib/hw/camera.exynos9610.so", RTLD_NOW);
	struct camera_module *m = lib ? dlsym(lib, "HMI") : NULL;

	target = getenv("CAMSWAP");
	if (!m || !target) {
		fprintf(stderr, "CAMSWAP not active: %s\n", lib ? "no camera number" : dlerror());
		return;
	}
	real_open = m->methods->open;
	real_info = m->info;
	swapped.open = swap_open;
	m->methods = &swapped;
	m->info = swap_info;
	fprintf(stderr, "CAMSWAP camera %d is now %s\n", SHOWN, target);
}
