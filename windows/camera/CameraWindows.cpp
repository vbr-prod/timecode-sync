#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <setupapi.h>
#include "CameraRemote_SDK.h"
#include "IDeviceCallback.h"
#include <atomic>
#include <chrono>
#include <cstdio>
#include <cwchar>
#include <stdexcept>
#include <string>
#include <thread>

using namespace SCRSDK;
using namespace std::chrono_literals;

// Sony exposes plain C functions and MSVC member functions. Calling the latter
// through their exported x64 signatures keeps this helper independent of a
// particular C++ runtime. SDK objects remain allocated and freed by Sony.
struct Sony {
    HMODULE module = nullptr;
    decltype(&SCRSDK::Init) init = nullptr;
    decltype(&SCRSDK::Release) release = nullptr;
    decltype(&SCRSDK::CreateCameraObjectInfoUSBConnection) create = nullptr;
    decltype(&SCRSDK::Connect) connect = nullptr;
    decltype(&SCRSDK::Disconnect) disconnect = nullptr;
    decltype(&SCRSDK::ReleaseDevice) releaseDevice = nullptr;
    decltype(&SCRSDK::GetSelectDeviceProperties) read = nullptr;
    decltype(&SCRSDK::ReleaseDeviceProperties) freeProperties = nullptr;
    decltype(&SCRSDK::SetDeviceProperty) write = nullptr;
    CrInt32u (*code)(const CrDeviceProperty*) = nullptr;
    CrInt64u (*value)(const CrDeviceProperty*) = nullptr;
    bool (*writable)(const CrDeviceProperty*) = nullptr;
    void (*setValue)(CrDeviceProperty*, CrInt64u) = nullptr;

    template<typename T> void symbol(T& destination, const char* name) {
        destination = reinterpret_cast<T>(GetProcAddress(module, name));
        if (!destination) throw std::runtime_error("Le module Sony est incompatible. Réinstallez Timecode Sync.");
    }

    Sony() {
        wchar_t executable[32768] = {};
        DWORD length = GetModuleFileNameW(nullptr, executable, 32768);
        if (!length || length == 32768) throw std::runtime_error("Le dossier de l’application est inaccessible.");
        std::wstring directory(executable);
        directory.resize(directory.find_last_of(L"\\/"));
        if (!SetCurrentDirectoryW(directory.c_str())) throw std::runtime_error("Le dossier du module Sony est inaccessible.");
        SetDefaultDllDirectories(LOAD_LIBRARY_SEARCH_DEFAULT_DIRS);
        AddDllDirectory(directory.c_str());
        AddDllDirectory((directory + L"\\CrAdapter").c_str());
        module = LoadLibraryExW((directory + L"\\Cr_Core.dll").c_str(), nullptr,
                                LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_DEFAULT_DIRS);
        if (!module) throw std::runtime_error("Le module Sony n’a pas pu démarrer. Réinstallez l’application et Microsoft Visual C++ Redistributable 2015–2022 (x64).");
        try {
            symbol(init, "Init");
            symbol(release, "Release");
            symbol(create, "CreateCameraObjectInfoUSBConnection");
            symbol(connect, "Connect");
            symbol(disconnect, "Disconnect");
            symbol(releaseDevice, "ReleaseDevice");
            symbol(read, "GetSelectDeviceProperties");
            symbol(freeProperties, "ReleaseDeviceProperties");
            symbol(write, "SetDeviceProperty");
            symbol(code, "?GetCode@CrDeviceProperty@SCRSDK@@QEBAIXZ");
            symbol(value, "?GetCurrentValue@CrDeviceProperty@SCRSDK@@QEBA_KXZ");
            symbol(writable, "?IsSetEnableCurrentValue@CrDeviceProperty@SCRSDK@@QEBA_NXZ");
            symbol(setValue, "?SetCurrentValue@CrDeviceProperty@SCRSDK@@QEAAX_K@Z");
        } catch (...) {
            FreeLibrary(module);
            module = nullptr;
            throw;
        }
    }
    ~Sony() { if (module) FreeLibrary(module); }
    Sony(const Sony&) = delete;
    Sony& operator=(const Sony&) = delete;
};

