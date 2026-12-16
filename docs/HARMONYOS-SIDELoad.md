# 鸿蒙版侧载安装教程

> 1.1.4 立项时提的目标是「官网点一下安装包就自动装到鸿蒙手机」。这一条**在个人主体、不上架的路径下做不到**，本文件记录调研结论与真正可行的替代方案（hdc 侧载）。写给用户看的步骤在最后一节，前面是为什么只能这样。

## 一、网页点击即装：为什么不做

HarmonyOS 5.0（NEXT）之后，系统不再提供旧版「允许安装未知来源应用」开关。安装入口只有两条：

1. 应用市场/AGC 分发的正式包，签名走应用市场的信任链；
2. 带**本机 UDID**的调试 profile 签名包，由 hdc 从电脑侧推上去。

浏览器下载一个 `.hap` / `.app` 再点击，系统只会尝试用正式签名校验，不认「这是用户自己下载的文件」，因此既不会弹出「是否安装」，也不会进入安装流程。这不是把下载页改成 `.app` 后缀、加个 MIME 类型或引导用户改设置能绕过去的。

AGC 的「内部测试 / 指定设备发布」看起来接近 in-house，但门槛是：**企业主体**、上传包名与证书、登记设备 UDID（上限 100 台）、发布有效期 90 天。余音是个人主体项目，没有这条路径。

正式签名的安装包也不等于能侧载。本机 2026-10-25 在 Mate 60 / 鸿蒙 7.0.0.109 上做过对照（见 `TROUBLESHOOTING-H-11.md` H216 教训 ④）：

- `dist/` 里的正式 `reverb.app` 用 hdc 装 → `9568448 verify app signature failed`，机上没装上；
- DevEco 自动签名、profile 里含这台机器 UDID 的 debug hap → 同机装成功；
- release profile 里的证书当时仍在有效期内（`validity` 2026-08-15 ~ 2029-08-15），所以失败原因不是过期，是**发布型 profile 不绑设备，hdc 通道不认**。

旧系统上的「纯净模式」开关在 NEXT 上不存在，别再往那个方向找。

**结论**：官网保留安装包下载（正式包供了解与留档），但页面上明确说明鸿蒙版需要通过电脑用 hdc 安装 debug 包；不宣称「点击即装」。

## 二、能用的路径：debug 包 + hdc

### 前提

| 项 | 要求 |
|---|---|
| 电脑 | macOS，已装 DevEco-Studio；其 `default/openharmony/toolchains/hdc` 可用 |
| 签名材料 | DevEco → File → Project Structure → Signing Configs → 勾「Automatically generate signature」并登录开发者账号，生成 `~/.ohos/config/default_*.{p12,cer,p7b}`，profile 里含**这台手机的 UDID** |
| 手机 | 开发者模式 + USB 调试已开；首次连接时点「允许 USB 调试」 |
| 包 | `harmony/entry/build/default/outputs/default/entry-default-signed.hap`（`assembleHap --mode module -p product=default -p buildMode=debug` 的产物） |

⚠️ 官网下载的 `reverb-harmony-1.1.3.app.zip` 是 release 正式包，**不能用 hdc 装**。教程只针对自己用 DevEco 构建出来的 debug hap。

⚠️ 签名材料不进版本控制。换了电脑或换了手机，都要重新生成 profile（把新 UDID 加进去），旧 profile 装不上新设备。

### 一次性开启开发者模式

不同机型路径略有差异，通常是：设置 → 关于本机 → 连点「版本号」7 次 → 回到设置 → 系统和更新 → 开发人员选项 → 打开「USB 调试」。

USB 调试弹窗一定要在点下去之后**立刻**确认；放太久会自动拒绝，重新拔插线才会再弹。

### 构建 debug hap

```bash
cd harmony
export DEVECO_SDK_HOME=/Applications/DevEco-Studio.app/Contents/sdk
/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw assembleHap \
  --mode module -p product=default -p buildMode=debug --no-daemon
```

产物在 `entry/build/default/outputs/default/entry-default-signed.hap`。

### 安装

仓库里已有封装脚本，会找 hdc、找设备、翻译常见错误：

```bash
cd harmony
./tools/install-device.sh              # 覆盖安装 debug hap，保留数据
```

等价的手工命令：

```bash
HDC=/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains/hdc
"$HDC" list targets                    # 先确认能看到设备
"$HDC" install -r entry/build/default/outputs/default/entry-default-signed.hap
```

无线调试也可以：先在开发者选项里开「无线调试」，用 USB 连一次让 hdc 记住设备，之后 `"$HDC" connect <IP>:<端口>`，然后同上安装。

### 验证装上了

```bash
"$HDC" shell bm dump -n com.yuyin.reverb | grep -E 'versionName|appProvisionType|appDistributionType'
```

`appProvisionType` 应为 `debug`。再在桌面上找到「余音」图标点开，首次会进隐私同意页。

## 三、几个一定会碰上的错误

| 报错 | 原因 | 处理 |
|---|---|---|
| `9568286 install provision type not same` | 机上原包与要装的包 profile 类型不同（debug ↔ release） | 两种 profile 互不让覆盖。先 `bm dump` 看 `appProvisionType`；测试机可直接 `./tools/install-device.sh --replace`（**会卸载，丢应用数据**），有数据的机器先按硬规矩 12 做完整备份 |
| `9568448 verify app signature failed` | 装的是 release 正式包，或 profile 里没有这台机器的 UDID | 换 debug hap；或重新用 DevEco 生成含本机 UDID 的自动签名 |
| `hdc list targets` 为空但线已插 | 授权弹窗没确认，或者数据线只能充电 | 手机上看弹窗；`ioreg -p IOUSB -l \| grep -A2 'HDC Device'` 有输出说明总线枚举成功、只是授权没放行 |
| hdc 报了错但退出码是 0 | hdc 的安装命令**失败也返回 0**（`9568448` 那次实测） | 判成败只看输出里有没有 `error`，不要只看 `$?`。`install-device.sh` 已经按这个口径写 |

## 四、给用户的版本（可直接抄到下载页）

> 鸿蒙版怎么装：官网提供的是正式签名安装包，鸿蒙 NEXT 不允许把它直接侧载到手机上（系统会提示签名校验失败）。如需安装，请用电脑装 DevEco Studio，登录后用自动签名生成包含你手机的开发证书，构建 debug 包，再用数据线通过 hdc 安装。完整步骤见仓库里的 `docs/HARMONYOS-SIDELoad.md`。安装的是 debug 包，升级时按同一套流程覆盖安装；覆盖前请在应用内做一次完整备份。

这段话刻意不承诺「以后能点一下就装」：平台限制在个人主体下不会因版本更新而消失。若将来改为企业主体并走 AGC 内部测试，再另写一份分发说明替换本节。
