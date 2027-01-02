// Use the separate settings window. Escape is sent by smoke.py to the OS window.
(async()=>{
  const stage='ARTICLE_STAGE';
  const pause=()=>new Promise(resolve=>setTimeout(resolve,70));
  const check=(ok,msg)=>{if(!ok)throw Error(msg);};
  try {
    for(let n=0;n<100&&!$('.tile');n++)await pause();
    check($('.tile'),'load');
    state.prefs.language='zh-Hans';
    state.prefs.theme='light';
    localize();
    for(const id of locales){
      state.prefs.language=id;
      localize();
      for(const page of ['aboutApp','licenseTitle']){
        const article=settingsArticle(page);
        if(page==='aboutApp'){
          check(article.lines.slice(-3).map(l=>l.text).join()===
            [t('aboutIcon'),t('sourceNote'),t('aboutPrivacy')].join() && t('sourceNote').includes('RSS'),'design '+id);
          const features=article.lines.filter(l=>l.text.startsWith('· ')).map(l=>l.text);
          check(new Set(features).size===20 && features[1].includes('RSS') &&
            features[2].includes('BV') && features[8].includes('Audius') &&
            features[5].includes('DLNA') && features[13].includes('Markdown'),'feature order '+id);
        }else{
          const components=article.lines.filter(l=>l.detail);
          check(components.length===4 && components.every(l=>l.style==='entry' && !l.text.includes(' · ')) &&
            components.at(-1).detail==='MIT','component captions '+id);
          const sources=article.lines.findIndex(l=>l.text===t('contentSources'));
          check(sources>0 && article.lines[sources+1].style==='caption' &&
            article.lines[sources+1].text.includes('RSS') && article.lines.slice(sources+2).length===6,'sources '+id);
        }
        check(article.lines.every(l=>l.text && !l.text.includes('%@') && !/\b(Mac|macOS|AppKit|AVFoundation)\b/.test(l.text)),
          'translation '+id);
      }
    }
    state.prefs.language='zh-Hans';
    localize();
    go('discover');
    const root=preferenceModel().form.groups.at(-1).rows;
    check(root.map(r=>r.key).join()==='action.aboutApp,action.privacyTitle,action.licenseTitle,versionLabel','order');
    check(root.at(-1).value===desktopVersion(),'version');
    check(await settings()==='opened','settings');
    preferenceEvent({key:'action.consentTitle'});
    check(sheet.open && !preferencesOpen && sheet.querySelector('[data-action=clear]') &&
      sheet.querySelectorAll('p').map(p=>p.textContent).join()===
      $('#consentCopy').querySelectorAll('p[data-i]').filter(p=>p.dataset.i!=='consentNote').map(p=>p.textContent).join(),
      'offline summary');
    sheet.close();
    check(await settings()==='opened','settings after summary');
    const host=call;
    let opened=0;
    call=async(op,data='')=>{
      if(op!=='privacyPolicy'||data!=='')throw Error('unexpected '+op);
      opened++;
    };
    preferenceEvent({key:'action.privacyTitle'});
    await pause();
    call=host;
    check(opened===1 && preferencesOpen && !sheet.open && !settingsPage && root[1].hint===t('policyHint'),'policy');
    preferenceEvent({key:'action.aboutApp'});
    check(await settings()==='updated' && settingsPage==='aboutApp','about');
    document.title='TEST-ARTICLE-BACK';
    for(let n=0;n<120&&settingsPage;n++)await pause();
    check(preferencesOpen && !settingsPage && !navEditor,'escape');
    document.title='TEST-WAIT-article';
    preferenceEvent({key:stage==='about'?'action.aboutApp':'action.licenseTitle'});
    check(await settings()==='updated','open');
    const article=preferenceModel().form.article;
    const text=article.lines.map(l=>l.text).join(' ');
    check(!/undefined|AppKit|AVFoundation/.test(text),'platform');
    check(stage==='about'?text.includes(desktopVersion()):text.includes(process.platform==='win32'?'Windows Forms':'GTK 3'),'content');
    await pause();
    document.title='TEST-PASS '+stage;
  }catch(error){document.title='TEST-FAIL '+stage+' '+error.message;}
})();
