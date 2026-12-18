const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');const {chromium}=require('playwright');
const {parseCents,cartTotal,loginAddress}=require('../euro-sales.js');
assert.equal(parseCents('17,50'),1750);assert.equal(parseCents('17.05'),1705);assert.equal(parseCents('1.005'),null);assert.equal(cartTotal([{unit_cents:500,quantity:2},{unit_cents:1800,quantity:1}]),2800);assert.equal(loginAddress(' Ayudante '),'ayudante@helpers.ciclik.invalid');assert.equal(loginAddress('Admin@Example.com'),'admin@example.com');
(async()=>{
const browser=await chromium.launch({executablePath:'/usr/bin/chromium',args:['--no-sandbox']});
const catalog=[{id:'tops',name_ca:'Samarretes',name_es:'Camisetas',price_cents:500,max_cents:500},{id:'jackets',name_ca:'Jaquetes',name_es:'Chaquetas',price_cents:1800,max_cents:1800},{id:'leather',name_ca:'Bosses especials',name_es:'Bolsos especiales',price_cents:1500,max_cents:2500}];
let calls=[],receipts=new Map(),failOnce=true,retired=false;
async function fixture(role,helper=false){const context=await browser.newContext({viewport:{width:390,height:844},serviceWorkers:'block'});const page=await context.newPage();
 await page.route('**/*',route=>route.fulfill({contentType:'text/html',body:'<html lang="es"><head></head><body style="margin:0;padding:12px"><section id="moneder"><div id="personalHub"></div><section id="adminPanelSection"></section></section><button id="caBtn">CA</button><button id="esBtn">ES</button></body></html>'}));
 await page.goto('http://localhost:3000/cash-fixture');
 await page.exposeFunction('fixtureRPC',async(name,args)=>{
  calls.push({name,args});
  if(name==='ciclik_staff_member_options')return {data:[]};if(name==='ciclik_euro_catalog')return {data:retired?catalog.map(x=>({...x,id:'new-'+x.id,price_cents:x.id==='tops'?300:x.id==='jackets'?1200:2000,max_cents:x.id==='tops'?300:x.id==='jackets'?1200:2000})):catalog};
  if(name==='ciclik_record_euro_sale'){
   if(retired&&args.p_items.some(x=>!x.category_id.startsWith('new-')))return {error:{message:'ciclik_invalid_category'}};
   if(!receipts.has(args.p_request_id))receipts.set(args.p_request_id,{id:args.p_request_id,total_cents:args.p_items.reduce((n,x)=>n+x.unit_cents*x.quantity,0),already_processed:false});
   if(failOnce){failOnce=false;return {error:{message:'Lost response after commit'}};}return {data:receipts.get(args.p_request_id)};
  }
  if(name==='ciclik_euro_day')return {data:{summary:{total_cents:[...receipts.values()].reduce((n,x)=>n+x.total_cents,0),bizum_cents:2800,cash_cents:0,sales:receipts.size,items:3,voided:0},sales:[]}};
  throw Error('Unexpected RPC');
 });
 await page.addScriptTag({content:`window.authEvent=null;const supabaseClient={auth:{getUser:async()=>({data:{user:{id:'shared-helper'}}}),onAuthStateChange:fn=>{window.authEvent=fn;}},from:()=>({select:()=>({eq:()=>({maybeSingle:async()=>({data:{role:'${role}'}})})})}),rpc:window.fixtureRPC};`});
 await page.addStyleTag({content:':root{--line:#d8cdbb;--cream:#f4eee2;--olive:#4f5633;--white:#fffaf1;--rust:#a55b3d}*{box-sizing:border-box}[hidden]{display:none!important}.adminPanel{max-width:100%;padding:10px}.adminPanelHead{display:flex;flex-wrap:wrap;justify-content:space-between}'+fs.readFileSync(path.join(__dirname,'../euro-sales.css'),'utf8')});
 await page.addScriptTag({content:fs.readFileSync(path.join(__dirname,'../euro-sales.js'),'utf8')});page.on('dialog',dialog=>dialog.accept('Error de prueba'));
 if(helper){await page.addScriptTag({content:fs.readFileSync(path.join(__dirname,'../member-options.js'),'utf8')});await page.evaluate(()=>{window.ciclikHelperMode=true;document.getElementById('moneder').dataset.helperMode='true';});await page.addScriptTag({content:fs.readFileSync(path.join(__dirname,'../helper-workspace.js'),'utf8')});}else await page.evaluate(()=>openEuroSales());return {context,page};
}
try{
 const a=await fixture('operator');const b=await fixture('operator');
 assert.equal(await a.page.locator('.euroHelperForm').count(),0);
 await a.page.locator('.euroCategory').filter({hasText:'Camisetas'}).click();await a.page.locator('.euroCategory').filter({hasText:'Camisetas'}).click();await a.page.locator('.euroCategory').filter({hasText:'Chaquetas'}).click();
 assert.match(await a.page.locator('#euroCartTotal').textContent(),/28,00/);
 assert.match(await b.page.locator('#euroCartTotal').textContent(),/0,00/);
 await a.page.getByRole('button',{name:'Cobrado por Bizum',exact:true}).click();await a.page.waitForFunction(()=>document.querySelector('#euroStatus').textContent.includes('Reintentar'));
 const first=calls.find(c=>c.name==='ciclik_record_euro_sale').args.p_request_id;
 await a.page.getByRole('button',{name:'Reintentar la misma venta',exact:true}).click();await a.page.waitForFunction(()=>document.querySelector('#euroStatus').textContent.includes('Venta guardada'));
 assert.equal(receipts.size,1);assert.equal(calls.filter(c=>c.name==='ciclik_record_euro_sale').at(-1).args.p_request_id,first);
 await b.page.fill('#euroSpecial-leather','17,50');await b.page.getByRole('button',{name:'Añadir',exact:true}).click();
 assert.match(await b.page.locator('#euroCartTotal').textContent(),/17,50/);await b.page.getByRole('button',{name:'Cobrado en efectivo',exact:true}).click();await b.page.waitForFunction(()=>document.querySelector('#euroStatus').textContent.includes('Venta guardada'));
 assert.equal(receipts.size,2);assert.notEqual(calls.filter(c=>c.name==='ciclik_record_euro_sale').at(-1).args.p_request_id,first);
 assert(await a.page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));
 await a.page.evaluate(()=>authEvent('SIGNED_OUT'));assert.equal(await a.page.locator('#euroSalesPanel').isHidden(),true);assert.equal(await a.page.locator('#euroSalesPanel').textContent(),'');
 const admin=await fixture('admin');assert.equal(await admin.page.locator('.euroHelperForm').count(),1);const manageButton=admin.page.getByRole('button',{name:'Crear o gestionar ayudante',exact:true});
 assert.equal(await manageButton.getAttribute('aria-expanded'),'false');assert.equal(await admin.page.locator('.euroHelperForm').isVisible(),false);
 await manageButton.click();assert.equal(await manageButton.getAttribute('aria-expanded'),'true');assert.equal(await admin.page.locator('.euroHelperForm').isVisible(),true);
 const helperPassword=admin.page.locator('#euroHelperPassword');await helperPassword.fill('Local-only-fixture-123');
 assert.equal(await helperPassword.getAttribute('type'),'password');
 const beforeToggle=calls.length;
 await admin.page.getByRole('button',{name:'Mostrar contraseña',exact:true}).click();
 assert.equal(await helperPassword.getAttribute('type'),'text');
 assert.equal(await helperPassword.inputValue(),'Local-only-fixture-123');
 await admin.page.getByRole('button',{name:'Ocultar contraseña',exact:true}).click();
 assert.equal(await helperPassword.getAttribute('type'),'password');assert.equal(calls.length,beforeToggle);
 await admin.page.setViewportSize({width:1280,height:900});assert(await admin.page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));
 await a.context.close();await b.context.close();await admin.context.close();
 const helper=await fixture('operator',true);await helper.page.getByRole('button',{name:'OPERACIONES',exact:true}).click();await helper.page.getByRole('button',{name:'CALCULADORA / VENTA EN EUROS',exact:true}).click();await helper.page.locator('.euroCategory').first().waitFor();await helper.page.locator('.euroCategory').filter({hasText:'Camisetas'}).click();assert.match(await helper.page.locator('#euroCartTotal').textContent(),/5,00/);await helper.page.getByRole('button',{name:'← Operaciones',exact:true}).click();assert.equal(await helper.page.locator('#helperWorkspace').isVisible(),true);assert.equal(await helper.page.locator('#euroSalesPanel').isVisible(),false);
 await helper.page.getByRole('button',{name:'CALCULADORA / VENTA EN EUROS',exact:true}).click();retired=true;await helper.page.getByRole('button',{name:'Cobrado por Bizum',exact:true}).click();await helper.page.waitForFunction(()=>document.querySelector('#euroStatus').textContent.includes('Las tarifas han cambiado'));assert.equal(receipts.size,2);assert.equal(await helper.page.getByRole('button',{name:'Reintentar la misma venta',exact:true}).count(),0);assert.match(await helper.page.locator('#euroCartTotal').textContent(),/0,00/);await helper.page.locator('.euroCategory').filter({hasText:'Camisetas'}).click();await helper.page.locator('.euroCategory').filter({hasText:'Camisetas'}).click();await helper.page.locator('.euroCategory').filter({hasText:'Chaquetas'}).click();assert.match(await helper.page.locator('#euroCartTotal').textContent(),/18,00/);assert.equal(await helper.page.locator('.euroSpecial').count(),0);
 console.log('Caja UI: 2 dispositivos independientes, 28 € correctos, precio especial, reintento sin duplicado, ayudante sin gestión, móvil/escritorio y limpieza al salir: OK.');
}finally{await browser.close();}
})().catch(error=>{console.error(error);process.exitCode=1;});
