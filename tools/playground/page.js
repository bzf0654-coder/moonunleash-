let plan='enterprise',now=10;
const labels=['新结算','预览功能','推荐实验'];
const reasons={
  strategy_match:'命中策略',no_match:'未命中策略',dependency_not_satisfied:'父项条件未满足',
  no_strategies:'父项满足，无额外限制',expired:'快照已过期',disabled:'配置已关闭',not_found:'当前配置没有该项'
};
const events={
  10:'在 0 ms 安装有效配置。接下来试试坏配置，观察第 1 代快照能保留多久。',
  50:'提交了损坏的 JSON。SDK 拒绝更新，最近有效快照保持可用。',
  100:'已达到 100 ms 陈旧阈值。旧决定仍可用，同时携带 stale 标志。',
  500:'已达到 500 ms 有效期上限。即使上一代允许访问，三项也都按 expired 关闭。',
  511:'在 510 ms 成功装入回滚配置。第 2 代只保留关闭的新结算，其他两项查询返回 not_found。'
};
function tag(name,text,cls='') {
  const n=document.createElement(name); n.className=cls;n.textContent=text;return n;
}
const samples=Array.from({length:100},(_,i)=>{
  const id='user-'+(i+1);
  const button=tag('button','');
  button.addEventListener('click',safe(()=>{ $('person').value=id;render(); }));
  $('dots').append(button);
  return {id,button};
});
let lastConfig='';
function render() {
  const user=$('person').value.trim(), rollout=Number($('rollout').value);
  write('percent',rollout+'%');write('clock','t = '+now+' ms');
  choose('timeline',now);choose('presets',user);choose('plan',plan);
  const run=id=>JSON.parse(engine.resolveBatch(id,plan,now,rollout));
  const batch=run(user), list=batch.results;
  write('generation','第 '+batch.generation+' 代 · '+(batch.stale?(list[0].reason==='expired'?'已过期':'陈旧'):'有效'));
  $('generation').className='pill'+(batch.stale?' warm':'');
  const rows=list.map((r,i)=>{
    const row=tag('div','','decision'),key=tag('div','');
    key.append(tag('strong',labels[i]),tag('small',r.name));
    const text=i===2&&r.enabled?r.variant+' → '+r.payload:reasons[r.reason]||r.reason;
    row.append(key,tag('div',text,'flag'),tag('span',r.enabled?'开启':'关闭',r.enabled?'pill':'pill off'));
    return row;
  });
  $('outcomes').replaceChildren(...rows);
  const text=now>=500?events[now]:!user?'未提供用户 ID，无法按用户稳定分桶。':plan==='free'?'切换到免费版后，推荐实验的套餐条件不成立，依赖它的预览功能随之关闭。':list[1].enabled?'预览先读到了父项的 treatment。随后直接查询父项仍返回同一变体，预览开放。':list[2].enabled?'当前分到 control。推荐实验已开启，预览所需的 treatment 条件未满足。':'当前用户未进入实验，预览随父项关闭。可提高覆盖率，或选择另一位样本用户。';
  write('verdict',text);
  write('status',events[now]+' 当前开关数 '+batch.count+'，连续失败 '+batch.failures+' 次。');
  write('raw',json({context:{userId:user,plan},rollout,elapsed_ms:now,requested:list.map(r=>r.name),batch}));
  const config=[plan,rollout,now].join('/');
  if(config!==lastConfig) {
    const counts={control:0,treatment:0,disabled:0};
    for (const s of samples) {
      const variant=run(s.id).results[2].variant;
      if(!Object.hasOwn(counts,variant)) throw Error('未知变体');
      counts[variant]++;
      s.button.className=variant;
      s.button.title=s.id+' · '+variant;
      s.button.setAttribute('aria-label',s.button.title);
    }
    $('counts').replaceChildren(...Object.entries(counts).map(([k,v])=>tag('span',(k==='disabled'?'未分配':k)+' '+v,k)));
    lastConfig=config;
  }
  for(const s of samples)s.button.setAttribute('aria-pressed',String(s.id===user));
}
buttons('plan',v=>{plan=v;render()});
buttons('timeline',v=>{now=Number(v);render()});
buttons('presets',v=>{$('person').value=v;render()});
$('person').addEventListener('input',safe(render));
$('rollout').addEventListener('input',safe(render));
$('reset').onclick=safe(()=>{plan='enterprise';now=10;$('person').value='user-2';$('rollout').value='100';render();});
safe(render)();
