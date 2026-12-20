/* Dedicated password recovery: no wallet/profile routing or third-party analytics. */
(() => {
  'use strict';
  const $ = id => document.getElementById(id);
  const copy = {
    ca: {title:'Nova contrasenya',loading:'Comprovant l’enllaç de recuperació…',ready:'Tria una contrasenya nova per al teu compte de Ciclik.',password:'Nova contrasenya',confirm:'Repeteix la nova contrasenya',hint:'Com a mínim 8 caràcters.',show:'Mostra les contrasenyes',save:'DESA LA CONTRASENYA',saving:'DESANT…',email:'El teu correu electrònic',resend:'ENVIA UN ENLLAÇ NOU',sending:'ENVIANT…',back:'Torna a iniciar sessió',invalid:'Aquest enllaç ha caducat, ja s’ha utilitzat o no és vàlid. Demana un enllaç nou amb el correu del teu compte.',mismatch:'Les dues contrasenyes no coincideixen.',short:'La contrasenya ha de tenir almenys 8 caràcters.',failed:'No s’ha pogut desar la contrasenya. Torna-ho a provar. Si és la mateixa que tenies o no compleix els requisits de seguretat, tria’n una altra.',network:'No s’ha pogut connectar. Comprova la connexió i torna a obrir l’enllaç del correu.',sent:'Si aquest correu té un compte a Ciclik, rebràs un enllaç nou. Obre el correu més recent.',sendFailed:'No s’ha pogut enviar el correu. Espera un moment i torna-ho a provar.',success:'Contrasenya actualitzada',done:'Ja pots iniciar sessió amb la nova contrasenya. El teu compte i els teus Cicliks es conserven.'},
    es: {title:'Nueva contraseña',loading:'Comprobando el enlace de recuperación…',ready:'Elige una contraseña nueva para tu cuenta de Ciclik.',password:'Nueva contraseña',confirm:'Repite la nueva contraseña',hint:'Como mínimo 8 caracteres.',show:'Mostrar las contraseñas',save:'GUARDAR CONTRASEÑA',saving:'GUARDANDO…',email:'Tu correo electrónico',resend:'ENVIAR UN ENLACE NUEVO',sending:'ENVIANDO…',back:'Volver a iniciar sesión',invalid:'Este enlace ha caducado, ya se ha utilizado o no es válido. Pide un enlace nuevo con el correo de tu cuenta.',mismatch:'Las dos contraseñas no coinciden.',short:'La contraseña debe tener al menos 8 caracteres.',failed:'No se ha podido guardar la contraseña. Inténtalo de nuevo. Si es la misma que tenías o no cumple los requisitos de seguridad, elige otra.',network:'No se ha podido conectar. Comprueba la conexión y vuelve a abrir el enlace del correo.',sent:'Si este correo tiene una cuenta en Ciclik, recibirás un enlace nuevo. Abre el correo más reciente.',sendFailed:'No se ha podido enviar el correo. Espera un momento e inténtalo de nuevo.',success:'Contraseña actualizada',done:'Ya puedes iniciar sesión con la nueva contraseña. Tu cuenta y tus Cicliks se conservan.'}
  };
  let lang = localStorage.getItem('ciclikLang') === 'es' ? 'es' : 'ca';
  let state = 'loading', message = '', busy = false, client, recoveryUserId = null;
  const params = new URLSearchParams(location.hash.slice(1));
  const incoming = params.get('type') === 'recovery' && Boolean(params.get('access_token'));
  const linkError = params.has('error') || new URLSearchParams(location.search).has('error');
  const handoff = sessionStorage.getItem('ciclikRecoveryHandoff') === 'true';
  sessionStorage.removeItem('ciclikRecoveryHandoff');
  const markerKey = 'ciclikPasswordRecovery';
  let marker = null;
  try { marker = JSON.parse(sessionStorage.getItem(markerKey)); } catch (_) {}
  const storage = {
    getItem:key => localStorage.getItem(key) ?? sessionStorage.getItem(key),
    setItem:(key,value) => {const remember=localStorage.getItem('ciclikRememberSession')==='true';(remember?localStorage:sessionStorage).setItem(key,value);(remember?sessionStorage:localStorage).removeItem(key);},
    removeItem:key => {localStorage.removeItem(key);sessionStorage.removeItem(key);}
  };
  function render() {
    const t=copy[lang]; document.documentElement.lang=lang; document.title='Ciclik · '+t.title;
    $('ca').setAttribute('aria-pressed',String(lang==='ca'));$('es').setAttribute('aria-pressed',String(lang==='es'));
    $('title').textContent=state==='success'?t.success:t.title;
    $('intro').textContent=t[state==='success'?'done':state==='ready'?'ready':state==='loading'?'loading':state==='network'?'network':'invalid'];
    for (const [id,key] of Object.entries({passwordLabel:'password',confirmLabel:'confirm',passwordHint:'hint',showLabel:'show',emailLabel:'email',back:'back'})) $(id).textContent=t[key];
    $('save').textContent=t[busy?'saving':'save'];$('resend').textContent=t[busy?'sending':'resend'];
    $('save').disabled=busy;$('resend').disabled=busy;
    $('resetForm').hidden=state!=='ready';$('resendForm').hidden=!['invalid','network'].includes(state)||!client;
    $('status').textContent=message?t[message]:'';$('status').dataset.error=String(Boolean(message)&&message!=='sent');
  }
  function invalid(){state='invalid';recoveryUserId=null;sessionStorage.removeItem(markerKey);render();}
  for(const id of ['ca','es']) $(id).addEventListener('click',()=>{lang=id;localStorage.setItem('ciclikLang',id);render();});
  $('showPasswords').addEventListener('change',()=>{for(const id of ['newPassword','confirmPassword'])$(id).type=$('showPasswords').checked?'text':'password';});
  $('resetForm').addEventListener('submit',async event=>{
    event.preventDefault();if(busy||state!=='ready'||!recoveryUserId)return;
    const password=$('newPassword').value;
    if(password.length<8){message='short';render();return;}
    if(password!==$('confirmPassword').value){message='mismatch';render();$('confirmPassword').focus();return;}
    busy=true;message='';render();
    try{
      const {data,error}=await client.auth.getUser();
      if(error||data.user?.id!==recoveryUserId){invalid();return;}
      const result=await client.auth.updateUser({password});
      if(result.error){
        if([401,403].includes(result.error.status)||['session_not_found','refresh_token_not_found'].includes(result.error.code))invalid();
        else message='failed';
        return;
      }
      sessionStorage.removeItem(markerKey);$('newPassword').value='';$('confirmPassword').value='';
      state='success';recoveryUserId=null;
      await client.auth.signOut({scope:'local'});
    }catch(_){message='failed';}finally{busy=false;render();}
  });
  $('resendForm').addEventListener('submit',async event=>{
    event.preventDefault();if(busy||!client)return;busy=true;message='';render();
    try{const {error}=await client.auth.resetPasswordForEmail($('recoveryEmail').value.trim(),{redirectTo:location.origin+'/reset-password.html'});message=error?'sendFailed':'sent';}
    catch(_){message='sendFailed';}finally{busy=false;render();}
  });
  async function initialize(){
    client=window.supabase.createClient('https://nlrodtqqrkqqzelhtnqd.supabase.co','sb_publishable_CN9hlz_Kkl6iMR3lyoZWEA_AzNVWs4M',{auth:{storage,persistSession:true,detectSessionInUrl:true,flowType:'implicit'}});
    client.auth.onAuthStateChange(event=>{if(event==='SIGNED_OUT'&&state==='ready')invalid();});
    try{
      const result=await client.auth.getSession();
      // Remove credentials/errors from the address bar after SDK initialization.
      history.replaceState(null,'',location.pathname);
      if(linkError||result.error||!result.data.session){invalid();return;}
      const {data,error}=await client.auth.getUser();
      const resumed=marker?.userId===data.user?.id&&marker?.expires>Date.now();
      if(error||!data.user||!(incoming||handoff||resumed)){invalid();return;}
      recoveryUserId=data.user.id;sessionStorage.setItem(markerKey,JSON.stringify({userId:recoveryUserId,expires:resumed?marker.expires:Date.now()+3600000}));
      state='ready';render();$('newPassword').focus();
    }catch(_){history.replaceState(null,'',location.pathname);state='network';render();}
  }
  render();
  const sdk=document.createElement('script');sdk.src='https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2';sdk.onload=initialize;sdk.onerror=()=>{state='network';render();};document.head.append(sdk);
})();
