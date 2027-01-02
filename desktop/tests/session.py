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
        if bili:
            from email.message import Message
            from io import BytesIO
            flow = '1'*32
            def step(cmd, proof='completed'):
                return login.run(json.dumps(dict(provider=name, cmd=cmd, flow=flow, tel='13000000000',
                                                  code='000000',challenge=proof,validate='test-proof',seccode='test-only')))
            def response(code, data=None, save=False, message=''):
                stream=BytesIO(json.dumps(dict(code=code,data=data,message=message)).encode())
                stream.headers=Message()
                if save:
                    stream.headers['Set-Cookie']=header
                return stream
            def start():
                return response(0,dict(geetest=dict(gt='sample',challenge='test-slider'),token='test-token'))
            vault.forget(name)
            with patch('login.build_opener') as opener:
                http=opener.return_value.open
                for message,expected in [('private-test-marker 13000000000',''),('人机验证失败',':slider'),('短信发送过于频繁',':limit')]:
                    http.side_effect=[start(),response(86005,message=message)]
                    assert 'test-slider' in step('sms-begin')
                    assert step('sms-send')=='rejected:86005'+expected
                    assert step('sms-send')=='expired' and step('sms-code')=='expired' and not vault.read(name)
                http.side_effect=[response(0,dict(type='other'))]
                assert step('sms-begin')=='verify-failed'
                http.side_effect=[start()]
                assert 'test-slider' in step('sms-begin')
                assert step('sms-send', '') == step('sms-send', 'bad&field') == 'verify-failed'
                assert step('cancel') == 'ok'
                http.reset_mock()
                http.side_effect=[response(-400),start(),start(),response(-2032),start(),response(0,dict(captcha_key='test-key')),
                                  response(120),response(0,save=True)]
                assert step('sms-begin')=='rejected:-400'
                assert 'test-token' not in step('sms-begin')
                local='http://127.0.0.1:12345/'+'a'*48
                assert login.allow_slider(flow,local) and not login.allow_slider(flow,local+'.invalid')
                assert step('cancel')=='ok' and step('sms-send')=='expired'
                assert 'test-slider' in step('sms-begin') and step('sms-send')=='too-frequent'
                assert step('sms-send')=='expired' and 'sample' in step('sms-begin')
                assert step('sms-send')=='sent' and step('sms-send')=='expired'
                assert step('sms-code')=='wrong-code' and vault.read(name) is None
                assert step('sms-code')=='saved' and vault.read(name)==marker and step('sms-code')=='expired'
                captcha = 'captcha?source=main-fe'
                routes = [captcha,captcha,captcha,'web/sms/send',captcha,'web/sms/send','web/login/sms','web/login/sms']
                assert [call.args[0].full_url for call in http.call_args_list] == [
                    'https://passport.bilibili.com/x/passport-login/' + path for path in routes]
                for invocation in http.call_args_list:
                    req=invocation.args[0]
                    assert req.host=='passport.bilibili.com' and not req.has_header('Cookie')
                    assert req.get_header('Referer')=='https://passport.bilibili.com/login'
                    assert '13000000000' not in req.full_url
                    if req.data:
                        from urllib.parse import parse_qsl
                        assert req.get_method()=='POST'
                        fields = parse_qsl(req.data.decode(), keep_blank_values=True, strict_parsing=True)
                        expected = dict(cid='86', tel='13000000000', source='main_web', go_url='')
                        if req.full_url.endswith('/sms/send'):
                            expected.update(token='test-token', challenge='completed', validate='test-proof', seccode='test-only')
                        else:
                            expected.update(captcha_key='test-key', code='000000')
                        assert sorted(fields) == sorted(expected.items())
            print('Bilibili SMS native flow, cancellation, retry and session passed')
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
