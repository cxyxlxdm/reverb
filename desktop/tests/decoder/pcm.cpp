// Test only. Media Foundation decodes and schedules real PCM samples without
// WASAPI. Keep the default presentation clock and use the session's own EOS.
#include <windows.h>
#include <mfapi.h>
#include <mfidl.h>
#include <mferror.h>
#include <wrl.h>
#include <atomic>
#include <iostream>
#include <string>

using Microsoft::WRL::ComPtr;
using namespace Microsoft::WRL;
void check(HRESULT hr) { if (FAILED(hr)) throw hr; }

struct Output final : RuntimeClass<RuntimeClassFlags<ClassicCom>, IMFSampleGrabberSinkCallback> {
    std::atomic<LONGLONG> position{0};
    std::atomic<UINT64> bytes{0};
    std::atomic<bool> signal{false};
    HRESULT STDMETHODCALLTYPE OnProcessSample(REFGUID type, DWORD, LONGLONG time, LONGLONG,
                                              const BYTE* data, DWORD size) override {
        if (type != MFMediaType_Audio || !size) return E_INVALIDARG;
        if (!signal) for (DWORD i=0; i<size; ++i) if (data[i]) { signal=true; break; }
        bytes += size;
        position = time;
        return S_OK;
    }
    HRESULT STDMETHODCALLTYPE OnSetPresentationClock(IMFPresentationClock*) override { return S_OK; }
    HRESULT STDMETHODCALLTYPE OnShutdown() override { return S_OK; }
    HRESULT STDMETHODCALLTYPE OnClockStart(MFTIME,LONGLONG) override { return S_OK; }
    HRESULT STDMETHODCALLTYPE OnClockStop(MFTIME) override { return S_OK; }
    HRESULT STDMETHODCALLTYPE OnClockPause(MFTIME) override { return S_OK; }
    HRESULT STDMETHODCALLTYPE OnClockRestart(MFTIME) override { return S_OK; }
    HRESULT STDMETHODCALLTYPE OnClockSetRate(MFTIME,float) override { return S_OK; }
};

void run(const wchar_t* path) {
    ComPtr<IMFSourceResolver> resolver;
    check(MFCreateSourceResolver(&resolver));
    MF_OBJECT_TYPE kind;
    ComPtr<IUnknown> object;
    check(resolver->CreateObjectFromURL(path, MF_RESOLUTION_MEDIASOURCE, nullptr, &kind, &object));
    ComPtr<IMFMediaSource> source;
    check(object.As(&source));
    ComPtr<IMFPresentationDescriptor> desc;
    check(source->CreatePresentationDescriptor(&desc));
    UINT64 duration;
    check(desc->GetUINT64(MF_PD_DURATION,&duration));
    ComPtr<IMFStreamDescriptor> stream;
    BOOL selected;
    check(desc->GetStreamDescriptorByIndex(0,&selected,&stream));
    check(desc->SelectStream(0));
    ComPtr<IMFTopology> graph;
    ComPtr<IMFTopologyNode> input,output;
    check(MFCreateTopology(&graph));
    check(MFCreateTopologyNode(MF_TOPOLOGY_SOURCESTREAM_NODE,&input));
    check(input->SetUnknown(MF_TOPONODE_SOURCE,source.Get()));
    check(input->SetUnknown(MF_TOPONODE_PRESENTATION_DESCRIPTOR,desc.Get()));
    check(input->SetUnknown(MF_TOPONODE_STREAM_DESCRIPTOR,stream.Get()));
    check(graph->AddNode(input.Get()));
    ComPtr<IMFMediaType> pcm;
    check(MFCreateMediaType(&pcm));
    check(pcm->SetGUID(MF_MT_MAJOR_TYPE,MFMediaType_Audio));
    check(pcm->SetGUID(MF_MT_SUBTYPE,MFAudioFormat_PCM));
    auto samples=Make<Output>();
    ComPtr<IMFActivate> sink;
    check(MFCreateSampleGrabberSinkActivate(pcm.Get(),samples.Get(),&sink));
    check(MFCreateTopologyNode(MF_TOPOLOGY_OUTPUT_NODE,&output));
    check(output->SetObject(sink.Get()));
    check(output->SetUINT32(MF_TOPONODE_STREAMID,0));
    check(graph->AddNode(output.Get()));
    check(input->ConnectOutput(0,output.Get(),0));
    ComPtr<IMFMediaSession> session;
    check(MFCreateMediaSession(nullptr,&session));
    check(session->SetTopology(0,graph.Get()));

    std::string phase="paused";
    auto events=[&](MediaEventType until=MEUnknown) {
        for (;;) {
            ComPtr<IMFMediaEvent> event;
            HRESULT hr=session->GetEvent(until==MEUnknown ? MF_EVENT_FLAG_NO_WAIT : 0,&event);
            if (hr==MF_E_NO_EVENTS_AVAILABLE) return;
            check(hr);
            MediaEventType type;
            check(event->GetType(&type));
            check(event->GetStatus(&hr));
            check(hr);
            if (type==MESessionEnded) phase="ended";
            if (type==MESessionTopologyStatus &&
                MFGetAttributeUINT32(event.Get(),MF_EVENT_TOPOLOGY_STATUS,0)!=MF_TOPOSTATUS_READY) continue;
            if (type==until) return;
        }
    };
    events(MESessionTopologyStatus);
    std::cout<<"ok"<<std::endl;
    // Paused seeks do not deliver PCM. Submit the pending position with
    // Start on resume, so pre-seek samples cannot move the paused cursor.
    double pending=-1;
    std::string command;
    while (std::cin>>command) {
        double value;
        if (!(std::cin>>value) || command=="stop") break;
        events();
        if (command=="seek") pending=value;
        if (command=="play" || (command=="seek" && phase=="playing")) {
            PROPVARIANT at{};
            if (pending>=0) {
                at.vt=VT_I8;
                at.hVal.QuadPart=static_cast<LONGLONG>(pending*1e7);
                pending=-1;
            }
            if (at.vt || phase!="playing") {
                check(session->Start(&GUID_NULL,&at));
                events(MESessionStarted);
                phase="playing";
            }
        }
        if (command=="pause" && phase=="playing") {
            check(session->Pause());
            events(MESessionPaused);
            phase="paused";
        }
        if (command=="status") {
            std::cout<<"{\"duration\":"<<duration/1e7<<",\"position\":"<<(pending>=0 ? pending : samples->position.load()/1e7)
                     <<",\"phase\":\""<<phase<<"\",\"bytes\":"<<samples->bytes.load()
                     <<",\"signal\":"<<samples->signal.load()<<"}"<<std::endl;
        } else std::cout<<"ok"<<std::endl;
    }
    session->Shutdown();
    source->Shutdown();
}

int wmain(int argc,wchar_t** argv) {
    if (argc!=2) return 2;
    try {
        check(CoInitializeEx(nullptr,COINIT_MULTITHREADED));
        check(MFStartup(MF_VERSION));
        run(argv[1]);
        MFShutdown();
        CoUninitialize();
    } catch (HRESULT hr) {
        std::cout<<"error-"<<std::hex<<hr<<std::endl;
        return 1;
    }
}
