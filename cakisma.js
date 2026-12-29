'use strict';
// Yalnızca demo verisinde iki ayrı istek. Kazanan seçim kendiliğinden sona erer.
const {db}=require('./config');
async function main(){
 const pool=await db();
 try{
  const info=await pool.request().query(`
  IF DB_NAME()<>N'OtelDB' THROW 50060,N'Demo OtelDB veritabanını seçin.',1;
  DECLARE @g date=DATEADD(day,150,CAST(GETDATE() AS date)),@c date;
  SET @c=DATEADD(day,2,@g);
  SELECT TOP 2 m.MisafirID FROM dbo.Misafir m
  WHERE m.KimlikNo LIKE 'DEMO-%' AND m.Eposta LIKE '%@example.test' AND m.MisafirID<>31
    AND NOT EXISTS(SELECT 1 FROM dbo.vw_AktifSecim s WHERE s.MisafirID=m.MisafirID)
  ORDER BY m.MisafirID;
  SELECT TOP 1 o.OdaID,o.OdaNo,CONVERT(char(10),@g,23) Giris,CONVERT(char(10),@c,23) Cikis
  FROM dbo.Oda o WHERE o.Durum<>'bakimda'
    AND NOT EXISTS(SELECT 1 FROM dbo.vw_AktifSecim s WHERE s.OdaID=o.OdaID AND s.Giris<@c AND s.Cikis>@g)
    AND NOT EXISTS(SELECT 1 FROM dbo.Rezervasyon r WHERE r.OdaID=o.OdaID AND r.Durum<>'iptal' AND r.Giris<@c AND r.Cikis>@g)
  ORDER BY o.OdaID;`);
  const [guests,[room]]=info.recordsets;
  if(!room||guests.length!==2)throw Error('İki demo misafiri ve uygun oda gerekiyor.');
  console.log('İki misafir aynı tarih ve odayı istiyor.');console.table([room]);
  const results=await Promise.allSettled(guests.map(g=>pool.request()
   .input('MisafirID',g.MisafirID).input('OdaID',room.OdaID).input('Giris',room.Giris)
   .input('Cikis',room.Cikis).input('KisiSayisi',1).execute('dbo.sp_OdaSec')));
  const rows=results.map((r,i)=>({Misafir:guests[i].MisafirID,Secim:r.value?.recordset?.[0]?.SecimID??null,
   Hata:r.reason?.number??0,Sonuc:r.reason?.message||'Geçici seçim kabul edildi'}));
  console.table(rows);
  const active=(await pool.request().input('o',room.OdaID).input('g',room.Giris).input('c',room.Cikis)
   .query('SELECT SecimID FROM dbo.vw_AktifSecim WHERE OdaID=@o AND Giris<@c AND Cikis>@g')).recordset;
  if(active.length!==1||!rows.some(r=>r.Secim===active[0].SecimID)||!rows.some(r=>r.Hata===50050))
   throw Error('FAIL • Bir kabul ve bir 50050 hatası bekleniyordu.');
  console.log('PASS • Tek etkin seçim kaldı. Kesin rezervasyon ve ödeme oluşmadı. Seçim 5 dakika sonra sona erer.');
 }finally{await pool.close()}
}
main().catch(err=>{console.error(err.message);process.exitCode=1});
