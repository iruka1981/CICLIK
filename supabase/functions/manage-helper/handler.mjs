// No passwords in logs, responses, URLs or browser storage.
export function helperEmail(username){
 if(typeof username!=='string'||!/^[a-z][a-z0-9._-]{2,31}$/.test(username))throw new Error('invalid_username');
 return `${username}@helpers.ciclik.invalid`;
}
export function createHelperHandler({service,verifyUser,allowedOrigins}){
 return async function handler(req){
  const origin=req.headers.get('origin')||'';
  const headers={'Content-Type':'application/json','Vary':'Origin'};
  if(allowedOrigins.includes(origin)){headers['Access-Control-Allow-Origin']=origin;headers['Access-Control-Allow-Headers']='authorization, apikey, x-client-info, content-type';headers['Access-Control-Allow-Methods']='POST, OPTIONS';}
  const respond=(status,message)=>new Response(JSON.stringify(message),{status,headers});
  if(origin&&!allowedOrigins.includes(origin))return respond(403,{error:'origin_not_allowed'});
  if(req.method==='OPTIONS')return new Response(null,{status:204,headers});
  if(req.method!=='POST')return respond(405,{error:'method_not_allowed'});
  const bearer=req.headers.get('authorization')||'';
  if(!bearer.startsWith('Bearer '))return respond(401,{error:'authentication_required'});
  const user=await verifyUser(bearer.slice(7));
  if(!user)return respond(401,{error:'authentication_required'});
  const {data:staff,error:staffError}=await service.from('ciclik_users').select('role').eq('user_id',user.id).maybeSingle();
  if(staffError||staff?.role!=='admin')return respond(403,{error:'admin_required'});
  if(Number(req.headers.get('content-length')||0)>4096)return respond(413,{error:'request_too_large'});
  let body;try{const raw=await req.text();if(raw.length>4096)return respond(413,{error:'request_too_large'});body=JSON.parse(raw);}catch{return respond(400,{error:'invalid_request'});}
  const username=typeof body.username==='string'?body.username.trim().toLowerCase():'';
  let email;try{email=helperEmail(username);}catch{return respond(400,{error:'invalid_username'});}
  const password=body.password;
  if(typeof password!=='string'||password.length<12||password.length>128)return respond(400,{error:'password_minimum_12'});
  if(!['create','reset'].includes(body.action))return respond(400,{error:'invalid_action'});
  if(body.action==='reset'){
   const {data:helper,error}=await service.from('ciclik_helper_accounts').select('user_id').eq('username',username).maybeSingle();
   if(error||!helper)return respond(404,{error:'helper_not_found'});
   const {data:role}=await service.from('ciclik_users').select('role').eq('user_id',helper.user_id).maybeSingle();
   if(role?.role!=='operator')return respond(403,{error:'helper_role_changed'});
   const {error:resetError}=await service.auth.admin.updateUserById(helper.user_id,{password});
   return resetError?respond(400,{error:'password_update_failed'}):respond(200,{username,updated:true});
  }
  const {data:created,error:createError}=await service.auth.admin.createUser({email,password,email_confirm:true,app_metadata:{ciclik_helper:true}});
  if(createError||!created?.user)return respond(400,{error:'helper_creation_failed_or_exists'});
  const id=created.user.id;
  const {data:assigned,error:roleError}=await service.from('ciclik_users').update({role:'operator'}).eq('user_id',id).select('user_id').single();
  if(roleError||!assigned){await service.from('ciclik_users').update({role:'member'}).eq('user_id',id);await service.auth.admin.deleteUser(id);return respond(500,{error:'helper_role_assignment_failed'});}
  const {error:mapError}=await service.from('ciclik_helper_accounts').insert({username,user_id:id,created_by:user.id});
  if(mapError){await service.from('ciclik_users').update({role:'member'}).eq('user_id',id);await service.auth.admin.deleteUser(id);return respond(500,{error:'helper_setup_failed'});}
  return respond(201,{username,created:true});
 };
}
