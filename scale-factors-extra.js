(() => {
  let calculatorOpen = false;
  let calcExpression = '';
  let activeAnswerSelector = '#sf-answer';
  const fmt = n => Number(Number(n).toFixed(8)).toString();
  const esc = s => String(s).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
  function calculate() {
    const raw=calcExpression.replace(/\s/g,'');
    if(!raw)return null;
    const tokens=raw.match(/(?:\d+(?:\.\d*)?|\.\d+|[+\-*/()])/g)||[];
    if(tokens.join('')!==raw)return null;
    const out=[],ops=[];let needValue=true;
    const prec={'+':1,'-':1,'*':2,'/':2,'neg':3};
    for(const t of tokens){
      if(/^(?:\d+(?:\.\d*)?|\.\d+)$/.test(t)){if(!needValue)return null;out.push(Number(t));needValue=false;}
      else if(t==='('){if(!needValue)return null;ops.push(t);needValue=true;}
      else if(t===')'){if(needValue)return null;while(ops.length&&ops.at(-1)!=='(')out.push(ops.pop());if(!ops.length)return null;ops.pop();needValue=false;}
      else{const op=needValue&&t==='-'?'neg':t;if(needValue&&op!=='neg')return null;while(ops.length&&ops.at(-1)!=='('&&(prec[ops.at(-1)]>prec[op]||(prec[ops.at(-1)]===prec[op]&&op!=='neg')))out.push(ops.pop());ops.push(op);needValue=true;}
    }
    if(needValue)return null;
    while(ops.length){const op=ops.pop();if(op==='(')return null;out.push(op);}
    const vals=[];
    for(const t of out){if(typeof t==='number')vals.push(t);else if(t==='neg'){if(!vals.length)return null;vals.push(-vals.pop());}else{if(vals.length<2)return null;const b=vals.pop(),a=vals.pop();if(t==='/'&&b===0)return null;vals.push(t==='+'?a+b:t==='-'?a-b:t==='*'?a*b:a/b);}}
    return vals.length===1&&Number.isFinite(vals[0])?vals[0]:null;
  }
  function calcMarkup(){
    const keys=['7','8','9','/','4','5','6','*','1','2','3','-','0','.','⌫','+','C','='];
    const v=calculate();
    return '<div class="sfx-calculator"><div class="sfx-calc-top"><b>Calculator</b><small>Use your keyboard or click</small></div><input class="sfx-display" value="'+esc(calcExpression)+'" readonly aria-label="Calculator display"><div class="sfx-keys">'+keys.map(k=>'<button type="button" data-sfx-calc="'+k+'" '+(k==='='?'class="primary"':'')+'>'+k+'</button>').join('')+'</div><div class="sfx-calc-bottom"><b>'+(v===null?'':'= '+fmt(v))+'</b><button type="button" class="small" data-sfx="use-result" '+(v===null?'disabled':'')+'>Use result</button></div></div>';
  }
  function refreshCalc(){
    const old=document.querySelector('.sfx-calculator');
    if(old)old.outerHTML=calculatorOpen?calcMarkup():'';
    const toggle=document.querySelector('.sfx-calc-toggle');
    if(toggle)toggle.textContent=calculatorOpen?'Hide calculator':'Use calculator';
  }
  function addCalculator(){
    const row=document.querySelector('#main .sf-answer-row');
    if(!row||document.querySelector('#main .sfx-calc-area'))return;
    calculatorOpen=false;calcExpression='';
    const wrap=document.createElement('div');wrap.className='sfx-calc-area';
    const button=document.createElement('button');button.type='button';button.className='sfx-calc-toggle';button.textContent='Use calculator';button.dataset.sfx='toggle-calculator';
    row.insertAdjacentElement('afterend',wrap);
    wrap.appendChild(button);
  }
  const graphSvg = '<svg class="sfx-graph" viewBox="0 0 520 365" role="img" aria-label="Coordinate graph with triangle LMN and its dilation L prime M prime N prime"><rect width="520" height="365" rx="10" fill="#fff"/><g stroke="#c8c8ce" stroke-width="1">';
  let grid='';
  const X=x=>60+(x+5)*28,Y=y=>180-y*15;
  for(let x=-5;x<=10;x++)grid+='<line x1="'+X(x)+'" y1="30" x2="'+X(x)+'" y2="330"/><text x="'+X(x)+'" y="348" text-anchor="middle" font-size="10" fill="#555" stroke="none">'+x+'</text>';
  for(let y=-10;y<=10;y++)grid+='<line x1="60" y1="'+Y(y)+'" x2="480" y2="'+Y(y)+'"/>'+(y%2===0?'<text x="49" y="'+(Y(y)+4)+'" text-anchor="end" font-size="10" fill="#555" stroke="none">'+y+'</text>':'');
  function tri(points,color){return '<polyline points="'+points.map(p=>X(p[0])+','+Y(p[1])).join(' ')+' '+X(points[0][0])+','+Y(points[0][1])+'" fill="'+color+'" fill-opacity=".10" stroke="'+color+'" stroke-width="3"/>'+points.map(p=>'<circle cx="'+X(p[0])+'" cy="'+Y(p[1])+'" r="4" fill="'+color+'"/>').join('');}
  const graph = graphSvg+grid+'</g><line x1="'+X(0)+'" y1="20" x2="'+X(0)+'" y2="340" stroke="#777" stroke-width="2"/><line x1="45" y1="'+Y(0)+'" x2="490" y2="'+Y(0)+'" stroke="#777" stroke-width="2"/>'+tri([[2,2],[2,-2],[-1,-2]],'#c653d5')+tri([[8,8],[8,-8],[-4,-8]],'#e4ad00')+'<g font-weight="700"><text x="'+(X(2)+8)+'" y="'+(Y(2)-10)+'" fill="#a43bb5">L</text><text x="'+(X(2)+8)+'" y="'+(Y(-2)+18)+'" fill="#a43bb5">M</text><text x="'+(X(-1)-20)+'" y="'+(Y(-2)+18)+'" fill="#a43bb5">N</text><text x="'+(X(8)+8)+'" y="'+(Y(8)-10)+'" fill="#b18700">L′</text><text x="'+(X(8)+8)+'" y="'+(Y(-8)+18)+'" fill="#b18700">M′</text><text x="'+(X(-4)-22)+'" y="'+(Y(-8)+18)+'" fill="#b18700">N′</text></g><text x="495" y="'+(Y(0)-8)+'" fill="#444">x</text><text x="'+(X(0)+8)+'" y="18" fill="#444">y</text></svg>';
  const heightSvg='<svg class="sfx-graph" viewBox="0 0 610 300" role="img" aria-label="Two similar triangles. Small triangle base 5 and height 5. Large triangle base has two 5-unit parts and height x."><rect width="610" height="300" rx="10" fill="#fff"/>';
  let hgrid='';for(let x=40;x<=570;x+=40)hgrid+='<line x1="'+x+'" y1="25" x2="'+x+'" y2="265"/>';for(let y=25;y<=265;y+=40)hgrid+='<line x1="40" y1="'+y+'" x2="570" y2="'+y+'"/>';
  const height=heightSvg+'<g stroke="#d6d8df" stroke-width="1">'+hgrid+'</g><polygon points="75,245 195,245 75,125" fill="#3b82f6" fill-opacity=".15" stroke="#2470d8" stroke-width="4"/><polygon points="315,245 555,245 555,5" fill="#e9a13a" fill-opacity=".18" stroke="#d87917" stroke-width="4"/><line x1="435" y1="238" x2="435" y2="252" stroke="#a84d12" stroke-width="3"/><g font-size="18" font-weight="700"><text x="132" y="272" text-anchor="middle" fill="#174f9e">5</text><text x="54" y="189" text-anchor="middle" fill="#174f9e">5</text><text x="375" y="272" text-anchor="middle" fill="#a34f0b">5</text><text x="495" y="272" text-anchor="middle" fill="#a34f0b">5</text><text x="578" y="132" fill="#a34f0b" font-size="23">x</text></g><text x="135" y="292" text-anchor="middle" font-size="12" fill="#555">Small triangle</text><text x="435" y="292" text-anchor="middle" font-size="12" fill="#555">Large triangle</text></svg>';
  function startTriangle(kind){
    activeAnswerSelector='.sfx-answer';
    calculatorOpen=false;calcExpression='';
    const root=document.querySelector('#main .sf-wrap');if(!root)return;
    const isGraph=kind==='graph';
    const prompt=isGraph?"Triangle L′M′N′ is a dilation of triangle LMN. What is the scale factor?":"The triangles are similar. The small triangle has a base of 5 and a height of 5. The large triangle’s base is made of two equal 5-unit sections. Add the base sections, then find the missing height x.";
    const hint=isGraph?'Compare the matching vertical sides LM and L′M′.':'First add the two base sections. Then compare the large base with the small base to find the scale factor.';
    root.innerHTML='<div class="sf-heading"><small>MATH 9 · SCALE FACTORS</small><h1>'+(isGraph?'Graph dilation':'Find a triangle height')+'</h1><p>Study the diagram, enter your answer, and check your work.</p></div><article class="sf-card"><div class="sf-qmeta"><span>Triangle practice</span><span>Similar shapes</span></div><h2>'+prompt+'</h2><div class="sfx-diagram">'+(isGraph?graph:height)+'</div><label for="sfx-answer">Your answer <small>'+(isGraph?'Enter the scale factor':'Enter the height in units')+'</small></label><div class="sf-answer-row"><input class="sfx-answer" id="sfx-answer" type="number" inputmode="decimal" step="any" placeholder="Type your answer"><span>'+(isGraph?'×':'units')+'</span><button class="primary" data-sfx="check-answer" data-kind="'+kind+'">Check</button></div><div class="sfx-calc-area"><button type="button" class="sfx-calc-toggle" data-sfx="toggle-calculator">Use calculator</button></div><div class="sfx-hint"><button type="button" data-sfx="hint">Show hint</button><p class="sfx-hint-text" hidden>'+hint+'</p></div><div class="sfx-feedback" hidden></div><div class="sf-actions"><button data-sfx="back-menu">Back to scale factors</button></div></article>';
    addCalculator();
  }
  function showFeedback(kind){
    const input=document.querySelector('.sfx-answer'),v=Number(input?.value);
    if(!input||input.value.trim()===''||!Number.isFinite(v)){input?.focus();return;}
    const graphMode=kind==='graph',answer=graphMode?4:10,yes=Math.abs(v-answer)<0.011;
    const steps=graphMode?['Small vertical side LM = 2 − (−2) = 4 units.','Large vertical side L′M′ = 8 − (−8) = 16 units.','Scale factor = large side ÷ small side = 16 ÷ 4 = 4.']:['Large base = 5 + 5 = 10 units.','Scale factor = large base ÷ small base = 10 ÷ 5 = 2.','Multiply the small height by the scale factor: 5 × 2 = 10.','The missing height is x = 10 units.'];
    const box=document.querySelector('.sfx-feedback');box.hidden=false;box.className='sfx-feedback '+(yes?'good':'bad');
    box.innerHTML='<h3>'+(yes?'Correct!':'Not quite. Keep going!')+'</h3><p>'+(yes?'Nice work.':'Correct answer: '+answer+(graphMode?'':' units'))+'</p><div class="sf-steps"><b>How to solve it</b>'+steps.map((s,i)=>'<p>'+(i+1)+'. '+s+'</p>').join('')+'</div>';
  }
  function observe(){
    const skills=document.querySelector('#main .sf-skills');
    if(skills&&!skills.querySelector('[data-sfx="start-graph"]')){
      const a=document.createElement('button');a.className='sf-skill';a.dataset.sfx='start-graph';a.innerHTML='<b>Graph dilation (IXL style)</b><small>Read matching side lengths on a coordinate graph.</small><span>Start practice →</span>';
      const b=document.createElement('button');b.className='sf-skill';b.dataset.sfx='start-height';b.innerHTML='<b>Find a triangle height</b><small>Add the two base sections, then solve for x.</small><span>Start practice →</span>';
      skills.append(a,b);
    }
    if(!document.querySelector('#main .sf-skills'))addCalculator();
  }
  document.addEventListener('click',e=>{
    const calc=e.target.closest('[data-sfx-calc]');
    if(calc){const k=calc.dataset.sfxCalc;if(k==='C')calcExpression='';else if(k==='⌫')calcExpression=calcExpression.slice(0,-1);else if(k==='='){const v=calculate();if(v!==null)calcExpression=fmt(v);}else calcExpression+=k;refreshCalc();return;}
    const b=e.target.closest('[data-sfx]');if(!b)return;
    const action=b.dataset.sfx;
    if(action==='start-graph')startTriangle('graph');
    if(action==='start-height')startTriangle('height');
    if(action==='toggle-calculator'){calculatorOpen=!calculatorOpen;const area=b.closest('.sfx-calc-area');if(area){area.innerHTML='<button type="button" class="sfx-calc-toggle" data-sfx="toggle-calculator">'+(calculatorOpen?'Hide calculator':'Use calculator')+'</button>'+(calculatorOpen?calcMarkup():'');if(calculatorOpen)area.querySelector('.sfx-display')?.focus();}}
    if(action==='use-result'){const v=calculate();if(v!==null){const input=document.querySelector(activeAnswerSelector);if(input)input.value=fmt(v);calculatorOpen=false;refreshCalc();}}
    if(action==='check-answer')showFeedback(b.dataset.kind);
    if(action==='hint'){const p=b.parentElement.querySelector('.sfx-hint-text');if(p){p.hidden=!p.hidden;b.textContent=p.hidden?'Show hint':'Hide hint';}}
    if(action==='back-menu'){calculatorOpen=false;activeAnswerSelector='#sf-answer';const m=document.querySelector('#main .sf-wrap');if(m){m.innerHTML='<div class="sf-heading"><small>MATH 9 · SKILL PRACTICE</small><h1>Scale Factors</h1><p>Choose a skill to start. Get instant feedback and learn from each answer.</p></div><div class="sf-skills"><button class="sf-skill" data-sf="start" data-skill="factor"><b>Find the scale factor</b><small>Compare two matching side lengths.</small><span>Start practice →</span></button><button class="sf-skill" data-sf="start" data-skill="new"><b>Find a new length</b><small>Multiply by the scale factor.</small><span>Start practice →</span></button><button class="sf-skill" data-sf="start" data-skill="original"><b>Find the original length</b><small>Work backwards using division.</small><span>Start practice →</span></button><button class="sf-skill" data-sf="start" data-skill="mixed"><b>Mixed practice</b><small>A mix of all the skills.</small><span>Start practice →</span></button></div><div class="sf-bottom">Your practice stats are saved on this device.</div><button class="sf-back" data-sf="back">← Back to Math 9</button>';observe();}}
  });
  document.addEventListener('keydown',e=>{
    if(!calculatorOpen)return;
    if(e.target?.matches?.('.sf-answer-row input'))return;
    if(/^[0-9.+\-*/()]$/.test(e.key)){e.preventDefault();calcExpression+=e.key;refreshCalc();}
    else if(e.key==='Enter'||e.key==='='){e.preventDefault();const v=calculate();if(v!==null)calcExpression=fmt(v);refreshCalc();}
    else if(e.key==='Backspace'){e.preventDefault();calcExpression=calcExpression.slice(0,-1);refreshCalc();}
    else if(e.key==='Escape'){e.preventDefault();calcExpression='';refreshCalc();}
  },true);
  const style=document.createElement('style');
  style.textContent='.sfx-diagram{margin:18px 0 24px;background:#fff;border-radius:12px;overflow:hidden;border:1px solid var(--line)}.sfx-graph{display:block;width:100%;height:auto;max-height:430px}.sfx-calc-area{margin-top:12px}.sfx-calc-toggle{min-height:36px}.sfx-calculator{max-width:340px;margin-top:10px;padding:14px;border:1px solid var(--line);border-radius:13px;background:var(--panel2)}.sfx-calc-top,.sfx-calc-bottom{display:flex;align-items:center;justify-content:space-between;gap:8px;margin-bottom:9px}.sfx-calc-top small{font-size:11px}.sfx-display{font-size:23px!important;text-align:right;font-variant-numeric:tabular-nums;background:var(--bg)!important;margin:0 0 10px!important}.sfx-keys{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:7px}.sfx-keys button{min-height:44px;font-size:17px;padding:7px}.sfx-calc-bottom{margin:10px 0 0}.sfx-calc-bottom b{color:var(--green)}.sfx-hint{margin-top:12px}.sfx-hint-text{padding:10px;background:var(--panel2);border-radius:8px}.sfx-feedback{margin-top:14px;padding:14px;border:1px solid var(--line);border-radius:11px}.sfx-feedback.good{border-color:var(--green)}.sfx-feedback.bad{border-color:var(--red)}@media(max-width:560px){.sfx-calculator{max-width:100%}.sfx-graph{max-height:none}}';
  document.head.appendChild(style);
  const app=document.querySelector('#app');if(app)new MutationObserver(observe).observe(app,{childList:true,subtree:true});
  observe();
})();