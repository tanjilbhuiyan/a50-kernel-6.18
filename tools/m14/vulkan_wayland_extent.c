/* SPDX-License-Identifier: GPL-2.0-only */
/* Process-local diagnostic for the 1x1 libhybris Wayland Vulkan window. */

struct wl_surface;
struct wl_egl_window;

/* The ARM64 test build links against the running program's libc. */
extern void *dlopen(const char *filename, int flags);
extern void *dlsym(void *handle, const char *symbol);

#define RTLD_NOW 2

struct wl_egl_window *wl_egl_window_create(struct wl_surface *surface,
					   int width, int height)
{
	struct wl_egl_window *(*create)(struct wl_surface *, int, int);
	void *wayland_egl = dlopen("libwayland-egl.so.1", RTLD_NOW);

	if (!wayland_egl)
		return 0;
	create = (void *)dlsym(wayland_egl, "wl_egl_window_create");
	if (!create)
		return 0;
	if (width == 1 && height == 1) {
		width = 320;
		height = 240;
	}
	return create(surface, width, height);
}
