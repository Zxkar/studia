
import base64,json,time,urllib.request as r,urllib.error as e
def b(o):return base64.urlsafe_b64encode(json.dumps(o).encode()).decode().strip('=')
import os
tokens={}
for i in ['a','b']:
 data=json.load(r.urlopen(r.Request('http://'+os.environ['FIREBASE_AUTH_EMULATOR_HOST']+'/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake',data=b'{"returnSecureToken":true}',headers={"Content-Type":"application/json"})))
 tokens[i]=data['idToken']
 if i=='a': owner=data['localId']
def test(user,m,path,expected,**values):
 token=tokens.get(user)
 req=r.Request('http://'+os.environ['FIRESTORE_EMULATOR_HOST']+'/v1/projects/demo-studia/databases/(default)/documents/users/'+owner+'/'+path,data=json.dumps(dict(fields={k:dict(stringValue=v) for k,v in values.items()})).encode() if m=="PATCH" else None,headers={"Content-Type":"application/json",**({"Authorization":"Bearer "+token} if user else {})}, method=m)
 try:code=r.urlopen(req).status
 except e.HTTPError as err:code=err.code
 print(user,m,path,code)
 assert code==expected
for path,kw in [('items/task',dict(title='a')),('devices/dev',dict(token='test'))]:
 test('a','PATCH',path,200,**kw)
 test('a','PATCH',path,200,uid=owner,**kw)
 test('a','GET',path,200)
 test('a','GET',path.split('/')[0],200)
 test('a','PATCH',path,403,uid='b',**kw)
 for u in ['b','']:
  test(u,'GET',path,403)
  test(u,'PATCH',path,403,**kw)
  test(u,'DELETE',path,403)
 test('a','DELETE',path,200)
test('a','PATCH','items/a/private/c',403,title='test')
test('a','PATCH','devices/test',403,token='')

