(function(){
 'use strict';
 const T=(ca,es)=>document.documentElement.lang==='es'?es:ca;
 function create({onSelect=()=>{}}={}){
  const element=document.createElement('section');element.className='memberOptions';
  const label=document.createElement('label'),title=document.createElement('span'),select=document.createElement('select'),refreshButton=document.createElement('button'),status=document.createElement('p');
  select.setAttribute('aria-label',T('MEMBRES DE CICLIK ACTUALITZATS','MIEMBROS DE CICLIK ACTUALIZADOS'));
  refreshButton.type='button';status.setAttribute('role','status');status.setAttribute('aria-live','polite');
  label.append(title,select);element.append(label,refreshButton,status);
  let rows=[],version=0,loading=false,disabled=false,ownerId=null,message='';
  function render(){const selected=select.value;title.textContent=T('MEMBRES DE CICLIK ACTUALITZATS','MIEMBROS DE CICLIK ACTUALIZADOS');select.setAttribute('aria-label',title.textContent);refreshButton.textContent=T('ACTUALITZAR LLISTA','ACTUALIZAR LISTA');select.replaceChildren();const blank=document.createElement('option');blank.value='';blank.textContent=loading?T('CARREGANT…','CARGANDO…'):T('SELECCIONA UN MEMBRE','SELECCIONA UN MIEMBRO');select.append(blank);const duplicates=new Map();rows.forEach(x=>duplicates.set(x.display_name,(duplicates.get(x.display_name)||0)+1));for(const row of rows){const option=document.createElement('option');option.value=row.user_id;option.textContent=row.display_name.toLocaleUpperCase(document.documentElement.lang==='es'?'es-ES':'ca-ES')+(duplicates.get(row.display_name)>1?' · '+row.user_id.slice(0,8):'');select.append(option);}select.value=rows.some(x=>x.user_id===selected)?selected:'';select.disabled=disabled||loading||!rows.length;refreshButton.disabled=disabled||loading;status.textContent=message||(loading?T('Carregant membres…','Cargando miembros…'):rows.length?T(`${rows.length} membres. Consulta actualitzada.`,`${rows.length} miembros. Consulta actualizada.`):'');}
  function clear(){version++;rows=[];loading=false;disabled=false;ownerId=null;message='';render();}
  async function refresh(){if(loading||disabled)return;const v=++version;loading=true;rows=[];message='';render();try{const {data:{user},error:userError}=await supabaseClient.auth.getUser();if(v!==version)return;if(userError||!user)throw Error('session_changed');ownerId=user.id;const found=new Map();for(let offset=0;;offset+=100){const {data,error}=await supabaseClient.rpc('ciclik_staff_member_options',{p_offset:offset,p_limit:100});if(v!==version)return;if(error)throw error;if(!Array.isArray(data))throw Error('invalid_response');for(const row of data){if(!row.user_id||typeof row.display_name!=='string')throw Error('invalid_response');found.set(row.user_id,{user_id:row.user_id,display_name:row.display_name});}if(data.length<100)break;}if(v===version)rows=[...found.values()];}catch{if(v===version){rows=[];message=T('No s’ha pogut actualitzar la llista. Torna-ho a provar.','No se ha podido actualizar la lista. Vuelve a intentarlo.');}}finally{if(v===version){loading=false;render();}}}
  select.addEventListener('change',()=>{if(!disabled&&!loading&&select.value)onSelect(select.value);});refreshButton.addEventListener('click',refresh);
  supabaseClient.auth.onAuthStateChange((event,session)=>{if(event==='SIGNED_OUT'||(ownerId&&session?.user?.id&&session.user.id!==ownerId))clear();});
  render();return {element,refresh,clear,translate:render,setDisabled(value){disabled=Boolean(value);render();}};
 }
 window.CiclikMembers={create};
})();
