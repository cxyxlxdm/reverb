# 余音 · 鸿蒙端 native 模块。目前只有一个:给系统语音识别喂 PCM 的音频解码器。
# 之所以要 native,见 reverb_pcm.cpp 顶部注释(ArkTS 层没有解封装/解码 API)。
cmake_minimum_required(VERSION 3.5.0)
project(reverb)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

add_library(reverb_pcm SHARED reverb_pcm.cpp)

target_link_libraries(reverb_pcm PUBLIC
    libace_napi.z.so          # NAPI
    libhilog_ndk.z.so         # 日志(OH_LOG_Print)
    libnative_media_codecbase.so
    libnative_media_avsource.so
    libnative_media_avdemuxer.so
    libnative_media_acodec.so  # 音频编解码(OH_AudioCodec_*)
    libnative_media_core.so    # OH_AVFormat / OH_AVBuffer
)

# 端侧翻译(1.1.7):共享 C++ 核心(仓库根 shared/native/translate)+ 本端 NAPI 胶水。
# 推理通过 dlopen 加载包里已有的 libonnxruntime.so(sherpa har 带的),不新增依赖。
add_library(reverb_translate SHARED
    ../../../../../shared/native/translate/translate_engine.cpp
    reverb_translate.cpp)

# ⚠️ 头文件版本必须跟包里实际的 libonnxruntime.so 对齐:鸿蒙 har 带的是 1.16.3
# (ORT_API_VERSION 16),Android 那份是 1.28.2(API 28)。拿 28 的头文件去 GetApi(28)
# 在鸿蒙上会取到空指针(更糟的是 ABI 错位直接 SIGSEGV),真机实测过。这里的目录
# 放在共享目录前面,让 `onnxruntime/onnxruntime_c_api.h` 优先命中 1.16.3 那份。
target_include_directories(reverb_translate PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}
    ../../../../../shared/native/translate
    ../../../../../shared/native/translate/onnxruntime)

# 鸿蒙上 `dlopen("libonnxruntime.so")` 会 SIGSEGV(真机实测,见 1.1.7 验证记录),
# 所以这一端改为**直接链接** sherpa har 自带的同一份 1.16.3 运行时。
target_compile_definitions(reverb_translate PRIVATE
    REVERB_ORT_DIRECT
    REVERB_ORT_IR_DOWNGRADE   # 1.16.3 只认 IR<=9,模型是 IR 10;见 translate_engine.cpp
)
target_link_directories(reverb_translate PRIVATE
    ../../../../oh_modules/.ohpm/sherpa_onnx@1.13.3/oh_modules/sherpa_onnx/libs/arm64-v8a)

target_link_libraries(reverb_translate PUBLIC
    libace_napi.z.so
    libhilog_ndk.z.so
    libonnxruntime.so
)
