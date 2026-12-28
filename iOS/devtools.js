(function(){
'use strict';
if(window.__h4dev){window.__h4dev.toggle();return;}
var logs=[],net=[],inspecting=false,selected=null;
['log','warn','error','info'].forEach(function(k){var o=console[k].bind(console);console[k]=function(){try{logs.push({t:k,m:[].map.call(arguments,function(a){try{return typeof a==='object'?JSON.stringify(a):String(a)}catch(e){return String(a)}}).join(' ')});if(logs.length>300)logs.shift();render();}catch(e){}o.apply(null,arguments);};});
window.addEventListener('error',function(e){logs.push({t:'error',m:e.message+' @'+(e.filename||'')+':'+e.lineno});render();});
var of=window.fetch;if(of){window.fetch=function(){var a=arguments,t0=performance.now(),url=(a[0]&&a[0].url)||String(a[0]),m=(a[1]&&a[1].method)||'GET';
 return of.apply(this,a).then(function(r){net.push({m:m,u:url,s:r.status,ms:Math.round(performance.now()-t0)});render();return r;},function(err){net.push({m:m,u:url,s:'ERRO',ms:Math.round(performance.now()-t0)});render();throw err;});};}
var xo=XMLHttpRequest.prototype.open,xs=XMLHttpRequest.prototype.send;
XMLHttpRequest.prototype.open=function(m,u){this.__h4={m:m,u:u};return xo.apply(this,arguments);};
XMLHttpRequest.prototype.send=function(){var x=this,t0=performance.now();x.addEventListener('loadend',function(){net.push({m:x.__h4?x.__h4.m:'GET',u:x.__h4?x.__h4.u:'',s:x.status,ms:Math.round(performance.now()-t0)});render();});return xs.apply(this,arguments);};

var css='#__h4dev{position:fixed;top:0;right:0;width:min(560px,96vw);height:100dvh;z-index:2147483647;background:#0a0f0d;color:#d7f5dc;font:14px Consolas,monospace;border-left:3px solid #52b043;display:flex;flex-direction:column;box-shadow:-8px 0 30px rgba(0,0,0,.6)}'
+'#__h4dev .hd{display:flex;gap:6px;align-items:center;padding:10px;background:#0e1a10;flex-wrap:wrap}'
+'#__h4dev button{background:#14301a;color:#d7f5dc;border:1px solid #2c5c35;border-radius:8px;padding:8px 10px;cursor:pointer;font:inherit}'
+'#__h4dev button.on{background:#107c10;color:#fff}#__h4dev .bd{flex:1;overflow:auto;padding:12px;white-space:pre-wrap;word-break:break-all}'
+'#__h4dev input{flex:1;background:#000;color:#7CFC90;border:1px solid #2c5c35;border-radius:8px;padding:9px;font:inherit}'
+'#__h4hl{position:fixed;z-index:2147483646;border:2px solid #52b043;background:rgba(82,176,67,.18);pointer-events:none;display:none}';
var st=document.createElement('style');st.textContent=css;document.documentElement.appendChild(st);
var hl=document.createElement('div');hl.id='__h4hl';document.documentElement.appendChild(hl);
var p=document.createElement('div');p.id='__h4dev';
p.innerHTML='<div class="hd"><b style="color:#52b043">H4 DevTools</b>'
+'<button data-t="el">Elementos</button><button data-t="co">Console</button><button data-t="ne">Rede</button>'
+'<button data-t="st">Storage</button><button data-t="pe">Performance</button><button data-t="su">Suporte</button>'
+'<button id="__h4insp">🎯 Inspecionar</button><button id="__h4close">✕ Fechar</button></div>'
+'<div class="bd" id="__h4bd"></div>'
+'<div class="hd"><span style="color:#52b043">&gt;</span><input id="__h4js" placeholder="executar JS..."><button id="__h4run">Rodar</button></div>';
document.documentElement.appendChild(p);
var bd=p.querySelector('#__h4bd'),tab='el';
function esc(s){return String(s).replace(/&/g,'&amp;').replace(/</g,'&lt;');}
function describe(el){if(!el)return 'Nenhum elemento. Toque em Inspecionar e toque num elemento da pagina.';
 var cs=getComputedStyle(el),r=el.getBoundingClientRect(),out='';
 out+='<'+el.tagName.toLowerCase()+(el.id?' id="'+el.id+'"':'')+(el.className&&typeof el.className==='string'?' class="'+el.className+'"':'')+'>\n';
 out+='Posicao: '+Math.round(r.left)+','+Math.round(r.top)+'  Tamanho: '+Math.round(r.width)+'x'+Math.round(r.height)+'\n\nDOM (pais > elemento > filhos):\n';
 var chain=[],n=el;while(n&&n.tagName){chain.unshift(n.tagName.toLowerCase()+(n.id?'#'+n.id:''));n=n.parentElement;}
 out+=chain.join(' > ')+'\n';[].forEach.call(el.children,function(c){out+='  <'+c.tagName.toLowerCase()+(c.id?'#'+c.id:'')+'>\n';});
 out+='\nEstilos computados:\n';['display','position','width','height','margin','padding','color','background-color','font-family','font-size','z-index','opacity'].forEach(function(k){out+=k+': '+cs.getPropertyValue(k)+'\n';});
 out+='\nHTML:\n'+(el.outerHTML||'').slice(0,1500);return out;}
function storage(){var o='localStorage ('+localStorage.length+'):\n';for(var i=0;i<localStorage.length;i++){var k=localStorage.key(i);o+=k+' = '+String(localStorage.getItem(k)).slice(0,120)+'\n';}
 o+='\nsessionStorage ('+sessionStorage.length+'):\n';for(var j=0;j<sessionStorage.length;j++){var k2=sessionStorage.key(j);o+=k2+' = '+String(sessionStorage.getItem(k2)).slice(0,120)+'\n';}
 o+='\nCookies:\n'+(document.cookie||'(nenhum visivel)');return o;}
function perf(){var n=performance.getEntriesByType&&performance.getEntriesByType('navigation')[0],o='';
 if(n)o+='DNS: '+Math.round(n.domainLookupEnd-n.domainLookupStart)+'ms\nConexao: '+Math.round(n.connectEnd-n.connectStart)+'ms\nResposta: '+Math.round(n.responseEnd-n.requestStart)+'ms\nDOM pronto: '+Math.round(n.domContentLoadedEventEnd)+'ms\nCarregamento total: '+Math.round(n.loadEventEnd)+'ms\n';
 o+='FPS: '+(window.__h4fps||'medindo...')+'\n';
 if(performance.memory)o+='Memoria JS: '+Math.round(performance.memory.usedJSHeapSize/1048576)+' MB / limite '+Math.round(performance.memory.jsHeapSizeLimit/1048576)+' MB\n';
 else o+='Memoria JS: nao exposta por este motor\n';
 o+='Recursos carregados: '+(performance.getEntriesByType?performance.getEntriesByType('resource').length:'?');return o;}
function support(){function w(){try{return WebAssembly.validate(new Uint8Array([0,97,115,109,1,0,0,0]))}catch(e){return false}}
 function simd(){try{return WebAssembly.validate(new Uint8Array([0,97,115,109,1,0,0,0,1,5,1,96,0,1,123,3,2,1,0,10,10,1,8,0,65,0,253,15,253,98,11]))}catch(e){return false}}
 var gl2=false;try{gl2=!!document.createElement('canvas').getContext('webgl2')}catch(e){}
 return 'WebAssembly: '+(w()?'SIM':'NAO')+'\nWASM SIMD: '+(simd()?'SIM':'NAO')+'\nThreads/SharedArrayBuffer: '+(typeof SharedArrayBuffer!=='undefined'?'SIM':'NAO')
 +'\nWebGL2: '+(gl2?'SIM':'NAO')+'\nhardwareConcurrency: '+(navigator.hardwareConcurrency||'?')
 +'\ndeviceMemory: '+(navigator.deviceMemory?navigator.deviceMemory+' GB':'nao exposto')
 +'\nTela: '+screen.width+'x'+screen.height+'\nUA: '+navigator.userAgent;}
var frames=0,last=performance.now();(function loop(){frames++;var now=performance.now();if(now-last>=1000){window.__h4fps=Math.round(frames*1000/(now-last));frames=0;last=now;if(tab==='pe'&&p.style.display!=='none')render();}requestAnimationFrame(loop);})();
function render(){if(!bd)return;
 p.querySelectorAll('[data-t]').forEach(function(b){b.className=b.getAttribute('data-t')===tab?'on':'';});
 if(tab==='el')bd.textContent=describe(selected);
 else if(tab==='co')bd.innerHTML=logs.map(function(l){return '<span style="color:'+(l.t==='error'?'#ff7b72':l.t==='warn'?'#e3b341':'#d7f5dc')+'">['+l.t+'] '+esc(l.m)+'</span>';}).join('\n')||'(sem logs ainda)';
 else if(tab==='ne')bd.textContent=net.slice(-80).map(function(r){return r.m+' '+r.s+' '+r.ms+'ms '+r.u;}).join('\n')||'(nenhuma requisicao capturada apos abrir o DevTools)';
 else if(tab==='st')bd.textContent=storage();
 else if(tab==='pe')bd.textContent=perf();
 else bd.textContent=support();}
p.querySelectorAll('[data-t]').forEach(function(b){b.onclick=function(){tab=b.getAttribute('data-t');render();};});
function setInspect(v){inspecting=v;p.querySelector('#__h4insp').className=v?'on':'';if(!v)hl.style.display='none';}
p.querySelector('#__h4insp').onclick=function(){setInspect(!inspecting);};
function hlAt(x,y){var el=document.elementFromPoint(x,y);if(!el||p.contains(el)){hl.style.display='none';return;}
 var r=el.getBoundingClientRect();hl.style.display='block';hl.style.left=r.left+'px';hl.style.top=r.top+'px';hl.style.width=r.width+'px';hl.style.height=r.height+'px';}
document.addEventListener('touchstart',function(e){if(!inspecting||!e.touches[0])return;hlAt(e.touches[0].clientX,e.touches[0].clientY);},{passive:true,capture:true});
document.addEventListener('touchmove',function(e){if(!inspecting||!e.touches[0])return;hlAt(e.touches[0].clientX,e.touches[0].clientY);},{passive:true,capture:true});
document.addEventListener('mousemove',function(e){if(!inspecting)return;var el=document.elementFromPoint(e.clientX,e.clientY);if(!el||p.contains(el)){hl.style.display='none';return;}
 var r=el.getBoundingClientRect();hl.style.display='block';hl.style.left=r.left+'px';hl.style.top=r.top+'px';hl.style.width=r.width+'px';hl.style.height=r.height+'px';},true);
document.addEventListener('click',function(e){if(!inspecting||p.contains(e.target))return;e.preventDefault();e.stopPropagation();selected=e.target;tab='el';setInspect(false);render();},true);
function runJs(){var code=p.querySelector('#__h4js').value;if(!code)return;logs.push({t:'log',m:'> '+code});
 try{var r=(0,eval)(code);logs.push({t:'log',m:'=> '+(typeof r==='object'?JSON.stringify(r):String(r))});}catch(err){logs.push({t:'error',m:String(err)});}
 tab='co';render();}
p.querySelector('#__h4run').onclick=runJs;
p.querySelector('#__h4js').addEventListener('keydown',function(e){if(e.key==='Enter')runJs();e.stopPropagation();});
function toggle(){p.style.display=p.style.display==='none'?'flex':'none';if(p.style.display!=='none')render();}
p.querySelector('#__h4close').onclick=toggle;
document.addEventListener('keydown',function(e){if(e.key==='Escape'&&p.style.display!=='none')toggle();});
window.__h4dev={toggle:toggle,render:render};
render();
})();
