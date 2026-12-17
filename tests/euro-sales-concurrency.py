import subprocess,concurrent.futures,json
base=['docker','--host=unix:///var/run/docker.sock','exec','-i','ciclik-cash-test','psql','-U','postgres','-v','ON_ERROR_STOP=1','-At']
uid='00000000-0000-0000-0000-000000000002'
def sale(request):
 sql=f"set role authenticated;select set_config('request.jwt.claim.sub','{uid}',false);select public.ciclik_record_euro_sale('{request}','bizum','[{{\"category_id\":\"tops\",\"quantity\":1}}]');"
 out=subprocess.check_output(base,input=sql,text=True)
 return json.loads(out.strip().splitlines()[-1])
# Dos dispositivos distintos del mismo ayudante deben guardar ambas ventas.
with concurrent.futures.ThreadPoolExecutor(2) as pool:
 a,b=list(pool.map(sale,['20000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000002']))
assert a['id']!=b['id']
# Dos reintentos de la misma venta deben devolver un solo ticket.
with concurrent.futures.ThreadPoolExecutor(2) as pool:
 a,b=list(pool.map(sale,['20000000-0000-0000-0000-000000000003']*2))
assert a['id']==b['id']
assert sum(not x['already_processed'] for x in [a,b])==1
out=subprocess.check_output(base,input="select count(*) from ciclik_private.euro_sales where request_id::text like '20000000-%';",text=True).strip()
assert out=='3',out
print('Concurrencia: 2 dispositivos de la misma cuenta guardan 2 ventas; 2 reintentos comparten un ticket, sin duplicados.')
