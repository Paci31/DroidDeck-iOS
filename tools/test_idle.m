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
static int waits[2];
static VkResult per_device(VkDevice d) {
    if (d == (VkDevice)1) { waits[0]++; return VK_ERROR_DEVICE_LOST; }
    waits[1]++;
    return VK_ERROR_OUT_OF_HOST_MEMORY;
}
static int mixed_loss(void) {
    struct device *d = setup();
    d->DeviceWaitIdle = per_device;
    devices[1] = (struct device){ .device = (VkDevice)2, .driver = KOSMICKRISP,
        .DeviceWaitIdle = per_device, .DestroyDevice = end_device,
        .made = CFDictionaryCreateMutable(NULL, 0, NULL, NULL) };
    gpu_lost = 1;
    int status = vulkan_end();
    int held = !devices[0].device && devices[1].device && destroyed == 1;
    printf("loss=%d waits=%d,%d held=%d\n", status, waits[0], waits[1], held);
    // Test-only cleanup once the second device is known idle.
    gpu_lost = 0;
    if (held) {
        devices[1].DeviceWaitIdle = ready;
        assert(vulkan_end() == 0 && !devices[1].device && destroyed == 2);
    }
    destroyed = 0;
    return status != -1 || !held || waits[0] != 1 || waits[1] != 1;
}
int main(void) { @autoreleasepool {
    int unsafeLoss = mixed_loss();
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
    return unsafeLoss || timeout >= 0 || error >= 0 || unsafe || destroyed != 3;
}}
