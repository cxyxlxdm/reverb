# 推理引擎体积精简调研（2026-12-11）

> 起因：1.1.2 把 239 MB 的 ASR 模型改成按需下载后，Android 正式包仍有 29.6 MB。
> 用户问「引擎能不能也远程」→ 不能简单地远程（见第六节），于是转向**把引擎本身做小**。
> 本文是编译前的可行性结论；编译结果与真机验收出来后再回写。

## 一、现状：包里到底是什么

`android/dist/reverb.apk` = 29.6 MB，解包按占用排序：

| 文件 | 包内占用 |
|---|---|
| `lib/arm64-v8a/libonnxruntime.so` | 21.22 MB |
| `lib/arm64-v8a/libsherpa-onnx-jni.so` | 4.40 MB |
| `classes.dex` | 3.07 MB |
| 其余（资源 / 种子清单 / 引导音频 / resources.arsc） | ~1 MB |

`assets` 目录只有 0.2 MB——**模型确实不在包里**。引擎两份 `.so` 占了 25.6 MB，是唯一值得动的大头。
（用户在手机上见到的 47 MB 是 debug 包：多出的约 17 MB 是 14 个未压缩 dex，与引擎无关。）

## 二、不能靠 strip 再省

用 NDK 的 `llvm-objdump -h` 查过：两份 `.so` 都只有 `.dynsym`（动态符号表），
`.symtab` / `.debug_*` 全部没有——上游 AAR 发布时已经 strip 过。再 strip 没有收益。

ORT 版本从二进制里读出来是 **1.28.2**（符号版本标记 `VERS_1.28.2`）。

## 三、决定性的兼容性发现：sherpa 只依赖 ORT 一个符号

用 `llvm-objdump -T` 看 `libsherpa-onnx-jni.so` 的未定义符号，共 140 个，
其中来自 `libonnxruntime.so` 的**只有 `OrtGetApiBase` 一个**（版本标记 `VERS_1.28.2`），
其余是 libc 与 5 个 `AAsset*` 系统符号。

sherpa 走的是 ONNX Runtime 的 **C API**：运行时用 `OrtGetApiBase()` 拿函数表，
再通过结构体里的函数指针调用 CreateSession / Run 等。所以：

> **只要精简版 ORT 保留 `OrtGetApiBase` + C API 函数表 ABI + 模型需要的算子 kernel，
> 就可以直接替换 `libonnxruntime.so`，不用重编 sherpa-onnx、不用改 Java 层。**

这是整条精简路线能低成本落地的关键前提。若这一步不成立，就得从源码重编 sherpa 整条链。

## 四、模型的精确算子集（裁剪输入）

用 `onnx` Python 库读 `.asr-cache/models/model.int8.onnx`：

- 10206 个节点，**36 种算子**，opset 13，纯 CPU
- 高频：`Constant` 2908、`Mul` 1057、`Add` 847、`Cast` 645、`Unsqueeze` 569、
  `Reshape` 493、`Transpose` 490、`Concat` 425
- 低频（各 1 次）：`ReduceMax` `Less` `Expand` `Tile` `Equal` `Neg` `Exp` `Sin` `Cos`

用 `onnxruntime.tools.convert_onnx_models_to_ort` 生成的 reduced-build config
（`/tmp/ort-config/model.int8.required_operators.config`，编译前需固化进仓库）：

```
ai.onnx;1;LayerNormalization
ai.onnx;7;Cos,Sin
ai.onnx;9;Where
ai.onnx;11;Conv,Range
ai.onnx;13;Add,Cast,Concat,Div,Equal,Exp,Gather,Less,MatMul,Mul,Neg,ReduceMax,Relu,Reshape,Shape,Softmax,Split,Sub,Tile,Transpose,Unsqueeze
com.microsoft;1;DynamicQuantizeMatMul
```

比直接读模型多出 `LayerNormalization` 与 `com.microsoft;DynamicQuantizeMatMul`——
是 Fixed 优化 ws 把 attention 结构重写后引入的，编译必须按这个 config，不能只按原始 36 种。

## 五、构建路线（已选定）

`--minimal_build` **不能用**：basic minimal build 明确不支持 ONNX 格式模型（要转 ORT format），
而 sherpa 是加载 `.onnx` 的；extended 也没有解除这条限制。

可用的路线是普通 custom build + 算子裁剪，**保留 ONNX 加载能力**：

