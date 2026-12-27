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
let comparison;
const changeLabels={opened:'新增开启',closed:'转为关闭',variant:'变体变化',payload:'内容变化',reason:'仅原因变化',same:'保持不变'};
function changeDisplay() {
  const rows=$('diffRows');
  rows.replaceChildren();
  if(!comparison)return;
  const brief=value=>value.enabled?(value.variant||'开启'):'关闭';
  for(const r of comparison.results) {
    if($('showChanges').checked && r.change==='same')continue;
    const row=tag('div','','decision'), feature=tag('div',''), detail=tag('div','','flag');
    feature.append(tag('strong',r.name),tag('small','样本 '+r.case));
    detail.append(tag('span',brief(r.before)+' → '+brief(r.after)));
    if(r.change==='reason')detail.append(tag('small',r.before.reason+' → '+r.after.reason));
    if(r.payload_changed&&r.change==='variant')detail.append(tag('small','下发内容也已改变'));
    const badge=tag('span',changeLabels[r.change],'pill'+(r.change==='closed'?' warm':r.change==='same'||r.change==='reason'?' off':''));
    row.append(feature,detail,badge);
    rows.append(row);
  }
  if(!rows.childElementCount)rows.append(tag('p','当前样本中的全部决定都保持不变。','note'));
}
function clearReport() {
  comparison=undefined;
  write('diffRaw','');
  $('diffRows').replaceChildren();
  show('diffResult',false);
  write('changeSize',$('changeText').value.length+' / 65,536');
  $('diffState').className='pill off';
  write('diffState','未预检');
  write('diffDescription','输入已修改，请重新运行预检。');
}
function compare() {
  clearReport();
  const response=JSON.parse(engine.compareRollouts($('changeText').value));
  if(!response.ok) {
    $('diffState').className='pill warm';
    write('diffState','输入被拒绝');
    write('diffDescription',response.error);return;
  }
  comparison=response;
  const c=response.counts;
  $('diffState').className='pill';
  write('diffState','已比较 '+response.decisions+' 项');
  write('diffDescription','共 '+response.contexts+' 条上下文，'+response.affected_contexts+' 条的开关、变体或下发内容发生变化。仅原因变化的 '+c.reason+' 项单独列出。');
  $('diffNumbers').replaceChildren(field('新增开启',c.opened,'条决定'),field('转为关闭',c.closed,'条决定'),field('变体或内容',c.variant+c.payload,'开关状态不变'));
  write('diffNote',response.draw_calls?'本次模拟随机抽样 '+response.draw_calls+' 次，固定返回 0.5。请用实际人群另行评估分布。':'本次无需随机抽样。结果仅反映给定上下文。');
  write('diffRaw',json(response));
  show('diffResult',true);
  changeDisplay();
}
function changeExample(kind) {
  const scenario=JSON.parse(engine.sampleChange());
  if(kind==='payload')scenario.after.features[0].strategies[0].parameters.userIds='user-1,user-2';
  if(kind==='invalid')scenario.after.features[0].strategies[0].name='unregistered-rule';
  $('changeText').value=json(scenario);
  $('changeText').scrollTop=0;
  $('showChanges').checked=false;
  choose('cases',kind);
  compare();
}
function openView(view) {
  choose('views',view);show('decisions',view==='rollout');show('comparison',view==='compare');
  if(view==='compare'&&!$('changeText').dataset.ready){
    changeExample('rollout');$('changeText').dataset.ready='yes';
  }
}
buttons('views',openView);buttons('cases',changeExample);
$('runDiff').onclick=safe(compare);
$('showChanges').onchange=safe(changeDisplay);
$('changeText').oninput=safe(()=>{choose('cases','');clearReport()});
$('changeText').onkeydown=safe(event=>{
  if(event.key==='Enter'&&(event.ctrlKey||event.metaKey)){event.preventDefault();compare()}
});
$('downloadDiff').onclick=safe(()=>{
  if(!comparison)return;
  const href=URL.createObjectURL(new Blob([json(comparison)+'\n'],{type:'application/json'}));
  const a=document.createElement('a');a.download='rollout-diff.json';a.href=href;a.click();
  setTimeout(()=>URL.revokeObjectURL(href),1000);
});
$('reset').onclick=safe(()=>{
  plan='enterprise';now=10;$('person').value='user-2';$('rollout').value='100';
  $('changeText').value='';delete $('changeText').dataset.ready;
  clearReport();openView('rollout');render();
});
safe(()=>{openView('rollout');render()})();
