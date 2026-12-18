(function(){
 'use strict';
 const $=id=>document.getElementById(id),T=(ca,es)=>document.documentElement.lang==='es'?es:ca;
 const hub=$('personalHub');if(!hub)return;
 const home=document.createElement('section');home.id='helperWorkspace';home.className='adminPanel';home.hidden=true;hub.prepend(home);
 const memberPicker=window.CiclikMembers.create();
 let view='home',version=0,qrBusy=false,message='';
 function node(tag,text){const n=document.createElement(tag);if(text!=null)n.textContent=String(text);return n;}
 function button(text,fn,cls='adminPanelTile adminPanelTileButton'){const b=node('button',text);b.type='button';b.className=cls;b.addEventListener('click',fn);return b;}
 const clothesBack=button(T('← OPERACIONS','← OPERACIONES'),()=>{if(typeof clothesOperationBusy!=='undefined'&&clothesOperationBusy)return;tancarFluxRoba();},'adminPanelBack');clothesBack.id='helperClothesBack';$('clothesOperationPanel')?.querySelector('.clothesOperationHead')?.append(clothesBack);
 async function openQr(){if(qrBusy)return;const v=version;qrBusy=true;message='';render();try{const {data:{user},error}=await supabaseClient.auth.getUser();if(v!==version||!window.ciclikHelperMode)return;if(error||!user)throw Error('session_changed');await carregarQrPersonal(user.id);if(v!==version||!window.ciclikHelperMode)return;obrirQrPersonal();}catch{if(v===version)message=T('No s’ha pogut carregar el QR. Torna-ho a provar.','No se ha podido cargar el QR. Vuelve a intentarlo.');}finally{if(v===version){qrBusy=false;render();}}}
 function render(){home.replaceChildren();if(!window.ciclikHelperMode){home.hidden=true;return;}home.hidden=false;
  const head=node('div');head.className='adminPanelHead';head.append(node('h2',view==='home'?T('ESPAI D’AJUDANT','ESPACIO DE AYUDANTE'):T('OPERACIONS','OPERACIONES')));if(view==='operations')head.append(button(T('← TORNA','← VOLVER'),()=>{view='home';render();},'adminPanelBack'));home.append(head);
  const choices=node('div');choices.className='adminPanelTiles';
  if(view==='home'){const qr=button(T('EL MEU QR','MI QR'),openQr);qr.disabled=qrBusy;choices.append(qr,button(T('OPERACIONS','OPERACIONES'),()=>{view='operations';message='';render();memberPicker.refresh();}));}
  else {memberPicker.translate();home.append(memberPicker.element);choices.append(button(T('ENTRADA / SORTIDA DE ROBA','ENTRADA / SALIDA DE ROPA'),()=>obrirFluxRoba('personal')),button(T('CALCULADORA / VENDA EN EUROS','CALCULADORA / VENTA EN EUROS'),()=>openEuroSales()));}
  home.append(choices);if(message){const notice=node('p',message);notice.className='euroNotice';notice.setAttribute('role','status');home.append(notice);}
 }
 window.renderHelperHome=()=>{version++;qrBusy=false;message='';view='home';try{sessionStorage.removeItem('ciclikHelperPerson');}catch{}render();};
 window.addEventListener('ciclik-helper-mode',window.renderHelperHome);
 supabaseClient.auth.onAuthStateChange(event=>{if(event==='SIGNED_OUT'){memberPicker.clear();version++;view='home';qrBusy=false;message='';home.replaceChildren();home.hidden=true;}});
 ['caBtn','esBtn'].forEach(id=>$(id)?.addEventListener('click',()=>{clothesBack.textContent=T('← OPERACIONS','← OPERACIONES');render();}));
 if(window.ciclikHelperMode)window.renderHelperHome();
})();
