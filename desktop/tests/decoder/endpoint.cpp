// Windows QA tool only. The meter reads the default render endpoint's level,
// never the microphone or sample data. Setup is for disposable CI VMs only.
#include <windows.h>
#include <mmdeviceapi.h>
#include <endpointvolume.h>
#include <wrl/client.h>
#include <iostream>
#include <string>
#ifdef REVERB_DISPOSABLE_VM
#include <mmsystem.h>
#pragma comment(lib, "winmm")
#include <setupapi.h>
#include <newdev.h>
#include <devguid.h>
#pragma comment(lib, "setupapi")
#pragma comment(lib, "newdev")
#pragma comment(lib, "uuid")
#endif
#pragma comment(lib, "ole32")
using Microsoft::WRL::ComPtr;

#ifdef REVERB_DISPOSABLE_VM
// Register a single root-enumerated audio device with the signed INF. No
// test-signing, trust-store changes, device replacement or driver overrides.
int install(const wchar_t* inf) {
    if (!getenv("GITHUB_ACTIONS") || waveOutGetNumDevs()!=0) return 2;
    const wchar_t id[]=L"VBAudioVACWDM\0";
    HDEVINFO devices=SetupDiCreateDeviceInfoList(&GUID_DEVCLASS_MEDIA,nullptr);
    if (devices==INVALID_HANDLE_VALUE) return 3;
    SP_DEVINFO_DATA info{sizeof(info)};
    BOOL restart=FALSE;
    BOOL ok=SetupDiCreateDeviceInfoW(devices,L"MEDIA",&GUID_DEVCLASS_MEDIA,nullptr,
              nullptr,DICD_GENERATE_ID,&info) &&
        SetupDiSetDeviceRegistryPropertyW(devices,&info,SPDRP_HARDWAREID,
              reinterpret_cast<const BYTE*>(id),sizeof(id)) &&
        SetupDiCallClassInstaller(DIF_REGISTERDEVICE,devices,&info) &&
        UpdateDriverForPlugAndPlayDevicesW(nullptr,id,inf,INSTALLFLAG_NONINTERACTIVE,&restart);
    const DWORD error=ok?0:GetLastError();
    SetupDiDestroyDeviceInfoList(devices);
    std::cout<<"Virtual render device setup: "<<error<<" restart="<<restart<<std::endl;
    return ok?0:4;
}
#endif

int wmain(int argc,wchar_t** argv) {
#ifdef REVERB_DISPOSABLE_VM
    if (argc==2) return install(argv[1]);
#endif
    if (FAILED(CoInitializeEx(nullptr,COINIT_MULTITHREADED))) return 5;
    ComPtr<IMMDeviceEnumerator> devices;
    ComPtr<IMMDevice> device;
    ComPtr<IAudioMeterInformation> meter;
    if (FAILED(CoCreateInstance(__uuidof(MMDeviceEnumerator),nullptr,CLSCTX_ALL,IID_PPV_ARGS(&devices))) ||
        FAILED(devices->GetDefaultAudioEndpoint(eRender,eMultimedia,&device)) ||
        FAILED(device->Activate(__uuidof(IAudioMeterInformation),CLSCTX_ALL,nullptr,&meter))) return 6;
    std::cout<<"ready"<<std::endl;
    std::string command;
    while(std::cin>>command && command=="peak") {
        float peak=0;
        if (FAILED(meter->GetPeakValue(&peak))) return 7;
        std::cout<<peak<<std::endl;
    }
    return 0;
}
