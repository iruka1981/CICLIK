const fs=require('node:fs'),assert=require('node:assert/strict');const {chromium}=require('playwright');
(async()=>{
const browser=await chromium.launch({executablePath:'/usr/bin/chromium',args:['--no-sandbox']});
try{
 const page=await browser.newPage();await page.route('**/*',route=>route.abort());
 await page.setContent('<html lang="es"><body><div id="balance"></div><div id="personalBalance"></div><p id="welcomeAvailability" hidden></p></body></html>');
 const source=fs.readFileSync(require('node:path').join(__dirname,'../index.html'),'utf8');const start=source.indexOf('let ciclikWelcomeState=null;');const end=source.indexOf('let ciclikPersonalQrCode',start);
 await page.addScriptTag({content:`window.fixture={available_balance:20,locked_balance:30,next_available_at:'2026-12-17T23:00:00Z'};const supabaseClient={from:()=>({select:()=>({eq:()=>({maybeSingle:async()=>({data:{balance:50}})})})}),rpc:async()=>window.failure?{error:{message:'unavailable'}}:{data:[window.fixture]}};`+source.slice(start,end)});
 await page.evaluate(()=>carregarSaldoCiclik('fixture-user'));
 assert.equal(await page.locator('#balance').textContent(),'50');
 assert.match(await page.locator('#welcomeAvailability').textContent(),/Disponible: 20 Cicliks/);
 assert.match(await page.locator('#welcomeAvailability').textContent(),/30 Cicliks de bienvenida pendientes/);
 assert.match(await page.locator('#welcomeAvailability').textContent(),/18 de diciembre de 2026.*00:00/);
 await page.evaluate(()=>{document.documentElement.lang='ca';renderWelcomeAvailability();});
 assert.match(await page.locator('#welcomeAvailability').textContent(),/benvinguda pendents/);
 await page.evaluate(async()=>{window.fixture={available_balance:50,locked_balance:0,next_available_at:null};await carregarSaldoCiclik('fixture-user');});
 assert.equal(await page.locator('#welcomeAvailability').textContent(),'Disponible: 50 Cicliks.');
 await page.evaluate(async()=>{window.failure=true;await carregarSaldoCiclik('fixture-user');});
 assert.match(await page.locator('#welcomeAvailability').textContent(),/verificar el saldo disponible/);
 console.log('Monedero UI: total, disponible, bloqueo, medianoche Madrid, CA/ES, desbloqueo y fallo de RPC correctos.');
}finally{await browser.close();}
})().catch(error=>{console.error(error);process.exitCode=1;});
