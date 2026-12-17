import {test} from 'node:test';import assert from 'node:assert/strict';
import {createHelperHandler,helperEmail} from '../supabase/functions/manage-helper/handler.mjs';
const password='Only-for-local-test-22';
function fixture(role='admin'){
 const calls=[];
 const service={from:table=>{
  let fields,operation='read';const chain={select:f=>{fields=f;return chain;},eq:()=>chain,update:body=>{operation='update';calls.push({table,body});return chain;},insert:async body=>{calls.push({table,body});return {error:null};},single:async()=>({data:{user_id:'new-helper'},error:null}),maybeSingle:async()=>({data:table==='ciclik_helper_accounts'?{user_id:'new-helper'}:{role},error:null}),then:resolve=>resolve({data:[],error:null})};return chain;
 },auth:{admin:{createUser:async body=>{calls.push({action:'create',body});return {data:{user:{id:'new-helper'}}};},updateUserById:async(id,body)=>{calls.push({action:'reset',id,body});return {};},deleteUser:async id=>{calls.push({action:'delete',id});return {};}}}};
 const handler=createHelperHandler({service,verifyUser:async token=>token==='valid'?{id:'owner'}:null,allowedOrigins:['https://www.ciclik.com']});
 const request=(body,token='valid',origin='https://www.ciclik.com')=>new Request('https://fixture.invalid/manage-helper',{method:'POST',headers:{authorization:'Bearer '+token,origin},body:JSON.stringify(body)});
 return {handler,request,calls};
}
test('helper alias maps to an internal non-delivering identifier',()=>{assert.equal(helperEmail('ayudante'),'ayudante@helpers.ciclik.invalid');assert.throws(()=>helperEmail('admin@example.com'));});
test('operator cannot create or reset helper accounts',async()=>{const f=fixture('operator');for(const action of ['create','reset'])assert.equal((await f.handler(f.request({action,username:'ayudante',password}))).status,403);assert.equal(f.calls.length,0);});
test('admin creates only an operator and never returns its password',async()=>{const f=fixture();const response=await f.handler(f.request({action:'create',username:'ayudante',password}));assert.equal(response.status,201);const text=await response.text();assert(!text.includes(password));assert(f.calls.some(c=>c.table==='ciclik_users'&&c.body.role==='operator'));assert.equal(f.calls.find(c=>c.action==='create').body.email,'ayudante@helpers.ciclik.invalid');});
test('invalid token, foreign origin and weak password cannot create accounts',async()=>{const f=fixture();assert.equal((await f.handler(f.request({action:'create',username:'ayudante',password},'bad'))).status,401);assert.equal((await f.handler(f.request({action:'create',username:'ayudante',password},'valid','https://foreign.invalid'))).status,403);assert.equal((await f.handler(f.request({action:'create',username:'ayudante',password:'short'}))).status,400);assert.equal(f.calls.length,0);});
test('reset refuses an account whose role is no longer operator',async()=>{const f=fixture('admin');const response=await f.handler(f.request({action:'reset',username:'ayudante',password}));assert.equal(response.status,403);assert(!f.calls.some(c=>c.action==='reset'));});
