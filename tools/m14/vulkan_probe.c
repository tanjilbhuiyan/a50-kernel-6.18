/* SPDX-License-Identifier: GPL-2.0-only */
/* Android loader smoke test. Clear a GPU image and read every pixel back. */
#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <vulkan/vulkan.h>

#define VK_TRY(expr) do { \
	VkResult result = (expr); \
	if (result != VK_SUCCESS) { \
		fprintf(stderr, "%s: %d\n", #expr, result); \
		exit(1); \
	} \
} while (0)

static void *array(uint32_t count, size_t size)
{
	void *p = calloc(count ? count : 1, size);

	if (!p)
		exit(1);
	return p;
}

static uint32_t memory_type(VkPhysicalDevice gpu, uint32_t bits, VkMemoryPropertyFlags flags)
{
	VkPhysicalDeviceMemoryProperties props;

	vkGetPhysicalDeviceMemoryProperties(gpu, &props);
	for (uint32_t i = 0; i < props.memoryTypeCount; ++i) {
		if ((bits & (1u << i)) && (props.memoryTypes[i].propertyFlags & flags) == flags)
			return i;
	}
	fprintf(stderr, "no suitable memory type for flags %#x\n", flags);
	exit(1);
}

static void report_hal_load(void)
{
	void *vndk = dlopen("libvndksupport.so", RTLD_LOCAL | RTLD_NOW);

	if (!vndk) {
		fprintf(stderr, "libvndksupport: %s\n", dlerror());
		return;
	}
	void *(*load_sphal)(const char *, int) = dlsym(vndk, "android_load_sphal_library");
	if (!load_sphal) {
		fprintf(stderr, "android_load_sphal_library: %s\n", dlerror());
	} else {
		const char *names[] = { "vulkan.universal9610.so", "/vendor/lib64/hw/vulkan.universal9610.so" };

		for (size_t i = 0; i < sizeof(names) / sizeof(names[0]); ++i) {
			void *hal = load_sphal(names[i], RTLD_LOCAL | RTLD_NOW);
			const char *error = hal ? NULL : dlerror();

			if (hal) {
				printf("Vulkan HAL %s loaded, HMI=%s\n", names[i], dlsym(hal, "HMI") ? "yes" : "no");
				dlclose(hal);
			} else {
				fprintf(stderr, "Vulkan HAL %s: %s\n", names[i], error ? error : "no linker error");
			}
		}
	}
	dlclose(vndk);
}

static VkPhysicalDevice choose_gpu(VkInstance instance)
{
	uint32_t count = 0;
	VkPhysicalDevice gpu = VK_NULL_HANDLE;
	VkPhysicalDeviceProperties prop;

	VK_TRY(vkEnumeratePhysicalDevices(instance, &count, NULL));
	printf("physical_device_count=%u\n", count);
	VkPhysicalDevice *devices = array(count, sizeof(*devices));
	VK_TRY(vkEnumeratePhysicalDevices(instance, &count, devices));
	for (uint32_t i = 0; i < count; ++i) {
		vkGetPhysicalDeviceProperties(devices[i], &prop);
		printf("candidate=%s vendor=0x%x type=%u\n", prop.deviceName, prop.vendorID, prop.deviceType);
		if (strstr(prop.deviceName, "Mali") && prop.deviceType != VK_PHYSICAL_DEVICE_TYPE_CPU) {
			gpu = devices[i];
			break;
		}
	}
	free(devices);
	if (!gpu) {
		fprintf(stderr, "no Mali hardware from Android libvulkan\n");
		report_hal_load();
		exit(1);
	}
	printf("device=%s vendor=0x%x api=%u.%u.%u driver=0x%x\n", prop.deviceName, prop.vendorID,
	       VK_VERSION_MAJOR(prop.apiVersion), VK_VERSION_MINOR(prop.apiVersion),
	       VK_VERSION_PATCH(prop.apiVersion), prop.driverVersion);
	return gpu;
}

static uint32_t graphics_queue(VkPhysicalDevice gpu)
{
	uint32_t count = 0;
	uint32_t family = UINT32_MAX;

	vkGetPhysicalDeviceQueueFamilyProperties(gpu, &count, NULL);
	VkQueueFamilyProperties *props = array(count, sizeof(*props));
	vkGetPhysicalDeviceQueueFamilyProperties(gpu, &count, props);
	for (uint32_t i = 0; i < count; ++i) {
		if (props[i].queueCount && (props[i].queueFlags & VK_QUEUE_GRAPHICS_BIT)) {
			family = i;
			break;
		}
	}
	free(props);
	if (family == UINT32_MAX) {
		fprintf(stderr, "no graphics queue\n");
		exit(1);
	}
	return family;
}

