#include "CameraRemote_SDK.h"
#include "CrDeviceProperty.h"
#include "IDeviceCallback.h"
#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitLib.h>
#include "MonitorTime.hpp"
#include <vector>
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
static std::string usbSerial() {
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
    char serial[256] = {};
    while (auto device = IOIteratorNext(iter)) {
        ++count;
        auto property = IORegistryEntryCreateCFProperty(device, CFSTR("USB Serial Number"), nullptr, 0);
        if (property && CFGetTypeID(property) == CFStringGetTypeID())
            CFStringGetCString(static_cast<CFStringRef>(property), serial, sizeof(serial), kCFStringEncodingUTF8);
        if (property) CFRelease(property);
        IOObjectRelease(device);
    }
    IOObjectRelease(iter);
    if (!count) throw std::runtime_error("Déverrouillez le Mac et rebranchez la FX30 avec un câble de données. Si macOS affiche une demande USB, cliquez sur Autoriser. Choisissez Pdv à distance.");
    if (count > 1) throw std::runtime_error("Branchez une seule FX30 à la fois.");
    if (!serial[0]) throw std::runtime_error("Identification USB impossible. Rebranchez la FX30 et vérifiez le mode Pdv à distance.");
    return serial;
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
    ICrCameraObjectInfo* camera = nullptr;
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
        if (camera) camera->Release();
        Release();
    }
    void connect(std::string serial) {
        auto error = CreateCameraObjectInfoUSBConnection(&camera, CrCameraDeviceModel_ILME_FX30,
                                                         reinterpret_cast<CrInt8u*>(serial.data()));
        if (error || !camera || Connect(camera,&events,&handle,CrSdkControlMode_Remote,CrReconnecting_OFF))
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

// Each confirmed setting is safe to keep if a later USB operation fails.
// A retry reads the actual camera state and resumes with the first mismatch.
static void ensureSetting(Session& session, CrInt32u code, CrInt64u expected, const char* label) {
    auto property = session.read(code);
    if (property.GetCurrentValue() == expected) return;
    if (!property.IsSetEnableCurrentValue())
        throw std::runtime_error(std::string("Réglage verrouillé par la caméra : ") + label);
    property.SetCurrentValue(expected);
    if (SetDeviceProperty(session.handle, &property))
        throw std::runtime_error(std::string("Écriture refusée par la caméra : ") + label);
    for (int attempt = 0; attempt < 20; ++attempt) {
        std::this_thread::sleep_for(100ms);
        if (session.read(code).GetCurrentValue() == expected) return;
    }
    throw std::runtime_error(std::string("Réglage non confirmé : ") + label);
}

static std::string syncCamera(bool checkOnly) {
    auto serial = usbSerial();
    Session session;
    session.connect(serial);
    if (checkOnly) {
        session.read(CrDeviceProperty_TimeCodePreset);
        return "TC_ACCESS_OK";
    }
    if (session.read(CrDeviceProperty_RecordingState).GetCurrentValue() != CrMovie_Recording_State_Not_Recording)
        throw std::runtime_error("La caméra est occupée. Relancez la synchro après la prise.");
    ensureSetting(session, CrDeviceProperty_TimeCodeMake, CrTimeCodeMake_Preset, "Preset");
    ensureSetting(session, CrDeviceProperty_TimeCodeRun, CrTimeCodeRun_FreeRun, "Free Run");
    ensureSetting(session, CrDeviceProperty_TCUBDisplaySetting, CrTCUBDisplaySetting_Duration, "Durée");
    auto preset = session.read(CrDeviceProperty_TimeCodePreset);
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

// Monitoring metadata uses BCD, unlike the binary fields of TimeCodePreset.
static std::string readRunningTC() {
    Session session;
    session.connect(usbSerial());
    CrImageInfo info;
    if (GetLiveViewImageInfo(session.handle, &info) || !info.GetBufferSize() ||
        info.GetBufferSize() > 32 * 1024 * 1024)
        throw std::runtime_error("Le flux USB est indisponible. Utilisez la vérification sur la caméra.");
    std::vector<CrInt8u> buffer(info.GetBufferSize());
    CrImageDataBlock image;
    image.SetData(buffer.data());
    image.SetSize(buffer.size());
    std::optional<int> previous;
    auto last = std::chrono::steady_clock::now();
    for (int i = 0; i < 32; ++i) {
        if (!GetLiveViewImage(session.handle, &image) && image.GetImageSize()) {
            auto now = std::chrono::system_clock::now();
            auto sampled = std::chrono::steady_clock::now();
            auto tc = MonitorTime::decode(image.GetTimeCode());
            if (tc && previous && (tc->seconds() - *previous + 86400) % 86400 == 1 &&
                sampled - last < 600ms) {
                auto instant = std::chrono::system_clock::to_time_t(std::chrono::floor<std::chrono::seconds>(now));
                std::tm mac{};
                localtime_r(&instant, &mac);
                char result[80];
                std::snprintf(result, sizeof(result), "%02d:%02d:%02d:%02d %02d:%02d:%02d",
                              tc->hour,tc->minute,tc->second,tc->frame,mac.tm_hour,mac.tm_min,mac.tm_sec);
                return result;
            }
            if (tc) { previous = tc->seconds(); last = sampled; }
            else previous.reset();
        }
        std::this_thread::sleep_for(100ms);
    }
    throw std::runtime_error("La FX30 ne transmet pas de timecode défilant sur USB. Utilisez la comparaison visuelle ci-dessous.");
}

int main(int argc, char** argv) {
    bool checkOnly = argc == 2 && std::string(argv[1]) == "--check-access";
    bool reading = argc == 2 && std::string(argv[1]) == "--read-tc";
    if (!reading && !checkOnly && (argc != 2 || std::string(argv[1]) != "--sync")) return 2;
    // Sony USB callbacks require a running macOS main loop.
    auto job=std::async(std::launch::async,[=]{ return reading ? readRunningTC() : syncCamera(checkOnly); });
    while (job.wait_for(2ms)!=std::future_status::ready)
        CFRunLoopRunInMode(kCFRunLoopDefaultMode,0.04,true);
    try { auto tc=job.get(); std::printf("%s%s\n",reading ? "TC_READ " : (checkOnly ? "" : "TC_OK "),tc.c_str()); return 0; }
    catch (const ConnectionBusy& e) { std::fprintf(stderr,"TC_ERROR %s\n",e.what()); return 75; }
    catch (const std::exception& e) { std::fprintf(stderr,"TC_ERROR %s\n",e.what()); return 1; }
}
