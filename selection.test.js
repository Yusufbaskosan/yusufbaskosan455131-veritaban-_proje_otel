const test=require('node:test'),assert=require('node:assert/strict');
const {selection,rating}=require('../backend/services/selection');
const vm=require('node:vm'),fs=require('node:fs'),path=require('node:path');
const u={MisafirID:31},b={OdaID:1,Giris:'2027-02-10',Cikis:'2027-02-13',KisiSayisi:2};
const y={RezervasyonID:9,Hizmet:5,Temizlik:1,Metin:'  Harika  '};
test('Misafir ve süre istemciden alınmaz',()=>assert.deepEqual(selection({...b,MisafirID:50,BitisUTC:'2031-01-01'},u),{...b,MisafirID:31}));
test('Seçim için tarihler ve kişi sayısı kontrol edilir',()=>{for(const x of [{Giris:b.Cikis},{Cikis:'2027-02-29'},{KisiSayisi:0},{OdaID:0}])assert.throws(()=>selection({...b,...x},u),{status:400})});
test('Yorum yalnızca rezervasyon ve oturumla ilişkilendirilir',()=>assert.deepEqual(rating({...y,OdaTipiID:2,MisafirID:88,Ornek:1},u),{...y,Metin:'Harika',MisafirID:31}));
test('İki farklı yıldız alanında sınırlar korunur',()=>{for(const k of ['Hizmet','Temizlik'])for(const n of [null,0,6,1.5,'x',true,[]])assert.throws(()=>rating({...y,[k]:n},u),{status:400})});
test('Yorum boş veya 600 karakterden uzun olamaz',()=>{for(const Metin of ['   ','y'.repeat(601)])assert.throws(()=>rating({...y,Metin},u),{status:400})});
function controller(rows){
 const source=fs.readFileSync(path.join(__dirname,'../backend/controllers/api.js'),'utf8');
 const calls=[],routes={},router={get(){},post(url,g,f){routes[url]=f}};
 vm.runInNewContext(source.slice(source.indexOf('const experience='),source.indexOf('module.exports=router')),{
  router,guest:()=>{},run:f=>f,require:()=>({selection,rating}),...require('../backend/services/validation'),
  query:async(sql,params)=>{calls.push(params);return rows},proc:async(sql,params)=>{calls.push(params);return [{RezervasyonID:9}]}
 });
 return {calls,run:()=>routes['/secimler/:id/onay']({user:u,params:{id:'12'},body:{BeklenenTutar:7300,MisafirID:111,OdaID:6}},{status(n){assert.equal(n,201);return this},json:r=>r})};
}
test('Süresi dolmuş veya başkasına ait seçim onaya ulaşmaz (mock)',async()=>{const c=controller([]);await assert.rejects(c.run(),{status:409});assert.equal(c.calls.length,1);assert.equal(c.calls[0].mid,31)});
test('Onayda sunucudaki oda ve oturum sahibi kullanılır (mock)',async()=>{const c=controller([b]);await c.run();assert.deepEqual({...c.calls[1]},{...b,MisafirID:31,SecimID:12,BeklenenTutar:7300})});
