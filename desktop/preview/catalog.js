// Illustrative metadata only. Never requests media or creates a website session.
function sampleCatalog({op,fields}) {
  const creators=['海岸观察室','林间电台','慢速城市','风物志','轻舟工作室'];
  const videos=['海风从哪里来？沿着潮汐散步','声音日记 · 一场山间的雨','沿河漫游，黄昏的街角',
    '寻访旧城里的手艺人','在家搭一间小小的录音室'].map((title,i)=>({
    title,bvid:'BV'+String(1000000001+i),owner:{name:creators[i],mid:750+i},duration:1300+93*i,
    desc:'这是一条离线示例，可以体验分 P 选择、收藏和 UP 主入口。',
    pages:['出发','沿途的声音','写在最后'].map((part,j)=>({page:j+1,part,duration:325+j*58}))
  }));
  const artists=['星野来信','云层之间','湖畔三重奏','远山','散步的人'].map((name,i)=>({id:300+i,name}));
  const songs=['天亮前的车站','松针与露水','午后慢行','屋檐听雨','小岛来信','十月的林荫道','晚风停靠'].map((name,i)=>
    ({name,id:100+i,dt:192000+7000*i,ar:[artists[i%5]]}));
  const playlists=['通勤 · 清晨的第一班车','专注 · 午后书房','晚安 · 安静的夜航'].map((name,i)=>
    ({name,id:600+i,creator:artists[i],trackIds:songs.map(({id})=>({id}))}));
  const filter=items=>items.filter(e=>matches(fields.s||'',e.name,...(e.ar||[]).map(a=>a.name)));
  const sample={
    uploads:{code:0,data:{list:{vlist:videos.filter(e=>String(e.owner.mid)===fields.mid)},page:{count:1}}},
    ranking:{code:0,data:{list:videos}},
    videos:{code:0,data:{result:fields.search_type==='bili_user'?creators.map((uname,i)=>({mid:750+i,uname})):
      videos.filter(v=>matches(fields.keyword||'',v.title,v.owner.name))}},
    video:{code:0,data:videos.find(v=>v.bvid===fields.bvid)||videos[0]},
    songs:{code:200,result:{songs:filter(songs),artists:filter(artists),playlists:filter(playlists)}},
    tags:{code:200,categories:{0:'风格',1:'场景'},sub:['流行','民谣','古典','爵士','清晨','旅行','学习','夜晚'].map((name,i)=>({category:i<4?0:1,name}))},
    recommendedLists:{code:200,result:playlists},
    selections:{code:200,playlists},
    collection:{code:200,playlist:playlists.find(p=>String(p.id)===fields.id)},
    details:{code:200,songs}
  };
  return sample[op];
}
