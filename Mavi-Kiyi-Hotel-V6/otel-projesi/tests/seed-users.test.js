const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const {hash,verify}=require('../backend/services/auth');
const source=fs.readFileSync(require('node:path').join(__dirname,'../backend/seed-users.js'),'utf8');
async function run(initial){
 let data=structuredClone(initial),staged,committed=false,rolled=false;const proc={exitCode:0};
 class Transaction{async begin(){staged=structuredClone(data)}async commit(){data=staged;committed=true}async rollback(){rolled=true}}
 async function query(s,p){if(s.startsWith('SELECT'))return staged.filter(r=>r.KullaniciAdi===p.old||r.KullaniciAdi===p.name||(p.mid!==null&&r.MisafirID===p.mid)||(p.pid!==null&&r.PersonelID===p.pid));
  if(s.startsWith('UPDATE')){const r=staged.find(r=>r.KullaniciID===p.id);r.KullaniciAdi=p.name;r.SifreHash=p.pw}
  else if(s.startsWith('INSERT'))staged.push({KullaniciID:100+staged.length,KullaniciAdi:p.name,SifreHash:p.pw,Rol:p.role,MisafirID:p.mid,PersonelID:p.pid});
  else throw Error('Beklenmeyen SQL');
  return [];
 }
 await vm.runInNewContext(source,{require:k=>({'./config':{db:async()=>({close:async()=>{}}),sql:{Transaction,ISOLATION_LEVEL:{SERIALIZABLE:1}}},'./repositories/db':{query},'./services/auth':{hash}}[k]),console:{log(){},error(){}},process:proc});
 return {data,committed,rolled,exitCode:proc.exitCode};
}
const legacy=[{KullaniciID:1,KullaniciAdi:'misafir',Rol:'misafir',MisafirID:31,PersonelID:null},{KullaniciID:2,KullaniciAdi:'resepsiyon',Rol:'resepsiyon',MisafirID:null,PersonelID:1},{KullaniciID:3,KullaniciAdi:'yonetici',Rol:'yonetici',MisafirID:null,PersonelID:2}];
test('demo güncellemesi hesap ilişkilerini ve ID’leri korur (sahte veritabanı)',async()=>{const result=await run(legacy);assert.equal(result.committed,true);assert.deepEqual(result.data.map(r=>r.KullaniciID),[1,2,3]);assert.deepEqual(result.data.map(r=>r.KullaniciAdi),['yusuf','betül','hakan']);for(const r of result.data)assert.equal(verify(r.KullaniciAdi+'123',r.SifreHash),true);const again=await run(result.data);assert.equal(again.data.length,3);assert.equal(again.committed,true)});
test('başka kullanıcıyla çakışmada güncelleme geri alınır (sahte veritabanı)',async()=>{const initial=[...legacy,{KullaniciID:42,KullaniciAdi:'hakan',Rol:'misafir',MisafirID:42,PersonelID:null}];const r=await run(initial);assert.equal(r.committed,false);assert.equal(r.rolled,true);assert.deepEqual(r.data,initial);assert.equal(r.exitCode,1)});
test('yeni kurulumda üç isimli demo hesabı oluşturulur (sahte veritabanı)',async()=>{const r=await run([]);assert.equal(r.committed,true);assert.equal(r.data.length,3);assert.deepEqual(r.data.map(x=>x.Rol),['misafir','resepsiyon','yonetici'])});