```
build.sh
  --config=MinSizeRel
  --build_shared_lib
  --include_ops_by_config <上面的 config>
  --disable_ml_ops --disable_exceptions --disable_rtti
  --disable_nnapi                      # 只用 CPU EP， sherpa 实际也走 CPU
  --android --android_abi arm64-v8a --android_api 27
  --android_sdk_path <SDK> --android_ndk_path <NDK 29>
  --skip_tests
```

另可加 `--android_cpp_shared`（用共享 libc++ 代替静态，官方明确说能进一步缩小 `.so`），
但会引入 libc++ 运行时依赖，需在真机上确认设备有对应版本——列为可选，先出基础版数据。

版本必须钉 **v1.28.2**，与 sherpa 2.0.1 里的 ORT 一致，否则 C API ABI 可能对不上。

工具链已确认：cmake 4.4.5 / ninja 1.13.2 / NDK 29.0.14206865 / 12 核 / 111 GB 空闲。
GitHub 源码 `git ls-remote` 可达（release 资产下载不稳，但源码 clone 通）。

### 5.1 已排除：上游静态链接产物（实测）

后台下载意外成功拿到 `sherpa-onnx-v2.0.1-android-static-link-onnxruntime.tar.bz2`（34.9 MB，bzip2 校验通过）。
解出 arm64 的 `libsherpa-onnx-jni.so` = **23 MB**，ORT 已静态链进去，`NEEDED` 里没有
`libonnxruntime.so`。与现状两份合计 25.6 MB 相比只省 **2.6 MB（约 10%）**，
且它是 upstream 给 termux / 命令行用的**全算子通用构建**，没有按 SenseVoice 的 36 种算子裁剪。
收益远小于 custom build 的预期（砍一半以上），**不采用**。
唯一可取之处是证明了"一份 so 顶两份"在工程上成立——但体积不是靠合并省出来的，是靠裁剪算子。

## 六、为什么不先做「引擎远程」

上一条对话已论证：引擎是**可执行代码**，远程下载把 sha256 从校验手段升级成安全边界，
下错就是任意代码执行；而且首用要下引擎 25.6 MB + 模型 239 MB ≈ 265 MB，
与原来的 258 MB 安装包几乎一样——转写用户没省，只有不转写的用户省 25.6 MB。
精简引擎不动下载链路、不引入新安全面，性价比更高，所以先走这条路。

## 七、验收判据（编译出来后逐条对）

1. **体积**：精简版 `libonnxruntime.so` 显著小于 21.22 MB（目标至少减半；不达标就不换）。
2. **ABI**：`llvm-objdump -T` 确认导出 `OrtGetApiBase` 与 `VERS_1.28.2` 标记仍在，
   C API 函数表结构体布局不变。
3. **依赖**：`NEEDED` 不引入新的三方 `.so`；若开了 `--android_cpp_shared` 要记录 libc++ 依赖。
4. **功能**：Pixel 3 上装 debug 包，真实音频走一遍转写，识别结果与替换前一致（同一段音频逐字稿比对）。
5. **解包**：替换后重打正式包，确认引擎仍在包里、模型仍 0 命中，体积数字写回 AGENTS.md / CHANGELOG。

任何一条不达标 → 保留原引擎，只在本文记录失败原因，不动正式包。

## 八、状态

- 2026-12-11：调研完成，config 已生成，编译**阻塞**。
- 阻塞原因：ORT v1.28.2 源码拿不到。GitHub `git clone` 报 `SSL_ERROR_SYSCALL`；
  codeload tarball 下到 49 MB 后 `transfer closed`，且该端点不支持 byte-range，无法续传；
  ghfast / ghproxy / gitmirror 三个镜像也都不通。子模块递归还会再要几百 MB。
  这与本仓库此前 `gh` 上传 239 MB 报 `unexpected EOF`（H327）是同一类出网代理问题，
  方向反过来（下载而非上传）。
- 已尝试：直连 clone、三个镜像 clone、codeload tarball、5 次断点续传、PyPI sdist（无源码包）、
  Gitee 镜像（无此 tag）。全部失败。
- 未动手的部分：没有修改 `build-asr.sh`、没有替换任何 `.so`、没有重打正式包。
- 下一步选项（需用户定夺）：① 换网络环境后重试源码编译；② 由有外网的环境编好精简 `.so`
  再带回来接入；③ 放弃编译，保留现状，本文作为结论存档。