static std::string usbSerial() {
    HDEVINFO devices = SetupDiGetClassDevsW(nullptr, L"USB", nullptr, DIGCF_PRESENT | DIGCF_ALLCLASSES);
    if (devices == INVALID_HANDLE_VALUE) throw std::runtime_error("Windows ne peut pas lire les périphériques USB.");
    const wchar_t* prefix = L"USB\\VID_054C&PID_0E10\\";
    const size_t prefixLength = std::wcslen(prefix);
    unsigned count = 0;
    std::string serial;
    SP_DEVINFO_DATA info{};
    info.cbSize = sizeof(info);
    for (DWORD index = 0; SetupDiEnumDeviceInfo(devices, index, &info); ++index) {
        wchar_t identifier[4096] = {};
        if (!SetupDiGetDeviceInstanceIdW(devices, &info, identifier, 4096, nullptr)) continue;
        if (_wcsnicmp(identifier, prefix, prefixLength) != 0) continue;
        ++count;
        serial.clear();
        for (const wchar_t* character = identifier + prefixLength; *character; ++character) {
            if (*character > 127) { serial.clear(); break; }
            serial.push_back(static_cast<char>(*character));
        }
    }
    DWORD enumerationError = GetLastError();
    SetupDiDestroyDeviceInfoList(devices);
    if (enumerationError != ERROR_NO_MORE_ITEMS) throw std::runtime_error("La lecture des périphériques USB a échoué. Rebranchez la FX30.");
    if (!count) throw std::runtime_error("Branchez la FX30 avec un câble USB de données et choisissez Pdv à distance.");
    if (count > 1) throw std::runtime_error("Branchez une seule FX30 à la fois.");
    if (serial.empty()) throw std::runtime_error("La FX30 n’a pas transmis son identifiant USB. Rebranchez-la.");
    return serial;
}

struct Events : IDeviceCallback {
    std::atomic<bool> connected{false}, disconnected{false}, failed{false};
    void OnConnected(DeviceConnectionVersioin) override { connected = true; }
    void OnDisconnected(CrInt32u) override { disconnected = true; }
    void OnError(CrInt32u) override { failed = true; }
};

struct Session {
    Sony& sdk;
    Events events;
    ICrCameraObjectInfo* camera = nullptr;
    CrDeviceHandle handle = 0;
    explicit Session(Sony& library) : sdk(library) {
        if (!sdk.init(0)) throw std::runtime_error("Le module Sony n’a pas pu démarrer.");
    }
    ~Session() {
        if (handle) {
            sdk.disconnect(handle);
            for (int attempt = 0; attempt < 100 && !events.disconnected; ++attempt) std::this_thread::sleep_for(20ms);
            sdk.releaseDevice(handle);
        }
        if (camera) camera->Release();
        sdk.release();
    }
    void connect(std::string serial) {
        auto error = sdk.create(&camera, CrCameraDeviceModel_ILME_FX30,
                                reinterpret_cast<CrInt8u*>(serial.data()));
        if (error || !camera || sdk.connect(camera, &events, &handle, CrSdkControlMode_Remote,
                                            CrReconnecting_OFF, nullptr, nullptr, nullptr, 0, nullptr))
            throw std::runtime_error("Connexion impossible. Fermez Imaging Edge, vérifiez le pilote Sony et rebranchez la FX30 en Pdv à distance.");
        for (int attempt = 0; attempt < 160 && !events.connected && !events.failed && !events.disconnected; ++attempt)
            std::this_thread::sleep_for(50ms);
        if (!events.connected || events.failed || events.disconnected)
            throw std::runtime_error("La FX30 ne répond pas. Vérifiez le mode USB et revenez à l’écran de prise de vue.");
        std::this_thread::sleep_for(800ms);
    }
};

struct Property {
    Session& session;
    CrDeviceProperty* properties = nullptr;
    explicit Property(Session& connection, CrInt32u code) : session(connection) {
        CrInt32 count = 0;
        auto error = session.sdk.read(session.handle, 1, &code, &properties, &count);
        if (error || !properties || count != 1 || session.sdk.code(properties) != code) {
            if (properties) session.sdk.freeProperties(session.handle, properties);
            properties = nullptr;
            throw std::runtime_error("Lecture impossible. Vérifiez le câble et revenez à l’écran de prise de vue.");
        }
    }
    ~Property() { if (properties) session.sdk.freeProperties(session.handle, properties); }
    Property(const Property&) = delete;
    Property& operator=(const Property&) = delete;
    CrInt64u value() const { return session.sdk.value(properties); }
    void write(CrInt64u value, const char* label) {
        if (!session.sdk.writable(properties)) throw std::runtime_error(std::string("Réglage verrouillé par la caméra — ") + label);
        session.sdk.setValue(properties, value);
        if (session.sdk.write(session.handle, properties)) throw std::runtime_error(std::string("Écriture refusée par la caméra — ") + label);
    }
};

static void ensureSetting(Session& session, CrInt32u code, CrInt64u expected, const char* label) {
    {
        Property property(session, code);
        if (property.value() == expected) return;
        property.write(expected, label);
    }
    for (int attempt = 0; attempt < 20; ++attempt) {
        std::this_thread::sleep_for(100ms);
        if (Property(session, code).value() == expected) return;
    }
    throw std::runtime_error(std::string("Réglage non confirmé — ") + label);
}

static CrInt32u encodeTimecode(const SYSTEMTIME& local) {
    return (static_cast<CrInt32u>(local.wHour) << 24) |
           (static_cast<CrInt32u>(local.wMinute) << 16) |
           (static_cast<CrInt32u>(local.wSecond) << 8);
}

