"""Run after local fixture/SQL tests; never connects to Supabase."""
import concurrent.futures, subprocess
container = 'ciclik-members-test'
def query(sql):
    p = subprocess.run(['docker','exec','-i',container,'psql','-U','postgres','-At','-v','ON_ERROR_STOP=1'],input=sql,text=True,capture_output=True,check=True)
    return p.stdout.strip()
query("update public.ciclik_users set role='admin' where user_id='00000000-0000-0000-0000-000000000004'")
def award(actor):
    return query(f"set role authenticated;select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-{actor:012}',false);select public.ciclik_admin_reward_collaboration('00000000-0000-0000-0000-000000000003',current_date-1,'concurrent fixture','20000000-0000-0000-0000-{actor:012}');")
with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
    list(pool.map(award,[1,4]))
assert query("select count(*)=1 and sum(t.amount)=90 from ciclik_private.collaboration_rewards r join public.ciclik_transactions t on t.id=r.transaction_id where r.collaboration_day=current_date-1")=='t'
print('Two administrators concurrently: exactly one 90 Ciclik reward, PASS')
