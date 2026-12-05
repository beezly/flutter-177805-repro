// For each host-visible Vulkan memory type, times a 4000x3000 P3->sRGB
// skcms conversion done (a) in place in the mapped memory, as SkJpegCodec
// does for RGBA8888 output, and (b) from a cached heap scratch row into the
// mapped memory (write-only), as a fix would do.
#include <vulkan/vulkan.h>
#include "skcms.h"  // fetched by build_and_run.sh
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <vector>

static double now_ms() {
  timespec ts; clock_gettime(CLOCK_MONOTONIC, &ts);
  return ts.tv_sec * 1e3 + ts.tv_nsec / 1e6;
}

int main(int argc, char** argv) {
  FILE* f = fopen(argv[1], "rb"); fseek(f, 0, SEEK_END); long n = ftell(f);
  fseek(f, 0, SEEK_SET); std::vector<char> icc(n); fread(icc.data(), 1, n, f); fclose(f);
  skcms_ICCProfile p3; if (!skcms_Parse(icc.data(), n, &p3)) return 1;
  const skcms_ICCProfile* srgb = skcms_sRGB_profile();

  VkApplicationInfo app{VK_STRUCTURE_TYPE_APPLICATION_INFO};
  app.apiVersion = VK_API_VERSION_1_1;
  VkInstanceCreateInfo ici{VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO};
  ici.pApplicationInfo = &app;
  VkInstance inst; if (vkCreateInstance(&ici, nullptr, &inst)) return 2;
  uint32_t pdc = 1; VkPhysicalDevice pd; vkEnumeratePhysicalDevices(inst, &pdc, &pd);
  VkPhysicalDeviceProperties props; vkGetPhysicalDeviceProperties(pd, &props);
  printf("GPU: %s\n", props.deviceName);
  float prio = 1; VkDeviceQueueCreateInfo qci{VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO};
  qci.queueCount = 1; qci.pQueuePriorities = &prio;
  VkDeviceCreateInfo dci{VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO};
  dci.queueCreateInfoCount = 1; dci.pQueueCreateInfos = &qci;
  VkDevice dev; if (vkCreateDevice(pd, &dci, nullptr, &dev)) return 3;
  VkPhysicalDeviceMemoryProperties mp; vkGetPhysicalDeviceMemoryProperties(pd, &mp);

  const int W = 4000, H = 3000; const size_t row = W * 4, total = row * H;
  std::vector<unsigned char> jpeg_rows(total);  // stands in for libjpeg output
  for (size_t i = 0; i < total; i++) jpeg_rows[i] = (unsigned char)(i * 2654435761u >> 24);
  std::vector<unsigned char> scratch(row);

  for (uint32_t t = 0; t < mp.memoryTypeCount; t++) {
    VkMemoryPropertyFlags fl = mp.memoryTypes[t].propertyFlags;
    if (!(fl & VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT)) continue;
    VkMemoryAllocateInfo mai{VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO};
    mai.allocationSize = total; mai.memoryTypeIndex = t;
    VkDeviceMemory mem; if (vkAllocateMemory(dev, &mai, nullptr, &mem)) continue;
    unsigned char* dst; vkMapMemory(dev, mem, 0, total, 0, (void**)&dst);
    printf("\nmemory type %u: %s%s%s\n", t,
           fl & VK_MEMORY_PROPERTY_HOST_COHERENT_BIT ? "HOST_COHERENT " : "",
           fl & VK_MEMORY_PROPERTY_HOST_CACHED_BIT ? "HOST_CACHED " : "NOT-CACHED ",
           fl & VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT ? "DEVICE_LOCAL" : "");
    double best[3] = {1e9, 1e9, 1e9};
    for (int r = 0; r < 3; r++) {
      // 0: no profile: decoder writes rows straight into dst.
      double s = now_ms();
      for (int y = 0; y < H; y++) memcpy(dst + y * row, &jpeg_rows[y * row], row);
      best[0] = std::min(best[0], now_ms() - s);
      // 1: today: decoder writes row into dst, skcms converts it in place.
      s = now_ms();
      for (int y = 0; y < H; y++) {
        unsigned char* d = dst + y * row;
        memcpy(d, &jpeg_rows[y * row], row);
        skcms_Transform(d, skcms_PixelFormat_RGBA_8888, skcms_AlphaFormat_Unpremul, &p3,
                        d, skcms_PixelFormat_RGBA_8888, skcms_AlphaFormat_Unpremul, srgb, W);
      }
      best[1] = std::min(best[1], now_ms() - s);
      // 2: fix: decoder writes row into heap scratch, skcms converts scratch -> dst.
      s = now_ms();
      for (int y = 0; y < H; y++) {
        memcpy(scratch.data(), &jpeg_rows[y * row], row);
        skcms_Transform(scratch.data(), skcms_PixelFormat_RGBA_8888,
                        skcms_AlphaFormat_Unpremul, &p3, dst + y * row,
                        skcms_PixelFormat_RGBA_8888, skcms_AlphaFormat_Unpremul, srgb, W);
      }
      best[2] = std::min(best[2], now_ms() - s);
    }
    printf("  no conversion (write only)        : %7.1f ms\n", best[0]);
    printf("  in-place conversion (today)       : %7.1f ms\n", best[1]);
    printf("  conversion from heap scratch row  : %7.1f ms\n", best[2]);
    vkUnmapMemory(dev, mem); vkFreeMemory(dev, mem, nullptr);
  }
  return 0;
}