static SYSTEMTIME localTime(ULONGLONG ticks) {
    FILETIME file{static_cast<DWORD>(ticks), static_cast<DWORD>(ticks >> 32)};
    SYSTEMTIME utc{}, local{};
    if (!FileTimeToSystemTime(&file, &utc) || !SystemTimeToTzSpecificLocalTime(nullptr, &utc, &local))
        throw std::runtime_error("L’heure locale de Windows est inaccessible.");
    return local;
}

static ULONGLONG clockTicks() {
    FILETIME file{};
    GetSystemTimePreciseAsFileTime(&file);
    return (static_cast<ULONGLONG>(file.dwHighDateTime) << 32) | file.dwLowDateTime;
}

static void waitUntil(ULONGLONG target) {
    HANDLE timer = CreateWaitableTimerExW(nullptr, nullptr, CREATE_WAITABLE_TIMER_HIGH_RESOLUTION, TIMER_ALL_ACCESS);
    if (!timer) timer = CreateWaitableTimerExW(nullptr, nullptr, 0, TIMER_ALL_ACCESS);
    if (!timer) throw std::runtime_error("Windows ne peut pas préparer la synchronisation. Réessayez.");
    LARGE_INTEGER due{};
    due.QuadPart = static_cast<LONGLONG>(target);
    bool scheduled = SetWaitableTimer(timer, &due, 0, nullptr, nullptr, FALSE);
    DWORD result = scheduled ? WaitForSingleObject(timer, 5000) : WAIT_FAILED;
    CloseHandle(timer);
    if (result != WAIT_OBJECT_0) throw std::runtime_error("L’attente de synchronisation a échoué. Réessayez.");
    auto actual = clockTicks();
    if (actual < target || actual - target > 400000)
        throw std::runtime_error("Windows a retardé la synchronisation. Fermez les applications occupées et réessayez.");
}

static std::string synchronize(bool checkOnly) {
    std::string serial = usbSerial();
    Sony sdk;
    Session session(sdk);
    session.connect(serial);
    if (checkOnly) {
        Property(session, CrDeviceProperty_TimeCodePreset);
        return "TC_ACCESS_OK";
    }
    if (Property(session, CrDeviceProperty_RecordingState).value() != CrMovie_Recording_State_Not_Recording)
        throw std::runtime_error("La caméra est occupée. Relancez la synchronisation après la prise.");
    ensureSetting(session, CrDeviceProperty_TimeCodeMake, CrTimeCodeMake_Preset, "Preset");
    ensureSetting(session, CrDeviceProperty_TimeCodeRun, CrTimeCodeRun_FreeRun, "Free Run");
    ensureSetting(session, CrDeviceProperty_TCUBDisplaySetting, CrTCUBDisplaySetting_Duration, "Durée");
    ULONGLONG target = (clockTicks() / 10000000 + 2) * 10000000;
    SYSTEMTIME local = localTime(target);
    // At a drop-frame minute boundary, frame zero can be invalid.
    if (local.wSecond == 0) { target += 10000000; local = localTime(target); }
    CrInt32u value = encodeTimecode(local);
    {
        Property preset(session, CrDeviceProperty_TimeCodePreset);
        if (!sdk.writable(preset.properties)) throw std::runtime_error("Le timecode est verrouillé. Arrêtez l’enregistrement et revenez à l’écran de prise de vue.");
        waitUntil(target);
        preset.write(value, "Time Code Preset");
    }
    std::this_thread::sleep_for(450ms);
    if (Property(session, CrDeviceProperty_TimeCodePreset).value() != value)
        throw std::runtime_error("Le timecode relu diffère de la valeur envoyée. Recommencez la synchronisation.");
    char result[32]{};
    std::snprintf(result, sizeof(result), "TC_OK %02u:%02u:%02u:00", local.wHour, local.wMinute, local.wSecond);
    return result;
}

int wmain(int argc, wchar_t** argv) {
    SetConsoleOutputCP(CP_UTF8);
    try {
        if (argc != 2) return 2;
        std::wstring action(argv[1]);
        if (action == L"--self-test") {
            SYSTEMTIME local{};
            local.wHour = 23; local.wMinute = 59; local.wSecond = 58;
            if (encodeTimecode(local) != 0x173b3a00 || CrTimeCodeMake_Preset != 1 ||
                CrTimeCodeRun_FreeRun != 2 || CrTCUBDisplaySetting_Duration != 4)
                throw std::runtime_error("Échec du contrôle interne.");
            std::puts("TC_SELF_TEST_OK");
            return 0;
        }
        if (action == L"--diagnose") {
            Sony sdk;
            std::puts("TC_SDK_OK");
            return 0;
        }
        if (action != L"--sync" && action != L"--check-access") return 2;
        std::puts(synchronize(action == L"--check-access").c_str());
        return 0;
    } catch (const std::exception& error) {
        std::fprintf(stderr, "TC_ERROR %s\n", error.what());
        return 1;
    }
}
