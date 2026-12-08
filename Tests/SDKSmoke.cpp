// Exercises the shipped plug-in layout without opening or writing to a camera.
#include "CameraRemote_SDK.h"
#include <CoreFoundation/CoreFoundation.h>
#include <mach-o/dyld.h>
#include <chrono>
#include <future>
#include <cstdio>
#include <string>

int main() {
    auto task=std::async(std::launch::async, [] {
        if (!SCRSDK::Init()) return 1;
        SCRSDK::ICrCameraObjectInfo* camera=nullptr;
        CrInt8u serial[]="000000000";
        auto status=SCRSDK::CreateCameraObjectInfoUSBConnection(&camera,SCRSDK::CrCameraDeviceModel_ILME_FX30,serial);
        if (camera) camera->Release();
        bool usb=false;
        for (unsigned i=0; i<_dyld_image_count(); ++i) {
            std::string path(_dyld_get_image_name(i));
            if (path.find("/Contents/Frameworks/CrAdapter/libCr_PTP_USB.dylib")!=std::string::npos) usb=true;
        }
        SCRSDK::Release();
        std::printf("USB adapter loaded: %d (USB target status 0x%x)\n",usb,status);
        return usb && !status ? 0 : 1;
    });
    while (task.wait_for(std::chrono::milliseconds(2))!=std::future_status::ready)
        CFRunLoopRunInMode(kCFRunLoopDefaultMode,0.04,true);
    return task.get();
}
