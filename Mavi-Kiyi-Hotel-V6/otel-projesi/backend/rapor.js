'use strict';
const fs=require('node:fs'),path=require('node:path');
const project=(...parts)=>path.join(__dirname,'..',...parts);
function fillReport(rows,tests){
 if(rows.length!==2||tests.length!==5||rows[0].Satir!==rows[1].Satir||!rows[0].Satir||rows[0].Eslesen!==rows[1].Eslesen||rows.some(x=>x.Tekrar!==30||!Number.isFinite(x.Ortalama_ms)))throw Error('Ölçüm sayıları tutarsız, PDF yazılmadı.');
 const data=fs.readFileSync(project('docs','Proje-Raporu.pdf'));
 // Şablondaki sabit uzunluklu ASCII alanlar PDF nesnelerinin ofsetlerini korur.
 function put(key,value){
  const slot='['+key+']',index=data.indexOf(slot),text=String(value);
  if(index<0||data.lastIndexOf(slot)!==index||text.length>slot.length||!/^[0-9.,/ -]+$/.test(text))throw Error('PDF alanını kontrol edin: '+key);
  data.write(text.padEnd(slot.length),index,slot.length,'ascii');
 }
 const fmt=n=>n.toFixed(4).replace('.',',');
 rows.forEach((row,i)=>{
  put('satir.'+(i+1),row.Satir);put('adet.'+(i+1),row.Eslesen);put('ortalama.'+(i+1),fmt(row.Ortalama_ms));
 });
 put('sure.farki',fmt(rows[0].Ortalama_ms-rows[1].Ortalama_ms));
 put('test.orani',tests.filter(t=>t.Sonuc==='PASS').length+' / 5');
 return data;
}
async function run(){
 const pool=await require('./config').db();
 try{
  const sqlPart=(name,match)=>{
   const part=fs.readFileSync(project('database',name),'utf8').split(/^\s*GO\s*$/mi).find(batch=>batch.includes(match));
   if(!part)throw Error(name+' içinde deney bulunamadı.');return part;
  };
  const current=(await pool.request().query('SELECT DB_NAME() AS db')).recordset[0].db;
  if(current.toLowerCase()!=='oteldb')throw Error('Bu komut yalnızca yerel OtelDB örneği içindir.');
  const checks=(await pool.request().batch(sqlPart('10_CAKISMA_DEMO.sql','DECLARE @sonuc'))).recordset;
  console.table(checks);
  const rows=(await pool.request().batch(sqlPart('05_indeks_testi.sql','IX_Olcum_OdaTarih'))).recordset;
  rows.sort((a,b)=>Number(a.Durum.endsWith('li'))-Number(b.Durum.endsWith('li')));
  console.table(rows);
  const dest=project('docs','Proje-Raporu-Olcumlu.pdf');
  const pdf=fillReport(rows,checks);
  fs.writeFileSync(dest,pdf);
  fs.writeFileSync(project('docs','yerel-sonuc.json'),JSON.stringify({zaman:new Date().toISOString(),rows,checks},null,2));
  console.log('Ölçümlü rapor:',dest);
  if(checks.some(r=>r.Sonuc!=='PASS')){console.error('Başarısız denemeleri inceleyin.');process.exitCode=1}
 }finally{await pool.close()}
}
module.exports=fillReport;
if(require.main===module)run().catch(e=>{console.error('Rapor hazırlanamadı:',e.message);process.exitCode=1});
