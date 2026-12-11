(() => {
  const main = () => document.querySelector('#main');
  let originalHTML = '';
  let state = null;
  const readStats = () => {
    try { return JSON.parse(localStorage.getItem('studyhub-scale-factors-practice') || '{"attempts":0,"correct":0,"streak":0,"best":0}'); }
    catch { return {attempts:0,correct:0,streak:0,best:0}; }
  };
  const saveStats = () => localStorage.setItem('studyhub-scale-factors-practice', JSON.stringify(state.stats));
  const fmt = n => Number(Math.round(n*100)/100).toLocaleString('en-CA',{maximumFractionDigits:2});
  const esc = s => String(s).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
  function question(skill) {
    const f=[2,3,4,0.5,1.5,0.25,2.5][Math.floor(Math.random()*7)];
    const o=[2,3,4,5,6,8,10,12][Math.floor(Math.random()*8)];
    const n=Math.round(o*f*100)/100;
    const k=skill==='mixed'?['factor','new','original'][Math.floor(Math.random()*3)]:skill;
    if(k==='factor') return {kind:k,original:o,scaled:n,scale:f,answer:f,unit:'×',prompt:'A drawing has a side that is '+fmt(n)+' cm long. The matching side on the original shape is '+fmt(o)+' cm. What is the scale factor from the original to the drawing?',hint:'Divide the drawing measurement by the original measurement.',steps:['Scale factor = drawing length ÷ original length',fmt(n)+' ÷ '+fmt(o)+' = '+fmt(f),'The scale factor is '+fmt(f)+'.']};
    if(k==='new') return {kind:k,original:o,scaled:n,scale:f,answer:n,unit:'cm',prompt:'A rectangle has a side that is '+fmt(o)+' cm long. It is enlarged or reduced by a scale factor of '+fmt(f)+'. How long is the matching side in the new rectangle?',hint:'Multiply the original length by the scale factor.',steps:['New length = original length × scale factor',fmt(o)+' × '+fmt(f)+' = '+fmt(n),'The new side is '+fmt(n)+' cm.']};
    return {kind:k,original:o,scaled:n,scale:f,answer:o,unit:'cm',prompt:'A scaled drawing has a side that is '+fmt(n)+' cm long. Its scale factor is '+fmt(f)+'. What was the matching side length on the original shape?',hint:'Divide the scaled length by the scale factor.',steps:['Original length = scaled length ÷ scale factor',fmt(n)+' ÷ '+fmt(f)+' = '+fmt(o),'The original side is '+fmt(o)+' cm.']};
  }
  function menu() {
    const skills=[['factor','Find the scale factor','Compare two matching side lengths.'],['new','Find a new length','Multiply by the scale factor.'],['original','Find the original length','Work backwards using division.'],['mixed','Mixed practice','A mix of all three skills.']];
    return '<div class="sf-wrap"><div class="sf-heading"><small>MATH 9 · SKILL PRACTICE</small><h1>Scale Factors</h1><p>Choose a skill to start. Get instant feedback and learn from each answer.</p></div><div class="sf-skills">'+skills.map(x=>'<button class="sf-skill" data-sf="start" data-skill="'+x[0]+'"><b>'+x[1]+'</b><small>'+x[2]+'</small><span>Start practice →</span></button>').join('')+'</div><div class="sf-bottom">Your practice stats are saved on this device.</div><button class="sf-back" data-sf="back">← Back to Math 9</button></div>';
  }
  function render() {
    const q=state.q,s=state.stats,done=state.done;
    const names={factor:'Find the scale factor',new:'Find a new length',original:'Find the original length',mixed:'Mixed practice'};
    let h='<div class="sf-wrap"><div class="sf-practice-top"><div><small>MATH 9 · SCALE FACTORS</small><h1>'+names[state.skill]+'</h1><span class="sf-level">Level '+state.level+'</span></div><div class="sf-score"><b>'+s.correct+'</b><small>Correct</small></div><div class="sf-score"><b>'+s.streak+'</b><small>Streak</small></div></div>';
    h+='<div class="sf-progress"><div><span>Session progress</span><b>'+state.sessionCorrect+' correct this round</b></div><div class="bar"><i style="width:'+Math.min(100,state.sessionCorrect*10)+'%"></i></div></div>';
    h+='<article class="sf-card"><div class="sf-qmeta"><span>Question '+(state.sessionAttempts+1)+'</span><span>Level '+state.level+'</span></div><h2>'+q.prompt+'</h2><div class="sf-visual"><div><small>ORIGINAL</small><b>'+fmt(q.original)+' cm</b></div><span>→</span><div><small>'+(q.kind==='factor'?'SCALED DRAWING':'SCALE FACTOR')+'</small><b>'+(q.kind==='factor'?fmt(q.scaled)+' cm':'× '+fmt(q.scale))+'</b></div></div><label for="sf-answer">Your answer <small>'+(q.unit==='×'?'Enter the scale factor':'Enter the length in centimetres')+'</small></label><div class="sf-answer-row"><input id="sf-answer" type="number" inputmode="decimal" step="any" placeholder="Type your answer" '+(done?'disabled':'')+'><span>'+q.unit+'</span><button class="primary" data-sf="check" '+(done?'disabled':'')+'>Check</button></div>';
    if(state.hint&&!done) h+='<div class="sf-hint"><b>Hint</b><p>'+q.hint+'</p></div>';
    if(done) h+='<div class="sf-feedback '+(state.correctNow?'good':'bad')+'"><h3>'+(state.correctNow?'Correct!':'Not quite. Keep going!')+'</h3><p>'+(state.correctNow?'Nice work.':'Correct answer: '+fmt(q.answer)+' '+q.unit)+'</p><div class="sf-steps"><b>How to solve it</b>'+q.steps.map((x,i)=>'<p>'+(i+1)+'. '+x+'</p>').join('')+'</div><button class="primary" data-sf="next">Next question →</button></div>';
    h+='<div class="sf-actions">'+(!done?'<button data-sf="hint">'+(state.hint?'Hide hint':'Show hint')+'</button>':'')+'<button data-sf="menu">Choose another skill</button></div></article><div class="sf-bottom"><span>Best streak: '+s.best+'</span><span>'+s.attempts+' total attempts</span></div></div>';
    main().innerHTML=h;
  }
  function start(skill) {
    state={skill,level:1,q:question(skill),done:false,hint:false,sessionAttempts:0,sessionCorrect:0,correctNow:false,stats:readStats()};
    render();
  }
  function check() {
    if(!state||state.done)return;
    const input=document.querySelector('#sf-answer'),v=input?.value.trim();
    if(v===''||!Number.isFinite(Number(v))){input?.focus();return;}
    const yes=Math.abs(Number(v)-state.q.answer)<=0.011;
    state.done=true;state.correctNow=yes;state.sessionAttempts++;state.stats.attempts++;
    if(yes){state.sessionCorrect++;state.stats.correct++;state.stats.streak++;state.stats.best=Math.max(state.stats.best,state.stats.streak);state.level=Math.min(5,1+Math.floor(state.sessionCorrect/3));}
    else state.stats.streak=0;
    saveStats();render();
  }
  function addEntry() {
    const m=main();if(!m||m.querySelector('.sf-entry'))return;
    const h=[...m.querySelectorAll('h1')].find(x=>x.textContent.trim().toLowerCase()==='math 9');
    if(!h)return;
    const hero=h.closest('.hero');if(!hero)return;
    const card=document.createElement('section');card.className='card sf-entry';
    card.innerHTML='<div><small>MATH 9 · INTERACTIVE PRACTICE</small><h2>Scale Factors</h2><p>Practice similar shapes, enlargements, reductions, and missing side lengths.</p></div><button class="primary" data-sf="launch">Start practicing →</button>';
    hero.insertAdjacentElement('afterend',card);
  }
  document.addEventListener('click',e=>{
    const b=e.target.closest('[data-sf]');if(!b)return;
    const a=b.dataset.sf;
    if(a==='launch'){originalHTML=main().innerHTML;main().innerHTML=menu();}
    if(a==='start')start(b.dataset.skill||'mixed');
    if(a==='check')check();
    if(a==='next'&&state?.done){state.q=question(state.skill);state.done=false;state.hint=false;render();}
    if(a==='hint'&&state&&!state.done){state.hint=!state.hint;render();}
    if(a==='menu')main().innerHTML=menu();
    if(a==='back'){main().innerHTML=originalHTML;addEntry();}
  });
  document.addEventListener('keydown',e=>{if(e.key==='Enter'&&document.querySelector('#sf-answer')){e.preventDefault();check();}});
  const observer=new MutationObserver(addEntry);
  observer.observe(document.querySelector('#app'),{childList:true,subtree:true});
  addEntry();
})();