const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');const {chromium}=require('playwright');
(async()=>{
const html=fs.readFileSync(require('node:path').join(__dirname,'../index.html'),'utf8');
const navCode=html.slice(html.indexOf('function mostrarVistaDashboard(view){'),html.indexOf('let dashHistoryMode='));
const closeCode=html.slice(html.indexOf('function tancarPerfilMembre(){'),html.indexOf('translateDashboard(localStorage',html.indexOf('function tancarPerfilMembre(){')));
new vm.Script(navCode+closeCode);
const browser=await chromium.launch({executablePath:'/usr/bin/chromium',args:['--no-sandbox']});
try{
 const page=await browser.newPage();await page.route('**/*',route=>route.abort());
 let loginCalls=0;await page.exposeFunction('fixtureLogin',()=>loginCalls++);
 const styles=[...html.matchAll(/<style[^>]*>([\s\S]*?)<\/style>/g)].map(m=>m[1]).join('\n');
 const body=html.slice(html.indexOf('<body>')+6,html.lastIndexOf('</body>')).replace(/<script[^>]*>[\s\S]*?<\/script>/g,'');
 await page.setContent('<style>'+styles+'</style>'+body);
 await page.addScriptTag({content:'function mostrarLogin(){fixtureLogin();}\n'+navCode+closeCode});
 for(const width of [390,1280]){
  await page.setViewportSize({width,height:900});
  await page.evaluate(()=>{document.querySelector('#moneder').style.display='block';document.querySelector('#moneder').dataset.view='wallet';document.querySelector('#memberProfileSection').style.display='block';document.querySelector('#personalHub').hidden=true;});
  await page.evaluate(()=>document.querySelector('nav a[href="#moneder"]').click());
  assert.equal(await page.locator('#moneder').getAttribute('data-view'),'home');
  assert.equal(await page.locator('#memberProfileSection').isVisible(),false);
  assert.equal(await page.locator('.dashHome').isVisible(),true);
  assert.equal(await page.locator('.dashRow').filter({hasText:'El meu QR'}).isVisible(),true);
  await page.evaluate(()=>{document.querySelector('#memberProfileSection').style.display='block';tancarPerfilMembre();});
  assert.equal(await page.locator('.dashHome').isVisible(),true);
  await page.evaluate(()=>{document.querySelector('#memberProfileSection').style.display='block';mostrarVistaDashboard('wallet');});
  assert.equal(await page.locator('#memberProfileSection').isVisible(),false);
  assert.equal(await page.locator('#moneder').getAttribute('data-view'),'wallet');
 }
 await page.evaluate(()=>{document.querySelector('#moneder').style.display='none';document.querySelector('nav a[href="#moneder"]').click();});
 await page.waitForFunction(()=>document.querySelector('#moneder').style.display==='none');
 assert.equal(loginCalls,1);
 console.log('Navegación correcta en móvil y escritorio: menú y Volver recuperan inicio/QR; perfil y monedero no se solapan; sin sesión se ofrece acceso. Sin llamadas al backend.');
}finally{await browser.close();}
})().catch(error=>{console.error(error);process.exitCode=1;});
