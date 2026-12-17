import { createClient } from 'npm:@supabase/supabase-js@2.49.8';
import { createHelperHandler } from './handler.mjs';
const url=Deno.env.get('SUPABASE_URL')!;
const service=createClient(url,Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,{auth:{persistSession:false,autoRefreshToken:false}});
const verifyUser=async(token:string)=>{const {data,error}=await service.auth.getUser(token);return error?null:data.user;};
// Add only reviewed preview origins to this server-side environment variable.
const allowedOrigins=(Deno.env.get('CICLIK_HELPER_ALLOWED_ORIGINS')||'https://www.ciclik.com,https://ciclik.com,https://cik1-git-feature-crm-admin-panel-20261021-ciclik1.vercel.app').split(',').map(s=>s.trim()).filter(Boolean);
const handler=createHelperHandler({service,verifyUser,allowedOrigins});
Deno.serve(async(req:Request)=>{try{return await handler(req);}catch{return new Response(JSON.stringify({error:'helper_service_unavailable'}),{status:500,headers:{'Content-Type':'application/json'}});}});
