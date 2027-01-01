"""生成本机单页交互预览。预览数据与桥接脚本不进入两端客户端。"""
import base64
import hashlib
from pathlib import Path
import re

import build


def data(name, mime):
    return 'data:' + mime + ';base64,' + base64.b64encode((build.UI / name).read_bytes()).decode()


def policy_hash(source):
    return "'sha256-" + base64.b64encode(hashlib.sha256(source.encode()).digest()).decode() + "'"


def main():
    build.prepare_ui()
    template = (build.UI / 'index.html').read_text(encoding='utf8')
    files = re.findall(r'<script defer src="([\w.-]+)"></script>', template)
    assert 'host.js' in files and files[-1] == 'app.js'
    scripts = [(build.UI / name).read_text(encoding='utf8') for name in files if name != 'host.js']
    demo = (build.BASE / 'preview/demo.js').read_text(encoding='utf8')
    scripts.append((build.BASE / 'preview/catalog.js').read_text(encoding='utf8'))
    scripts.append(demo.replace('AUDIO_DATA', data('guide.m4a', 'audio/mp4')))
    js = '\n'.join(scripts).replace("'reverb.svg'", "'" + data('reverb.svg', 'image/svg+xml') + "'")
    assert '</script' not in js.lower()
    css = (build.UI / 'style.css').read_text(encoding='utf8') + """
#demo { background:var(--chosen);text-align:center;font-size:12px;padding:3px 8px;color:var(--accent) }
#demo button { text-decoration:underline;padding:4px 6px }
.player { min-height:calc(100vh - 95px) }
"""
    html = re.sub(r'<script defer src="[^"]+"></script>\n', '', template)
    html = html.replace('src="reverb.svg"', 'src="' + data('reverb.svg', 'image/svg+xml') + '"')
    html = html.replace('<link rel="stylesheet" href="style.css">', '<style>' + css + '</style>')
    html = html.replace('<body>', '''<body>
<div id="demo">离线体验 · 仅播放内置引导音频
<button id="demoBili">哔哩哔哩</button><button id="demoCloud">网易云音乐</button>
<button id="demoLyrics">歌词与连播</button><button id="demoOpen">播放器</button><button id="demoRead">逐字稿与笔记</button>
<button id="demoStats">收听时长</button><button id="demoTheme">切换明暗</button></div>''')
    security = (f"default-src 'none'; script-src {policy_hash(js)}; style-src {policy_hash(css)}; "
                "img-src data:; media-src data:; base-uri 'none'; form-action 'none'")
    html = re.sub(r'''content="default-src [^"]+"''', 'content="' + security + '"', html)
    assert security in html
    out = build.BASE / 'dist' / 'Reverb-UI-preview.html'
    out.parent.mkdir(exist_ok=True)
    out.write_text(html.replace('</body>', '<script>' + js + '</script></body>'), encoding='utf8')
    print(out)


if __name__ == '__main__':
    main()
