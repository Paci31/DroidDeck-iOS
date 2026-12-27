// SPDX-License-Identifier: GPL-3.0-only
#import "../wine/Vulkan.m"
#include <stdatomic.h>
int gpu_lost;
PFN_vkVoidFunction vkGetInstanceProcAddr(VkInstance instance, const char *name) { return NULL; }
static int destroyed;
static void end_device(VkDevice d, const VkAllocationCallbacks *a) { destroyed++; }
static struct device *setup(void) {
    struct device *d = devices;
    *d = (struct device){ .device = (VkDevice)1, .made = CFDictionaryCreateMutable(NULL, 0, NULL, NULL),
                          .DestroyDevice = end_device };
    return d;
}
static dispatch_semaphore_t resume, done;
static VkResult blocked(VkDevice d) {
    dispatch_semaphore_wait(resume, DISPATCH_TIME_FOREVER);
    dispatch_semaphore_signal(done);
    return VK_SUCCESS;
}
static VkResult failed(VkDevice d) { return VK_ERROR_OUT_OF_HOST_MEMORY; }
static VkResult lost(VkDevice d) { return VK_ERROR_DEVICE_LOST; }
static VkResult ready(VkDevice d) { return VK_SUCCESS; }
int main(void) { @autoreleasepool {
    resume = dispatch_semaphore_create(0);
    done = dispatch_semaphore_create(0);
    struct device *d = setup();
    d->DeviceWaitIdle = blocked;
    int timeout = vulkan_end();
    dispatch_semaphore_signal(resume);
    if (dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC))) return 2;
    d->DeviceWaitIdle = failed;
    int error = vulkan_end(), unsafe = destroyed;
    if (d->device) { d->DeviceWaitIdle = ready; if (vulkan_end() != 0) return 3; }
    setup()->DeviceWaitIdle = ready;
    if (vulkan_end() != 0) return 3;
    setup()->DeviceWaitIdle = lost;
    if (vulkan_end() != 0) return 4;
    printf("timeout=%d error=%d unsafeDrop=%d total=%d\n", timeout,error,unsafe,destroyed);
    return timeout >= 0 || error >= 0 || unsafe || destroyed != 3;
}}
