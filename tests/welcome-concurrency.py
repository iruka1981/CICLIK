"""Solo PostgreSQL local: ejecutar tras welcome-fixture.sql, propuesta SQL y welcome-delay.sql."""
import subprocess,time
base=['docker','--host=unix:///var/run/docker.sock','exec','-i','ciclik-welcome-test','psql','-U','postgres','-d','ciclik_test_v3','-v','ON_ERROR_STOP=1','-At']
first=subprocess.Popen(base,stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
first.stdin.write("begin; select pg_advisory_xact_lock(hashtextextended('ciclik_wallet:00000000-0000-0000-0000-000000000003',0)); insert into public.ciclik_transactions(user_id,amount,description) values('00000000-0000-0000-0000-000000000003',-15,'market_purchase'); select pg_sleep(2); commit;\n")
first.stdin.close();first.stdin=None
# La segunda conexión debe esperar al lock de la primera y ver su débito confirmado.
time.sleep(.5)
second=subprocess.run(base,input="insert into public.ciclik_transactions(user_id,amount,description) values('00000000-0000-0000-0000-000000000003',-15,'transfer_out');\n",capture_output=True,text=True)
out,err=first.communicate(timeout=10)
assert first.returncode==0,err
assert second.returncode!=0 and 'ciclik_insufficient_balance' in second.stderr,second.stderr
result=subprocess.check_output(base,input="select sum(amount) from public.ciclik_transactions where user_id='00000000-0000-0000-0000-000000000003';",text=True).strip()
assert result=='5',result
print('Concurrencia correcta: de dos débitos de 15 con saldo 20, solo uno se confirma; saldo final 5.')
