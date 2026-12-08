#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/usb/IOUSBLib.h>
#include <IOKit/IOCFPlugIn.h>
#include <iostream>
static bool resetUSBDevice(uint16_t vendorId, uint16_t productId)
{
    CFMutableDictionaryRef matchDict = IOServiceMatching(kIOUSBDeviceClassName);
    if (!matchDict) return false;

    CFNumberRef vidRef = CFNumberCreate(kCFAllocatorDefault, kCFNumberSInt16Type, &vendorId);
    CFNumberRef pidRef = CFNumberCreate(kCFAllocatorDefault, kCFNumberSInt16Type, &productId);
    CFDictionarySetValue(matchDict, CFSTR(kUSBVendorID), vidRef);
    CFDictionarySetValue(matchDict, CFSTR(kUSBProductID), pidRef);
    CFRelease(vidRef);
    CFRelease(pidRef);

    io_iterator_t iterator = 0;
    kern_return_t kr = IOServiceGetMatchingServices(kIOMainPortDefault, matchDict, &iterator);
    if (kr != KERN_SUCCESS) return false;

    bool resetOk = false;
    io_service_t usbDevice;
    while ((usbDevice = IOIteratorNext(iterator)) != 0) {
        IOCFPlugInInterface** plugIn = nullptr;
        SInt32 score = 0;
        kr = IOCreatePlugInInterfaceForService(usbDevice, kIOUSBDeviceUserClientTypeID,
                                                kIOCFPlugInInterfaceID, &plugIn, &score);
        IOObjectRelease(usbDevice);
        if (kr != KERN_SUCCESS || !plugIn) continue;

        IOUSBDeviceInterface** dev = nullptr;
        (*plugIn)->QueryInterface(plugIn,
            CFUUIDGetUUIDBytes(kIOUSBDeviceInterfaceID),
            (LPVOID*)&dev);
        (*plugIn)->Release(plugIn);
        if (!dev) continue;

        kr = (*dev)->USBDeviceOpen(dev);
        if (kr == KERN_SUCCESS) {
            kr = (*dev)->USBDeviceReEnumerate(dev, 0);
            (*dev)->USBDeviceClose(dev);
        }
        (*dev)->Release(dev);

        if (kr == KERN_SUCCESS) {
            std::cout << "  USB device reset successful.\n";
            resetOk = true;
        } else {
            std::cout << "  USB device reset returned: " << kr << "\n";
        }
    }
    IOObjectRelease(iterator);
    return resetOk;
}

int main(){return resetUSBDevice(0x054c,0x0e10)?0:1;}