/* ===== Theme switcher ===== */
(function(){
  const THEMES=[['forest','Forest & Amber'],['midnight','Midnight Trade'],['terra','Terracotta Earth']];
  let saved='forest';
  try{saved=localStorage.getItem('bl-theme')||'forest';}catch(e){}
  document.documentElement.setAttribute('data-theme',saved);

  const box=document.createElement('div');
  box.className='theme-switch';
  box.innerHTML='<span class="ts-label">Theme</span>'+THEMES.map(([id,name])=>
    `<div class="ts-dot ts-${id}${id===saved?' active':''}" data-t="${id}" title="${name}"></div>`).join('');
  document.body.appendChild(box);
  box.addEventListener('click',e=>{
    const d=e.target.closest('.ts-dot'); if(!d)return;
    const t=d.dataset.t;
    document.documentElement.setAttribute('data-theme',t);
    try{localStorage.setItem('bl-theme',t);}catch(e){}
    box.querySelectorAll('.ts-dot').forEach(x=>x.classList.toggle('active',x===d));
  });
})();

/* ===== Scroll reveal ===== */
const io=new IntersectionObserver(es=>{es.forEach(e=>{if(e.isIntersecting){e.target.classList.add('visible');io.unobserve(e.target);}})},{threshold:.15});
document.querySelectorAll('.reveal').forEach(el=>io.observe(el));

/* ===== Animated counters ===== */
const cio=new IntersectionObserver(es=>{es.forEach(e=>{
  if(!e.isIntersecting)return;
  const el=e.target,end=+el.dataset.count,pre=el.dataset.prefix||'',suf=el.dataset.suffix||'';
  const dur=1600,t0=performance.now();
  (function tick(t){const p=Math.min((t-t0)/dur,1),v=Math.round(end*(1-Math.pow(1-p,3)));
    el.textContent=pre+v.toLocaleString('en-IN')+suf;
    if(p<1)requestAnimationFrame(tick);})(t0);
  cio.unobserve(el);
})},{threshold:.5});
document.querySelectorAll('[data-count]').forEach(el=>cio.observe(el));

/* ===== Progress bars ===== */
const bio=new IntersectionObserver(es=>{es.forEach(e=>{if(e.isIntersecting){const f=e.target;f.style.width=f.dataset.width;bio.unobserve(f);}})},{threshold:.4});
document.querySelectorAll('.ue-bar-fill').forEach(el=>bio.observe(el));

/* ===== Contact form → sends directly (FormSubmit), no email app popup ===== */
const form=document.getElementById('contactForm');
if(form){form.addEventListener('submit',()=>{
  const btn=form.querySelector('button[type="submit"]');
  if(btn){btn.disabled=true;btn.textContent='Sending…';}
});}
