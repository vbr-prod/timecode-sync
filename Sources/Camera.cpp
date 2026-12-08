#include "CameraRemote_SDK.h"
#include "CrDeviceProperty.h"
#include "IDeviceCallback.h"
#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitLib.h>
#include <atomic>
#include <chrono>
#include <cstdio>
#include <ctime>
#include <future>
#include <stdexcept>
#include <string>
#include <thread>

using namespace SCRSDK;
using namespace std::chrono_literals;

// Limit discovery to the requested USB product before starting Sony's SDK.
static unsigned usbCameras() {
    auto match = IOServiceMatching("IOUSBHostDevice");
    if (!match) throw std::runtime_error("Accès USB indisponible.");
    int vendor = 0x054c, product = 0x0e10;
    auto vid = CFNumberCreate(nullptr,kCFNumberIntType,&vendor);
    auto pid = CFNumberCreate(nullptr,kCFNumberIntType,&product);
    CFDictionarySetValue(match,CFSTR("idVendor"),vid);
    CFDictionarySetValue(match,CFSTR("idProduct"),pid);
    CFRelease(vid);
    CFRelease(pid);
    io_iterator_t iter = 0;
    if (IOServiceGetMatchingServices(kIOMainPortDefault,match,&iter) != KERN_SUCCESS)
        throw std::runtime_error("Impossible de lire les périphériques USB.");
    unsigned count = 0;
    while (auto device = IOIteratorNext(iter)) { ++count; IOObjectRelease(device); }
    IOObjectRelease(iter);
    return count;
}

struct ConnectionBusy : std::runtime_error { using std::runtime_error::runtime_error; };

struct Events : IDeviceCallback {
    std::atomic<bool> connected{false}, disconnected{false}, failed{false};
    void OnConnected(DeviceConnectionVersioin) override { connected = true; }
    void OnDisconnected(CrInt32u) override { disconnected = true; }
    void OnError(CrInt32u) override { failed = true; }
};

struct Session {
    Events events;
    ICrEnumCameraObjectInfo* cameras = nullptr;
    CrDeviceHandle handle = 0;
    Session() {
        if (!Init()) throw std::runtime_error("Le module Sony n’a pas pu démarrer.");
    }
    ~Session() {
        if (handle) {
            Disconnect(handle);
            for (int i=0; i<100 && !events.disconnected; ++i) std::this_thread::sleep_for(20ms);
            ReleaseDevice(handle);
        }
        if (cameras) cameras->Release();
        Release();
    }
    void connect() {
        if (EnumCameraObjects(&cameras,3) || !cameras)
            throw ConnectionBusy("FX30 indisponible. Fermez les applications photo, rebranchez en Pdv à distance et réessayez.");
        const ICrCameraObjectInfo* camera = nullptr;
        for (CrInt32u i=0; i<cameras->GetCount(); ++i) {
            auto info = cameras->GetCameraObjectInfo(i);
            if (info && info->GetUsbPid()==0x0e10 && info->GetConnectionTypeName() &&
                std::string(info->GetConnectionTypeName())=="USB") {
                if (camera) throw std::runtime_error("Branchez une seule FX30 à la fois.");
                camera=info;
            }
        }
        if (!camera || Connect(const_cast<ICrCameraObjectInfo*>(camera),&events,&handle,CrSdkControlMode_Remote,CrReconnecting_OFF))
            throw ConnectionBusy("Connexion impossible. Fermez Imaging Edge ou Transfert d’images, puis rebranchez la FX30.");
        for (int i=0; i<160 && !events.connected && !events.failed && !events.disconnected; ++i)
            std::this_thread::sleep_for(50ms);
        if (!events.connected || events.failed || events.disconnected)
            throw ConnectionBusy("La FX30 ne répond pas. Vérifiez le mode USB et quittez les menus.");
        std::this_thread::sleep_for(800ms);
    }
    CrDeviceProperty read(CrInt32u code) {
        CrDeviceProperty* properties=nullptr;
        CrInt32 n=0;
        auto err=GetSelectDeviceProperties(handle,1,&code,&properties,&n);
        CrDeviceProperty value;
        bool valid=!err && properties && n==1 && properties->GetCode()==code;
        if (valid) value=*properties;
        if (properties) ReleaseDeviceProperties(handle,properties);
        if (!valid) throw std::runtime_error("Lecture impossible. Vérifiez le câble et revenez à l’écran de prise de vue.");
        return value;
    }
};

static std::string syncCamera() {
    unsigned count=usbCameras();
    if (!count) throw std::runtime_error("Branchez la FX30 avec un câble USB de données et sélectionnez Pdv à distance.");
    if (count>1) throw std::runtime_error("Branchez une seule FX30 à la fois.");
    Session session;
    session.connect();
    if (session.read(CrDeviceProperty_TimeCodeMake).GetCurrentValue()!=CrTimeCodeMake_Preset ||
        session.read(CrDeviceProperty_TimeCodeRun).GetCurrentValue()!=CrTimeCodeRun_FreeRun)
        throw std::runtime_error("Dans Prise de vue → TC/UB, choisissez Preset et Free Run, puis réessayez.");
    auto preset=session.read(CrDeviceProperty_TimeCodePreset);
    if (!preset.IsSetEnableCurrentValue())
        throw std::runtime_error("Le TC est verrouillé. Arrêtez l’enregistrement et revenez à l’écran de prise de vue.");
    using namespace std::chrono;
    auto target=floor<seconds>(system_clock::now())+2s;
    auto stamp=system_clock::to_time_t(target);
    std::tm local{};
    localtime_r(&stamp,&local);
    // Frame zero is skipped at most minute boundaries in drop-frame formats.
    if (!local.tm_sec) { target+=1s; ++stamp; localtime_r(&stamp,&local); }
    unsigned value=(local.tm_hour<<24)|(local.tm_min<<16)|(local.tm_sec<<8);
    preset.SetCurrentValue(value);
    std::this_thread::sleep_until(target);
    if (SetDeviceProperty(session.handle,&preset))
        throw std::runtime_error("La FX30 n’a pas confirmé l’écriture du TC. Vérifiez ses réglages et réessayez.");
    std::this_thread::sleep_for(450ms);
    if (session.read(CrDeviceProperty_TimeCodePreset).GetCurrentValue()!=value)
        throw std::runtime_error("Le TC relu diffère de la valeur envoyée. Recommencez la synchro.");
    char result[24];
    std::snprintf(result,sizeof(result),"%02d:%02d:%02d:00",local.tm_hour,local.tm_min,local.tm_sec);
    return result;
}

int main() {
    // Sony USB callbacks require a running macOS main loop.
    auto job=std::async(std::launch::async,syncCamera);
    while (job.wait_for(2ms)!=std::future_status::ready)
        CFRunLoopRunInMode(kCFRunLoopDefaultMode,0.04,true);
    try { auto tc=job.get(); std::printf("TC_OK %s\n",tc.c_str()); return 0; }
    catch (const ConnectionBusy& e) { std::fprintf(stderr,"TC_ERROR %s\n",e.what()); return 75; }
    catch (const std::exception& e) { std::fprintf(stderr,"TC_ERROR %s\n",e.what()); return 1; }
}
