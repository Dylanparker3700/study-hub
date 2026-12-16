import { URL, KEY } from './config.js';

const base = URL.replace(/\/$/, '');
const tiers = [{name:'Unranked',min:0,next:200},{name:'Bronze',min:200,next:500},{name:'Silver',min:500,next:900},{name:'Gold',min:900,next:1400},{name:'Platinum',min:1400,next:2000},{name:'Diamond',min:2000,next:null}];
const $ = s => document.querySelector(s);
function token(){
  // Study Hub persists signed-in sessions in localStorage; check it first.
  // Keep sessionStorage as a fallback for older/temporary sessions.
  for(const store of [localStorage,sessionStorage]){
    for(const k of Object.keys(store)){
      if(k.startsWith('studyhub-v4-')){
        try{const v=JSON.parse(store.getItem(k)||'{}');if(v.access_token)return v.access_token}catch{}
      }
    }
  }
  return '';
}
function openDialog(html){
 const d=$('#dialog');if(!d)return;d.innerHTML=html;if(!d.open)d.showModal();
}
function makeButton(label,action){const b=document.createElement('button');b.type='button';b.textContent=label;b.dataset.shOpen=action;return b}
function addTools(){
 if(!$('#sh-tools')){
  const dock=document.createElement('div');dock.id='sh-tools';dock.className='sh-tools';
  dock.append(makeButton('Calculator','calculator'),makeButton("What's new",'changelog'),makeButton('Report issue','bug'));
  document.body.append(dock);
 }
 if(!$('#sh-calculator')){
  const c=document.createElement('section');c.id='sh-calculator';c.className='sh-calculator';c.hidden=true;c.setAttribute('role','dialog');c.setAttribute('aria-label','Calculator');
  c.innerHTML='<div class="sh-calc-head"><b>Calculator</b><button type="button" data-key="close" aria-label="Close">×</button></div><input id="sh-calc-display" class="sh-calc-display" inputmode="decimal" autocomplete="off" placeholder="0" aria-label="Expression"><div class="sh-calc-grid">'+[['C','clear'],['⌫','back'],['÷','/'],['×','*'],['7','7'],['8','8'],['9','9'],['−','-'],['4','4'],['5','5'],['6','6'],['+','+'],['1','1'],['2','2'],['3','3'],['=','='],['0','0'],['.','.'],['Enter','enter'],['Close','close']].map(x=>'<button type="button" data-key="'+x[1]+'">'+x[0]+'</button>').join('')+'</div><small>Use the mouse, number row, number pad, + − × ÷, decimal, Enter or =.</small>';
  document.body.append(c);
 }
}
function evaluateMath(input){
 const s=String(input).replace(/\s/g,'');if(!s||!/^[0-9.+*/-]+$/.test(s))throw Error('Enter a valid expression.');
 const t=s.match(/(?:\d+\.?\d*|\.\d+|[+\-*/])/g)||[];if(t.join('')!==s)throw Error('Check the expression.');let i=0;
 const atom=()=>{let sign=1;while(t[i]==='+'||t[i]==='-'){if(t[i++]==='-')sign=-sign}const v=t[i++];if(!v||!/^(\d+\.?\d*|\.\d+)$/.test(v))throw Error('Check the expression.');return sign*Number(v)};
 const term=()=>{let n=atom();while(t[i]==='*'||t[i]==='/'){const op=t[i++],v=atom();if(op==='/'&&v===0)throw Error('Cannot divide by zero.');n=op==='*'?n*v:n/v}return n};
 let n=term();while(t[i]==='+'||t[i]==='-'){const op=t[i++],v=term();n=op==='+'?n+v:n-v}if(i!==t.length||!Number.isFinite(n))throw Error('Check the expression.');return Number(n.toPrecision(12));
}
function calcKey(k){
 const d=$('#sh-calc-display');if(!d)return;
 if(k==='close'){$('#sh-calculator').hidden=true;return}
 if(k==='clear'){d.value='';d.focus();return}if(k==='back'){d.value=d.value.slice(0,-1);d.focus();return}
 if(k==='enter'||k==='='){try{d.value=String(evaluateMath(d.value));d.focus()}catch(e){d.setCustomValidity(e.message);d.reportValidity();d.setCustomValidity('')}return}
 if(/^[0-9.+*/-]$/.test(k)){d.value+=k;d.focus()}
}
function changeLog(){
 openDialog('<div class="sh-release"><div class="row"><div><small class="muted">CURRENT BETA</small><h2>Study Hub 0.1.11</h2></div><span class="pill gold">BETA</span></div><article class="sh-release-item"><b>0.1.11 · December 14, 2026</b><ul><li>Multiple-choice is now the default quiz format; True/False mixing is optional and off by default.</li><li>Duplicate answer choices are removed before a quiz starts.</li><li>Questions with too few unique choices or a missing correct answer are flagged instead of silently shown incorrectly. The lynx food-chain question was also corrected so only one choice ends with the lynx.</li></ul></article><article class="sh-release-item"><b>0.1.10 · December 11, 2026</b><ul><li>Reworded answer choices in 19 flagged practice questions so the correct answer is not automatically the longest.</li><li>Added an admin action to apply those answer fixes to the Supabase question bank.</li><li>Added interactive question previews.</li></ul></article><article class="sh-release-item"><b>0.1.9 · December 11, 2026</b><ul><li>Added admin controls to hide unfinished student-facing sections.</li><li>Added a student announcement editor and dismissible announcements.</li></ul></article><article class="sh-release-item"><b>0.1.8 · December 11, 2026</b><ul><li>Added optional True/False questions to Math and Science quizzes.</li><li>Updated 1v1 battles to use multiple choice when choices are available.</li></ul></article><article class="sh-release-item"><b>0.1.7 · December 11, 2026</b><ul><li>Added a calculator, rank progress, release notes, issue reporting, administrator alerts and profile close button.</li></ul></article><article class="sh-release-item"><b>0.1.6 · December 11, 2026</b><ul><li>Added Math 9 Scale Factors practice with hints, worked steps, levels and streaks.</li></ul></article><div class="notice"><b>Planned 1.0.0 release</b><p>September 1, 2027 (tentative). This target may move if beta testing finds issues.</p></div></div>');
}
async function sendAlert(kind,message,details=''){
 const access=token();if(!access)throw Error('Sign in before sending an administrator alert.');
 const res=await fetch(base+'/functions/v1/studyhub-alert',{method:'POST',headers:{apikey:KEY,Authorization:'Bearer '+access,'Content-Type':'application/json'},body:JSON.stringify({kind,message,details,page:location.hash||document.title,version:'0.1.11'})});
 const data=await res.json().catch(()=>({}));if(!res.ok)throw Error(data.error||'Telegram alerts are not configured yet.');return data;
}
function reportIssue(){
 openDialog('<h2>Report a bug or issue</h2><p class="muted">Explain what happened. Do not include passwords or private information.</p><form id="sh-bug-form"><label>Type<select name="kind"><option value="bug">Bug</option><option value="content">Incorrect question or answer</option><option value="idea">Suggestion</option><option value="other">Other issue</option></select></label><label>Details<textarea name="message" required maxlength="1200" rows="5"></textarea></label><div class="actions"><button type="button" data-action="close-dialog">Cancel</button><button class="primary">Send report</button></div></form>');
 const f=$('#sh-bug-form');if(f)f.onsubmit=async e=>{e.preventDefault();const b=f.querySelector('button[type=submit]');b.disabled=true;try{await sendAlert(f.elements.kind.value,f.elements.message.value);$('#dialog').close();alertToast('Report sent to administrator.')}catch(err){b.disabled=false;alertToast(err.message,true)}};
}
function alertToast(message,error=false){const el=$('#toast');if(!el)return;el.textContent=message;el.className='visible'+(error?' error':'');}
function addAlertButton(el,details){
 if(!el||el.querySelector('[data-sh-alert]'))return;
 const b=document.createElement('button');b.type='button';b.className='sh-alert-button';b.dataset.shAlert='';b.textContent='Alert administrator';b.addEventListener('click',async()=>{b.disabled=true;try{await sendAlert('error','Study Hub error message',details||el.textContent);b.textContent='Sent';}catch(e){b.disabled=false;b.textContent='Setup needed';alertToast(e.message,true)}});el.append(' ',b);
}
function applySiteControls(detail){
 const main=$('#main'),controls=detail?.siteControls||{},features=controls.features||{};
 const calcButton=document.querySelector('#sh-tools [data-sh-open="calculator"]');
 if(calcButton)calcButton.hidden=!(detail?.page==='quiz'&&detail?.isMathQuiz===true);
 const calcPanel=$('#sh-calculator');if(calcPanel&&!(detail?.page==='quiz'&&detail?.isMathQuiz===true))calcPanel.hidden=true;
 const rules=[['current','current'],['past','past'],['leaders','leaders'],['battle','battle'],['flash','choose-flash'],['rewards','rewards'],['progress','progress'],['battlepass','battlepass']];
 rules.forEach(([key,action])=>{if(features[key]===false)document.querySelectorAll('[data-action="'+action+'"]').forEach(x=>x.hidden=true)});
 if(features.classes===false)document.querySelectorAll('[data-action^="class:"]').forEach(x=>x.hidden=true);
 if(features.custom_pages===false)document.querySelectorAll('[data-action^="custom-page:"]').forEach(x=>x.hidden=true);
 const a=controls.announcement;
 if(main&&a?.id&&a.message&&!localStorage.getItem('studyhub-announcement-dismissed-'+a.id)&&!main.querySelector('.sh-announcement')){
  const box=document.createElement('section');box.className='sh-announcement';const copy=document.createElement('div');copy.className='sh-announcement-copy';const title=document.createElement('b');title.textContent=a.title||'Study Hub update';const message=document.createElement('p');message.textContent=a.message;copy.append(title,message);const close=document.createElement('button');close.type='button';close.textContent='×';close.setAttribute('aria-label','Dismiss announcement');close.addEventListener('click',()=>{localStorage.setItem('studyhub-announcement-dismissed-'+a.id,'yes');box.remove()});box.append(copy,close);main.prepend(box);
 }
}
function rankCard(detail){
 const p=detail&&detail.profile,main=$('#main');if(!p||!main||!['current','progress','rewards'].includes(detail.page)||main.querySelector('.sh-rank-progress'))return;
 const xp=Math.max(0,Number(p.points)||0),r=[...tiers].reverse().find(x=>xp>=x.min)||tiers[0],next=tiers.find(x=>x.min>xp),pct=next?Math.min(100,Math.max(0,(xp-r.min)/(next.min-r.min)*100)):100;
 const card=document.createElement('section');card.className='sh-rank-progress';card.innerHTML='<div class="row"><div><small>YOUR CURRENT RANK</small><br><b>'+r.name+'</b></div><b>'+xp.toLocaleString()+' XP</b></div><div class="bar"><i style="width:'+pct+'%"></i></div><div class="row"><small>'+(next?(next.min-xp).toLocaleString()+' XP until '+next.name:'Highest rank reached')+'</small><button type="button" data-action="rewards">View rank rewards</button></div>';
 const hero=main.querySelector('.hero');if(hero)hero.after(card);else main.prepend(card);
}
document.addEventListener('click',e=>{
 const b=e.target.closest('[data-sh-open]');if(b){if(b.dataset.shOpen==='calculator'){$('#sh-calculator').hidden=false;$('#sh-calc-display').focus()}else if(b.dataset.shOpen==='changelog')changeLog();else if(b.dataset.shOpen==='bug')reportIssue();return}
 const k=e.target.closest('[data-key]');if(k)calcKey(k.dataset.key);
});
document.addEventListener('keydown',e=>{
 const c=$('#sh-calculator');if(!c||c.hidden)return;
 if(/^[0-9]$/.test(e.key)||['+','-','*','/','.'].includes(e.key)){e.preventDefault();calcKey(e.key)}
 else if(e.key==='Enter'||e.key==='='){e.preventDefault();calcKey('=')}
 else if(e.key==='Backspace'){e.preventDefault();calcKey('back')}
 else if(e.key==='Escape')calcKey('close');
});
window.addEventListener('studyhub:render',e=>{addTools();rankCard(e.detail);applySiteControls(e.detail)});
window.addEventListener('studyhub:question-report',e=>{const d=e.detail||{};sendAlert('question_report','Question reported: '+d.qid,d.reason||'').catch(err=>console.warn(err.message))});
const observer=new MutationObserver(()=>{
 const t=$('#toast');if(t&&t.classList.contains('error')&&t.classList.contains('visible'))addAlertButton(t,t.textContent);
 const d=$('#dialog');if(d&&d.open&&d.querySelector('.social-profile-modal')&&!d.querySelector('.sh-profile-close')){
  const b=document.createElement('button');b.type='button';b.className='sh-profile-close';b.textContent='×';b.setAttribute('aria-label','Close profile');b.addEventListener('click',()=>d.close());d.querySelector('.social-profile-modal').prepend(b);
 }
 document.querySelectorAll('#main .notice.error').forEach(x=>addAlertButton(x,x.textContent));
 document.querySelectorAll('#app .authcard').forEach(x=>{const t=x.textContent.toLowerCase();if(t.includes('could not start')||t.includes('could not load')||t.includes('unable to load'))addAlertButton(x,x.textContent)});
});
observer.observe(document.body,{childList:true,subtree:true,attributes:true,attributeFilter:['class','open']});
addTools();
