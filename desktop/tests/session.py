"""Synthetic QR replies and separate processes in a disposable keyring. No provider traffic."""
import json
import sys
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "linux"))
from login import Login, verification_url
from sessions import SCOPES, Sessions

vault = Sessions(Path.home())
login = Login(vault)


def send(cmd):
    return login.run(json.dumps(dict(provider=name, cmd=cmd)))


for name, (cookie, _, _) in SCOPES.items():
    marker = "test-" + name + "-sample"
    if sys.argv[1] == "save":
        key = 'fixture123'
        bili = name == 'bilibili'
        challenge = dict(qrcode_key=key, url='https://account.bilibili.com/login?key=' + key) if bili else dict(unikey=key)
        header = f'{cookie}={marker}; Max-Age=90; Path=/; Secure'
        replies = [(challenge, []), (challenge, [] if bili else ['NMTID=first; Path=/; Secure']),
                   (dict(code=86101 if bili else '801'), [] if bili else ['NMTID=second; Path=/']),
                   (dict(code=86090 if bili else 802), []),
                   (dict(code=0), [header]) if bili else (dict(code=803, cookie='MUSIC_U=deleted; Max-Age=0, ' + header + ', another=test; Max-Age=0'), [])]
        with patch('login.request', side_effect=replies) as request:
            assert key in send('begin')
            assert send('cancel') == 'ok' and send('poll') == 'expired'
            assert key in send('begin')
            assert send('poll') == 'waiting' and send('poll') == 'confirm'
            assert request.call_args_list[2].args[2] == (None if bili else 'first')
            assert request.call_args_list[3].args[2] == (None if bili else 'second')
            assert vault.read(name) is None
            assert send('poll') == 'saved' and send('poll') == 'expired'
        assert marker not in vault.path(name).read_text()
        if not bili:
            with patch('login.request', side_effect=[(challenge, []), (dict(code=8821), [])]):
                assert key in send('begin')
                assert send('poll') == 'verify-phone' and vault.read(name) == marker
            device = vault.device_id()
            assert len(device) == 52 and Sessions(Path.home()).device_id() == device
            target = 'https://qa-yyy.igame.163.com/anquanhuanjingfengxian'
            assert verification_url(dict(redirectUrl=target.replace('.com/', '.com.example/'))) is None
            with patch('login.request', side_effect=[(dict(code=8821,redirectUrl=target), []),
                                                      (dict(code=803), [header])]) as req:
                assert send('poll') == 'verify-site' and login.verification() == target
                assert send('poll') == 'saved' and login.verification() is None
                assert all(c.args[3] == device and c.args[1] == key for c in req.call_args_list)
            with patch('login.request', return_value=(dict(code=8821), [])):
                assert send('begin') == 'official-login' and send('poll') == 'expired'
    else:
        assert vault.read(name) == marker
        vault.forget(name)
        assert vault.read(name) is None
        print(name, "QR and Linux protected session round trip passed")
