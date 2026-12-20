# Run: pip install playwright; python tests/password-recovery-ui.py
# All auth requests are mocked; no real user accounts or email are changed.
import sys,json,time,base64,mimetypes,os,shutil,urllib.request
from pathlib import Path
from playwright.sync_api import sync_playwright
root=Path(__file__).resolve().parents[1]
sdk=urllib.request.urlopen('https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2').read().decode('utf-8')
user={'id':'00000000-0000-4000-8000-000000000123','email':'fixture@example.test','aud':'authenticated','role':'authenticated','app_metadata':{'provider':'email'},'user_metadata':{},'created_at':'2026-01-01T00:00:00Z'}
def b64(obj):return base64.urlsafe_b64encode(json.dumps(obj).encode()).decode().rstrip('=')
token=b64({'alg':'HS256','typ':'JWT'})+'.'+b64({'sub':user['id'],'exp':int(time.time())+3600,'iat':int(time.time()),'aud':'authenticated'})+'.fixture'
fragment='#access_token='+token+'&refresh_token=fixture-refresh&expires_in=3600&token_type=bearer&type=recovery'
print('starting playwright',flush=True)
with sync_playwright() as p:
 print('launching chrome',flush=True)
 browser=p.chromium.launch(executable_path=os.environ.get('CHROME_PATH') or shutil.which('chromium') or shutil.which('google-chrome') or 'C:/Program Files/Google/Chrome/Application/chrome.exe',headless=True,args=['--disable-gpu','--renderer-process-limit=1'])
 print('browser ready',flush=True)
 for remember in [False,True]:
  context=browser.new_context(viewport={'width':390,'height':844});updates=[];requests=[];errors=[]
  def route(r):
   req=r.request;u=req.url;requests.append((req.method,u.split('#')[0]))
   if 'cdn.jsdelivr.net/npm/@supabase/supabase-js@2' in u:return r.fulfill(content_type='application/javascript',body=sdk)
   if 'nlrodtqqrkqqzelhtnqd.supabase.co' in u:
    if req.method=='PUT':updates.append(req.post_data_json);return r.fulfill(json=user)
    if '/auth/v1/user' in u:return r.fulfill(json=user)
    if '/auth/v1/logout' in u:return r.fulfill(status=204)
    if '/auth/v1/recover' in u:return r.fulfill(json={})
    return r.fulfill(status=400,json={'message':'unexpected mock auth call'})
   if u.startswith('http://ciclik.test/'):
    from urllib.parse import urlparse,unquote
    rel=unquote(urlparse(u).path).lstrip('/') or 'index.html';f=root/rel
    if f.suffix.lower() in ['.png','.jpg','.webp']:return r.fulfill(content_type='image/svg+xml',body='<svg xmlns="http://www.w3.org/2000/svg" width="125" height="60"><text y="40">Ciclik</text></svg>')
    if f.is_file():return r.fulfill(body=f.read_bytes(),content_type=mimetypes.guess_type(str(f))[0] or 'application/octet-stream')
   r.abort()
  context.route('**/*',route)
  context.add_init_script("localStorage.setItem('ciclikLang','es');localStorage.setItem('ciclikRememberSession','"+str(remember).lower()+"');")
  page=context.new_page();page.on('pageerror',lambda e:errors.append(str(e)))
  print('opening recovery',flush=True)
  page.goto('http://ciclik.test/'+fragment,timeout=15000)
  print('opened recovery page',flush=True)
  page.locator('#resetForm').wait_for(state='visible')
  assert page.url=='http://ciclik.test/reset-password.html',page.url
  assert page.locator('#save').inner_text()=='GUARDAR CONTRASEÑA'
  assert page.evaluate('document.documentElement.scrollWidth <= innerWidth')
  page.reload();page.locator('#resetForm').wait_for(state='visible')
  page.goto('http://ciclik.test/#error=access_denied&error_code=otp_expired')
  page.locator('#resendForm').wait_for(state='visible');assert page.locator('#resetForm').is_hidden()
  page.goto('http://ciclik.test/'+fragment);page.locator('#resetForm').wait_for(state='visible')
  page.locator('#newPassword').fill('Example-test-987!');page.locator('#confirmPassword').fill('Different-test-987!');page.locator('#save').click()
  assert 'no coinciden' in page.locator('#status').inner_text();assert len(updates)==0
  page.locator('#ca').click();assert 'no coincideixen' in page.locator('#status').inner_text()
  page.locator('#es').click();page.locator('#confirmPassword').fill('Example-test-987!')
  if os.environ.get('RECOVERY_SCREENSHOT_PATH'):page.screenshot(path=os.environ['RECOVERY_SCREENSHOT_PATH'],full_page=True)
  page.evaluate("document.getElementById('resetForm').requestSubmit(); document.getElementById('resetForm').requestSubmit()");page.get_by_role('heading',name='Contraseña actualizada',exact=True).wait_for()
  assert len(updates)==1 and updates[0].get('password')=='Example-test-987!', updates;assert page.locator('#resetForm').is_hidden()
  assert page.evaluate("sessionStorage.getItem('ciclikPasswordRecovery')") is None
  assert not errors,errors
  page.reload();page.locator('#resendForm').wait_for(state='visible');assert page.locator('#resetForm').is_hidden()
  page.locator('#recoveryEmail').fill('fixture@example.test');page.locator('#resend').click();page.wait_for_function("document.getElementById('status').textContent.includes('recibirás')")
  page.goto('http://ciclik.test/#error=access_denied&error_code=otp_expired&error_description=Expired')
  page.locator('#resendForm').wait_for(state='visible');assert '#' not in page.url
  assert page.locator('#resetForm').is_hidden();assert len(updates)==1
  print('PASS: legacy home redirect, real SDK token/session, mobile fit, reload, mismatch, CA/ES, one update, success/logout, reuse, expired and resend; remember='+str(remember),flush=True)
  context.close()
 browser.close()

