#!/usr/bin/env python3
"""在简体中文 Debug 版、默认通勤布局的一级页运行。多设备时用 ANDROID_SERIAL 选机。"""

import re
import subprocess
import time
import xml.etree.ElementTree as ET

TABS = ("发现", "追更", "音乐", "音阁")
PACKAGE = "com.yuyin.reverb.android.debug"


def labels():
    # 只看本应用的可见文字，排除保留在组合树中的隐藏页。
    data = subprocess.check_output(
        ["adb", "exec-out", "uiautomator", "dump", "/dev/tty"], timeout=25
    )
    end = b"</hierarchy>"
    if end not in data:
        raise SystemExit("未能读取界面，请解锁设备并等待动画结束")
    result = {name: [] for name in TABS}
    for node in ET.fromstring(data.partition(end)[0] + end).iter("node"):
        name = node.get("text")
        if node.get("package") != PACKAGE or name not in result:
            continue
        box = tuple(map(int, re.findall(r"-?\d+", node.get("bounds"))))
        if box[2] > box[0] and box[3] > box[1]:
            result[name].append(box)
    return result


def tab_row(nodes):
    if not all(nodes.values()):
        raise SystemExit("请先在简体中文 Debug 版打开默认通勤布局，关闭弹窗")
    row = [max(nodes[name], key=lambda b: b[1]) for name in TABS]
    if len({b[1] for b in row}) != 1 or any(a[2] > b[0] for a, b in zip(row, row[1:])):
        raise SystemExit("未找到同一行的四个底部入口，停止点按")
    return row


def main():
    nodes = labels()
    titles = {}
    for index, name in enumerate(TABS):
        left, top, right, bottom = tab_row(nodes)[index]
        subprocess.run(["adb", "shell", "input", "tap", str((left + right) // 2),
                        str((top + bottom) // 2)], check=True, timeout=10)
        time.sleep(0.8)
        nodes = labels()
        tab_row(nodes)
        matches = [box for box in nodes[name] if box[1] < top // 3]
        if not matches:
            raise SystemExit(f"未找到「{name}」标题，请检查是否有更新提示或子页面")
        titles[name] = min(matches, key=lambda b: b[1])
        print(name, titles[name], flush=True)

    # 同一台设备、同一字号下四个标题都是两个全宽汉字，不写死分辨率或字体倍率。
    if len(set(titles.values())) != 1:
        raise SystemExit("四个标题的起点或尺寸不同")
    print("四个标题的位置和尺寸一致")


if __name__ == "__main__":
    main()
