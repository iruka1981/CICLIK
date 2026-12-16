const {test}=require('node:test');const assert=require('node:assert/strict');const vm=require('node:vm');const fs=require('node:fs');
const html=fs.readFileSync(require('node:path').join(__dirname,'../index.html'),'utf8');
const start=html.indexOf('function actualitzarEstatsEsdevenimentsCiclik(){');
const code=html.slice(start,html.indexOf('document.addEventListener("DOMContentLoaded",actualitzarEstatsEsdevenimentsCiclik);',start));
function render(now,{lang='ca',endDate='2026-11-21',fallback=null,state='open'}={}){
 const attrs={href:'https://example.invalid/tickets'},classes=new Set();
 const button={tagName:'A',textContent:'INSCRIU-TE',removeAttribute:k=>delete attrs[k],setAttribute:(k,v)=>attrs[k]=v,classList:{add:k=>classes.add(k)}};
 const card={dataset:{eventEndDate:endDate,eventStatus:state},querySelector:selector=>selector==='.proposalCta'?button:fallback?{getAttribute:()=>fallback}:null};
 class Clock extends Date{constructor(...args){super(...(args.length?args:[now]));}}
 const context={Date:Clock,Intl,document:{documentElement:{lang},querySelectorAll:()=>[card]}};
 vm.runInNewContext(code+';actualitzarEstatsEsdevenimentsCiclik();',context);return {button,attrs,classes};
}
test('remains open on the event day in Madrid',()=>{assert.equal(render('2026-11-21T22:59:59Z').attrs.href,'https://example.invalid/tickets');});
test('closes at the start of the following Madrid day and removes registration',()=>{const r=render('2026-11-21T23:00:00Z');assert.equal(r.button.textContent,'FINALITZAT');assert.equal(r.attrs.href,undefined);assert.equal(r.attrs['aria-disabled'],'true');assert(r.classes.has('proposalCtaEnded'));});
test('uses visible machine-readable date when explicit end date is missing',()=>{assert.equal(render('2026-12-16T12:00:00Z',{endDate:null,fallback:'2026-11-21'}).button.textContent,'FINALITZAT');});
test('Spanish translation cannot reopen an expired event',()=>{const r=render('2026-12-16T12:00:00Z',{lang:'es'});assert.equal(r.button.textContent,'FINALIZADO');assert.equal(r.attrs.href,undefined);});
test('summer boundary follows Madrid daylight saving time',()=>{assert(render('2027-07-10T21:59:59Z',{endDate:'2027-07-10'}).attrs.href);assert.equal(render('2027-07-10T22:00:00Z',{endDate:'2027-07-10'}).attrs.href,undefined);});
test('sold-out events become ended once their date passes',()=>{assert.equal(render('2026-12-16T12:00:00Z',{state:'sold-out'}).button.textContent,'FINALITZAT');});
test('makeup card is explicitly dated and overnight tabs are refreshed',()=>{assert.match(html,/proposalCardMakeup[^>]*data-event-end-date="2026-11-21"/);assert.match(html,/setInterval\(actualitzarEstatsEsdevenimentsCiclik,60000\)/);assert.match(html,/visibilitychange/);});