static void print_extensions(VkPhysicalDevice gpu)
{
	uint32_t count = 0;

	VK_TRY(vkEnumerateDeviceExtensionProperties(gpu, NULL, &count, NULL));
	VkExtensionProperties *extensions = array(count, sizeof(*extensions));
	VK_TRY(vkEnumerateDeviceExtensionProperties(gpu, NULL, &count, extensions));
	for (uint32_t i = 0; i < count; ++i)
		printf("extension=%s spec=%u\n", extensions[i].extensionName, extensions[i].specVersion);
	free(extensions);
}

int main(void)
{
	const VkInstanceCreateInfo instance_info = { .sType = VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO };
	const VkImageSubresourceRange range = { VK_IMAGE_ASPECT_COLOR_BIT, 0, 1, 0, 1 };
	const VkClearColorValue color = { .float32 = { 1, 0, 1, 1 } };
	const VkBufferImageCopy region = { .imageSubresource = { VK_IMAGE_ASPECT_COLOR_BIT, 0, 0, 1 },
		.imageExtent = { 64, 64, 1 } };
	const VkImageCreateInfo image_info = {
		.sType = VK_STRUCTURE_TYPE_IMAGE_CREATE_INFO, .imageType = VK_IMAGE_TYPE_2D,
		.format = VK_FORMAT_R8G8B8A8_UNORM, .extent = { 64, 64, 1 }, .mipLevels = 1,
		.arrayLayers = 1, .samples = VK_SAMPLE_COUNT_1_BIT, .tiling = VK_IMAGE_TILING_OPTIMAL,
		.usage = VK_IMAGE_USAGE_TRANSFER_SRC_BIT | VK_IMAGE_USAGE_TRANSFER_DST_BIT,
	};
	const VkBufferCreateInfo buffer_info = {
		.sType = VK_STRUCTURE_TYPE_BUFFER_CREATE_INFO, .size = 64 * 64 * 4,
		.usage = VK_BUFFER_USAGE_TRANSFER_DST_BIT,
	};
	const VkCommandBufferBeginInfo begin = { .sType = VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO,
		.flags = VK_COMMAND_BUFFER_USAGE_ONE_TIME_SUBMIT_BIT };
	VkMemoryAllocateInfo alloc = { .sType = VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO };
	VkMemoryRequirements mem;
	VkInstance instance;
	VkDevice dev;
	VkQueue queue;
	VkImage image;
	VkBuffer buffer;
	VkDeviceMemory image_mem, buffer_mem;
	VkCommandPool pool;
	VkCommandBuffer cmd;
	VkFence fence;
	VkImageMemoryBarrier layout = {
		.sType = VK_STRUCTURE_TYPE_IMAGE_MEMORY_BARRIER, .dstAccessMask = VK_ACCESS_TRANSFER_WRITE_BIT,
		.oldLayout = VK_IMAGE_LAYOUT_UNDEFINED, .newLayout = VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL,
		.srcQueueFamilyIndex = VK_QUEUE_FAMILY_IGNORED, .dstQueueFamilyIndex = VK_QUEUE_FAMILY_IGNORED,
		.subresourceRange = range,
	};
	const VkMemoryBarrier host = { .sType = VK_STRUCTURE_TYPE_MEMORY_BARRIER,
		.srcAccessMask = VK_ACCESS_TRANSFER_WRITE_BIT, .dstAccessMask = VK_ACCESS_HOST_READ_BIT };
	const VkFenceCreateInfo fence_info = { .sType = VK_STRUCTURE_TYPE_FENCE_CREATE_INFO };
	void *mapping;

	VK_TRY(vkCreateInstance(&instance_info, NULL, &instance));
	VkPhysicalDevice gpu = choose_gpu(instance);
	print_extensions(gpu);
	uint32_t family = graphics_queue(gpu);
	const float priority = 1;
	const VkDeviceQueueCreateInfo queue_info = { .sType = VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO,
		.queueFamilyIndex = family, .queueCount = 1, .pQueuePriorities = &priority };
	const VkDeviceCreateInfo device_info = { .sType = VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO,
		.queueCreateInfoCount = 1, .pQueueCreateInfos = &queue_info };
	const VkCommandPoolCreateInfo pool_info = { .sType = VK_STRUCTURE_TYPE_COMMAND_POOL_CREATE_INFO,
		.queueFamilyIndex = family };
	VK_TRY(vkCreateDevice(gpu, &device_info, NULL, &dev));
	vkGetDeviceQueue(dev, family, 0, &queue);
	VK_TRY(vkCreateImage(dev, &image_info, NULL, &image));
	vkGetImageMemoryRequirements(dev, image, &mem);
	alloc.allocationSize = mem.size;
	alloc.memoryTypeIndex = memory_type(gpu, mem.memoryTypeBits, 0);
	VK_TRY(vkAllocateMemory(dev, &alloc, NULL, &image_mem));
	VK_TRY(vkBindImageMemory(dev, image, image_mem, 0));
	VK_TRY(vkCreateBuffer(dev, &buffer_info, NULL, &buffer));
	vkGetBufferMemoryRequirements(dev, buffer, &mem);
	alloc.allocationSize = mem.size;
	alloc.memoryTypeIndex = memory_type(gpu, mem.memoryTypeBits, VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT);
	VK_TRY(vkAllocateMemory(dev, &alloc, NULL, &buffer_mem));
	VK_TRY(vkBindBufferMemory(dev, buffer, buffer_mem, 0));
	VK_TRY(vkCreateCommandPool(dev, &pool_info, NULL, &pool));
	const VkCommandBufferAllocateInfo cmd_info = { .sType = VK_STRUCTURE_TYPE_COMMAND_BUFFER_ALLOCATE_INFO,
		.commandPool = pool, .level = VK_COMMAND_BUFFER_LEVEL_PRIMARY, .commandBufferCount = 1 };
	VK_TRY(vkAllocateCommandBuffers(dev, &cmd_info, &cmd));
	VK_TRY(vkBeginCommandBuffer(cmd, &begin));
	layout.image = image;
	vkCmdPipelineBarrier(cmd, VK_PIPELINE_STAGE_TOP_OF_PIPE_BIT, VK_PIPELINE_STAGE_TRANSFER_BIT,
			     0, 0, NULL, 0, NULL, 1, &layout);
	vkCmdClearColorImage(cmd, image, VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL, &color, 1, &range);
	layout.oldLayout = layout.newLayout;
	layout.newLayout = VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL;
	layout.srcAccessMask = VK_ACCESS_TRANSFER_WRITE_BIT;
	layout.dstAccessMask = VK_ACCESS_TRANSFER_READ_BIT;
	vkCmdPipelineBarrier(cmd, VK_PIPELINE_STAGE_TRANSFER_BIT, VK_PIPELINE_STAGE_TRANSFER_BIT,
			     0, 0, NULL, 0, NULL, 1, &layout);
	vkCmdCopyImageToBuffer(cmd, image, layout.newLayout, buffer, 1, &region);
	vkCmdPipelineBarrier(cmd, VK_PIPELINE_STAGE_TRANSFER_BIT, VK_PIPELINE_STAGE_HOST_BIT,
			     0, 1, &host, 0, NULL, 0, NULL);
	VK_TRY(vkEndCommandBuffer(cmd));
	VK_TRY(vkCreateFence(dev, &fence_info, NULL, &fence));
	const VkSubmitInfo submit = { .sType = VK_STRUCTURE_TYPE_SUBMIT_INFO,
		.commandBufferCount = 1, .pCommandBuffers = &cmd };
	VK_TRY(vkQueueSubmit(queue, 1, &submit, fence));
	VK_TRY(vkWaitForFences(dev, 1, &fence, VK_TRUE, 5000000000ULL));
	VK_TRY(vkMapMemory(dev, buffer_mem, 0, VK_WHOLE_SIZE, 0, &mapping));
	const VkMappedMemoryRange mapped = { .sType = VK_STRUCTURE_TYPE_MAPPED_MEMORY_RANGE,
		.memory = buffer_mem, .size = VK_WHOLE_SIZE };
	VK_TRY(vkInvalidateMappedMemoryRanges(dev, 1, &mapped));
	unsigned int mismatches = 0;
	const unsigned char *pixels = mapping;
	for (VkDeviceSize offset = 0; offset < buffer_info.size; offset += 4) {
		if (memcmp(pixels + offset, "\xff\x00\xff\xff", 4))
			++mismatches;
	}
	printf("readback_pixels=%llu mismatches=%u\n", (unsigned long long)buffer_info.size / 4, mismatches);
	vkUnmapMemory(dev, buffer_mem);
	vkDestroyFence(dev, fence, NULL);
	vkDestroyCommandPool(dev, pool, NULL);
	vkDestroyBuffer(dev, buffer, NULL);
	vkDestroyImage(dev, image, NULL);
	vkFreeMemory(dev, buffer_mem, NULL);
	vkFreeMemory(dev, image_mem, NULL);
	vkDestroyDevice(dev, NULL);
	vkDestroyInstance(instance, NULL);
	return mismatches ? 1 : 0;
}
