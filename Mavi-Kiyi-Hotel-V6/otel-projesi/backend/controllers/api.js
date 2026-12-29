const express=require('express'),jwt=require('jsonwebtoken');
const {db,sql}=require('../config');
const {query,proc}=require('../repositories/db');
const {hash,verify}=require('../services/auth');
const {AppError,int,date,range,str,amount}=require('../services/validation');
const hotel=require('../services/hotel');
const models=require('../entities/models'),auth=require('../middleware/auth');
const router=express.Router(),staff=auth('resepsiyon','yonetici'),admin=auth('yonetici'),guest=auth('misafir');
const run=fn=>(req,res,next)=>Promise.resolve(fn(req,res)).catch(next);
const send=(res,data)=>res.json(data);
router.get('/health',run(async(req,res)=>send(res,{ok:true,db:(await query('SELECT DB_NAME() db'))[0].db})));
router.post('/auth/register',run(async(req,res)=>{
 const b=req.body, p={Ad:str(b.Ad,'Ad',60),Soyad:str(b.Soyad,'Soyad',60),KimlikNo:str(b.KimlikNo,'Kimlik',30),Telefon:str(b.Telefon,'Telefon',25),Eposta:str(b.Eposta,'E-posta',254).toLowerCase(),DogumTarihi:date(b.DogumTarihi,'Doğum tarihi'),KullaniciAdi:str(b.KullaniciAdi,'Kullanıcı adı')};
 const password=str(b.Sifre,'Şifre',128);if(password.length<8)throw new AppError(400,'Şifre en az 8 karakter olmalı.');
 if(!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(p.Eposta))throw new AppError(400,'E-posta geçersiz.');
 if(p.DogumTarihi>new Date().toISOString().slice(0,10))throw new AppError(400,'Doğum tarihi gelecekte olamaz.');
 const tx=new sql.Transaction(await db());await tx.begin();
 try{const m=await query('INSERT Misafir(Ad,Soyad,KimlikNo,Telefon,Eposta,DogumTarihi) OUTPUT inserted.MisafirID VALUES(@Ad,@Soyad,@KimlikNo,@Telefon,@Eposta,@DogumTarihi)',p,tx);
 await query("INSERT Kullanici(KullaniciAdi,SifreHash,Rol,MisafirID) VALUES(@KullaniciAdi,@SifreHash,'misafir',@MisafirID)",{KullaniciAdi:p.KullaniciAdi,SifreHash:hash(password),MisafirID:m[0].MisafirID},tx);
 await tx.commit();res.status(201).json({message:'Kayıt başarılı.'});}catch(e){await tx.rollback().catch(()=>{});throw e}
}));
router.post('/auth/login',run(async(req,res)=>{
 const name=str(req.body.KullaniciAdi,'Kullanıcı adı'),pw=str(req.body.Sifre,'Şifre',128);
 const u=(await query('SELECT KullaniciID,KullaniciAdi,SifreHash,Rol,MisafirID,PersonelID FROM Kullanici WHERE KullaniciAdi=@name',{name}))[0];
 if(!u||!verify(pw,u.SifreHash))throw new AppError(401,'Kullanıcı adı veya şifre yanlış.');
 delete u.SifreHash;send(res,{user:u,token:jwt.sign(u,process.env.JWT_SECRET,{expiresIn:'8h',algorithm:'HS256'})});
}));
router.get('/oda-tipleri',run(async(req,res)=>send(res,await query('SELECT * FROM OdaTipi ORDER BY TipAdi'))));
router.get('/hizmetler',staff,run(async(req,res)=>send(res,await query('SELECT * FROM EkHizmet ORDER BY HizmetAdi'))));
router.get('/odalar/bos',run(async(req,res)=>send(res,await hotel.availability(req.query))));
router.get('/odalar/:id/gecelik',auth(),run(async(req,res)=>{
 const OdaID=int(req.params.id,'Oda'),{Giris,Cikis}=range(req.query);
 const rows=await query(`WITH Geceler AS (SELECT CAST(@Giris AS date) Tarih UNION ALL SELECT DATEADD(day,1,Tarih) FROM Geceler WHERE DATEADD(day,1,Tarih)<CAST(@Cikis AS date)) SELECT g.Tarih,dbo.fn_OdaTutari(@OdaID,g.Tarih,DATEADD(day,1,g.Tarih)) Fiyat FROM Geceler g WHERE EXISTS(SELECT 1 FROM Oda WHERE OdaID=@OdaID) OPTION(MAXRECURSION 365)`,{OdaID,Giris,Cikis});
 if(!rows.length)throw new AppError(404,'Oda bulunamadı.');send(res,rows);
}));
router.get('/rezervasyonlar',auth(),run(async(req,res)=>send(res,await query(`SELECT r.*,o.OdaNo,t.TipAdi,CASE WHEN EXISTS(SELECT 1 FROM dbo.KategoriYorumu y WHERE y.RezervasyonID=r.RezervasyonID) THEN 1 ELSE 0 END YorumVar,k.KonaklamaID,k.GercekGiris,k.GercekCikis,m.Ad,m.Soyad,p.Tutar OdemeTutari,p.OdemeTuru,(SELECT SUM(g.Fiyat) FROM dbo.RezervasyonGece g WHERE g.RezervasyonID=r.RezervasyonID) SabitOdaTutari FROM Rezervasyon r JOIN Oda o ON o.OdaID=r.OdaID JOIN OdaTipi t ON t.OdaTipiID=o.OdaTipiID JOIN Misafir m ON m.MisafirID=r.MisafirID LEFT JOIN Konaklama k ON k.RezervasyonID=r.RezervasyonID LEFT JOIN Odeme p ON p.KonaklamaID=k.KonaklamaID WHERE (@mid IS NULL OR r.MisafirID=@mid) ORDER BY r.Giris DESC,r.RezervasyonID DESC`,{mid:req.user.Rol==='misafir'?req.user.MisafirID:null}))));
router.post('/rezervasyonlar',guest,run(async(req,res)=>res.status(201).json((await hotel.reserve(req.body,req.user))[0])));
router.put('/rezervasyonlar/:id/iptal',guest,run(async(req,res)=>{
 const rows=await query("UPDATE Rezervasyon SET Durum='iptal' WHERE RezervasyonID=@id AND MisafirID=@mid AND Durum IN ('onayli','beklemede') AND NOT EXISTS(SELECT 1 FROM Konaklama WHERE Konaklama.RezervasyonID=Rezervasyon.RezervasyonID); SELECT @@ROWCOUNT AS affected",{id:int(req.params.id,'Rezervasyon'),mid:req.user.MisafirID});
 if(!rows[0]?.affected)throw new AppError(404,'İptal edilebilir rezervasyon bulunamadı.');send(res,{message:'İptal edildi.'});
}));
// Final revizyon: fiyatı saklanan rezervasyon, resepsiyon takvimi ve walk-in işlemleri.
router.get('/rezervasyonlar/:id/geceler',auth(),run(async(req,res)=>{
 const id=int(req.params.id,'Rezervasyon'),mid=req.user.Rol==='misafir'?req.user.MisafirID:null;
 const own=await query('SELECT RezervasyonID FROM dbo.Rezervasyon WHERE RezervasyonID=@id AND (@mid IS NULL OR MisafirID=@mid)',{id,mid});
 if(!own.length)throw new AppError(404,'Rezervasyon bulunamadı.');
 send(res,await query('SELECT Tarih,Fiyat FROM dbo.RezervasyonGece WHERE RezervasyonID=@id ORDER BY Tarih',{id}));
}));
router.get('/resepsiyon/takvim',staff,run(async(req,res)=>{
 const {Giris,Cikis}=range(req.query);
 send(res,await proc('sp_ResepsiyonTakvimi',{Baslangic:Giris,Bitis:Cikis}));
}));
router.get('/resepsiyon/misafirler',staff,run(async(req,res)=>{
 const a=String(req.query.arama||'').trim().slice(0,100);
 send(res,await query("SELECT TOP 100 MisafirID,Ad,Soyad,Telefon,Eposta FROM dbo.Misafir WHERE CONCAT(Ad,N' ',Soyad) LIKE @q OR Telefon LIKE @q OR Eposta LIKE @q ORDER BY Ad,Soyad",{q:'%'+a+'%'}));
}));
router.post('/resepsiyon/misafirler',staff,run(async(req,res)=>{
 const b=req.body,p={Ad:str(b.Ad,'Ad',60),Soyad:str(b.Soyad,'Soyad',60),KimlikNo:str(b.KimlikNo,'Kimlik',30),Telefon:str(b.Telefon,'Telefon',25),Eposta:str(b.Eposta,'E-posta',254).toLowerCase(),DogumTarihi:date(b.DogumTarihi,'Doğum tarihi')};
 if(!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(p.Eposta))throw new AppError(400,'E-posta geçersiz.');
 if(p.DogumTarihi>new Date().toISOString().slice(0,10))throw new AppError(400,'Doğum tarihi gelecekte olamaz.');
 const rows=await query('INSERT dbo.Misafir(Ad,Soyad,KimlikNo,Telefon,Eposta,DogumTarihi) OUTPUT inserted.MisafirID,inserted.Ad,inserted.Soyad VALUES(@Ad,@Soyad,@KimlikNo,@Telefon,@Eposta,@DogumTarihi)',p);
 res.status(201).json(rows[0]);
}));
router.post('/resepsiyon/rezervasyon',staff,run(async(req,res)=>{
 const mid=int(req.body.MisafirID,'Misafir');
 res.status(201).json((await hotel.reserve(req.body,{MisafirID:mid}))[0]);
}));
router.get('/resepsiyon/folyo/:id',staff,run(async(req,res)=>{
 const id=int(req.params.id,'Konaklama');
 const totals=await hotel.total(id);if(!totals.length)throw new AppError(404,'Konaklama bulunamadı.');
 const services=await query('SELECT h.HizmetAdi,k.Adet,k.BirimFiyat,k.Adet*k.BirimFiyat Tutar,k.Tarih FROM dbo.KonaklamaHizmeti k JOIN dbo.EkHizmet h ON h.HizmetID=k.HizmetID WHERE k.KonaklamaID=@id ORDER BY k.Tarih',{id});
 const payments=await query('SELECT Tutar,OdemeTuru,Tarih FROM dbo.Odeme WHERE KonaklamaID=@id',{id});
 send(res,{toplam:totals[0],hizmetler:services,odemeler:payments});
}));
router.get('/resepsiyon/rezervasyon/:id',staff,run(async(req,res)=>{
 const rows=await query(`SELECT r.RezervasyonID,r.Giris,r.Cikis,r.Durum,r.KisiSayisi,m.Ad,m.Soyad,o.OdaNo,o.Durum OdaDurumu,k.KonaklamaID,k.GercekCikis,CASE WHEN r.Durum='onayli' AND k.KonaklamaID IS NULL AND CAST(GETDATE() AS date)>=r.Giris AND CAST(GETDATE() AS date)<r.Cikis AND o.Durum='bos' THEN 1 ELSE 0 END GirisUygun FROM Rezervasyon r JOIN Misafir m ON m.MisafirID=r.MisafirID JOIN Oda o ON o.OdaID=r.OdaID LEFT JOIN Konaklama k ON k.RezervasyonID=r.RezervasyonID WHERE r.RezervasyonID=@id`,{id:int(req.params.id,'Rezervasyon kodu')});
 if(!rows.length)throw new AppError(404,'Rezervasyon bulunamadı.');send(res,rows[0]);
}));
router.get('/resepsiyon/gunluk',staff,run(async(req,res)=>send(res,await query('SELECT * FROM vw_GunlukGirisCikis ORDER BY OdaNo'))));
router.get('/resepsiyon/odalar',staff,run(async(req,res)=>send(res,await query('SELECT * FROM vw_OdaDurum ORDER BY OdaNo'))));
router.get('/resepsiyon/acik',staff,run(async(req,res)=>send(res,await query('SELECT k.KonaklamaID,k.RezervasyonID,o.OdaNo,m.Ad,m.Soyad,k.GercekGiris FROM Konaklama k JOIN Rezervasyon r ON r.RezervasyonID=k.RezervasyonID JOIN Oda o ON o.OdaID=r.OdaID JOIN Misafir m ON m.MisafirID=r.MisafirID WHERE k.GercekCikis IS NULL ORDER BY o.OdaNo'))));
router.post('/resepsiyon/check-in',staff,run(async(req,res)=>res.status(201).json((await hotel.checkIn(req.body,req.user))[0])));
router.post('/resepsiyon/hizmet',staff,run(async(req,res)=>{await hotel.service(req.body);res.status(201).json({message:'Hizmet eklendi.'})}));
router.get('/resepsiyon/tutar/:id',staff,run(async(req,res)=>{const r=await hotel.total(req.params.id);if(!r.length)throw new AppError(404,'Konaklama bulunamadı.');send(res,r[0])}));
router.post('/resepsiyon/check-out',staff,run(async(req,res)=>send(res,(await hotel.checkOut(req.body,req.user))[0])));
router.post('/resepsiyon/temizlik',staff,run(async(req,res)=>{await hotel.clean(req.body,req.user);send(res,{message:'Oda hazır.'})}));
// Revizyon 3: veritabanından gelen gerçek sayaçlar ve simülasyon bildirimleri.
router.get('/bildirimler',auth(),run(async(req,res)=>send(res,await query(`SELECT TOP 100 b.BildirimID,b.RezervasyonID,b.Tur,b.Baslik,b.Mesaj,b.Tarih,b.Durum FROM Bildirim b JOIN Rezervasyon r ON r.RezervasyonID=b.RezervasyonID WHERE (@mid IS NULL OR r.MisafirID=@mid) ORDER BY b.BildirimID DESC`,{mid:req.user.Rol==='misafir'?req.user.MisafirID:null}))));
router.get('/admin/ozet',admin,run(async(req,res)=>send(res,(await query(`SELECT (SELECT COUNT(*) FROM Oda) Odalar,(SELECT COUNT(*) FROM Misafir) Misafirler,(SELECT COUNT(*) FROM Rezervasyon) Rezervasyonlar,(SELECT COUNT(*) FROM Konaklama WHERE GercekCikis IS NULL) AcikKonaklama,(SELECT COUNT(*) FROM Oda WHERE Durum='bos') BosOdalar,(SELECT COUNT(*) FROM Oda WHERE Durum='dolu') DoluOdalar,(SELECT COUNT(*) FROM Oda WHERE Durum='temizlikte') Temizlikte,(SELECT COUNT(*) FROM Oda WHERE Durum='bakimda') Bakimda`))[0])));
router.get('/admin/trend',admin,run(async(req,res)=>send(res,await query(`WITH Aylar AS (SELECT DATEADD(month,-5,DATEFROMPARTS(YEAR(GETDATE()),MONTH(GETDATE()),1)) Ay UNION ALL SELECT DATEADD(month,1,Ay) FROM Aylar WHERE Ay<DATEFROMPARTS(YEAR(GETDATE()),MONTH(GETDATE()),1)) SELECT a.Ay,COALESCE((SELECT SUM(Tutar) FROM Odeme WHERE Tarih>=a.Ay AND Tarih<DATEADD(month,1,a.Ay)),0) Gelir,(SELECT COUNT(*) FROM Rezervasyon WHERE Giris>=a.Ay AND Giris<DATEADD(month,1,a.Ay) AND Durum<>'iptal') Rezervasyon FROM Aylar a ORDER BY a.Ay OPTION(MAXRECURSION 6)`))));
router.get('/admin/rapor',admin,run(async(req,res)=>send(res,(await hotel.report(req.query))[0])));
router.get('/admin/loglar',admin,run(async(req,res)=>send(res,await query('SELECT TOP 100 * FROM IslemLog ORDER BY LogID DESC'))));
function model(req){if(!Object.hasOwn(models,req.params.type))throw new AppError(404,'Kaynak bulunamadı.');return models[req.params.type]}
function fields(req,m){const p={};for(const f of m.fields){if(!Object.hasOwn(req.body,f))throw new AppError(400,f+' alanı gerekli.');const val=req.body[f];if(val!==null&&!['number','string'].includes(typeof val))throw new AppError(400,f+' geçersiz.');p[f]=val}return p}
router.get('/admin/:type',admin,run(async(req,res)=>{const m=model(req);send(res,await query('SELECT * FROM '+m.table+' ORDER BY '+m.id))}));
router.post('/admin/:type',admin,run(async(req,res)=>{const m=model(req);const p=fields(req,m);res.status(201).json((await query('INSERT '+m.table+'('+m.fields.join(',')+') VALUES('+m.fields.map(f=>'@'+f).join(',')+'); SELECT * FROM '+m.table+' WHERE '+m.id+'=SCOPE_IDENTITY()',p))[0])}));
router.put('/admin/:type/:id',admin,run(async(req,res)=>{const m=model(req),p={...fields(req,m),id:int(req.params.id,'ID')};const r=await query('UPDATE '+m.table+' SET '+m.fields.map(f=>f+'=@'+f).join(',')+' WHERE '+m.id+'=@id; IF @@ROWCOUNT>0 SELECT * FROM '+m.table+' WHERE '+m.id+'=@id',p);if(!r.length)throw new AppError(404,'Kayıt bulunamadı.');send(res,r[0])}));
router.delete('/admin/:type/:id',admin,run(async(req,res)=>{const m=model(req);const r=await query('DELETE '+m.table+' WHERE '+m.id+'=@id; SELECT @@ROWCOUNT affected',{id:int(req.params.id,'ID')});if(!r[0]?.affected)throw new AppError(404,'Kayıt bulunamadı.');send(res,{message:'Silindi.'})}));
const experience=require('../services/selection');
router.post('/secimler',guest,run(async(req,res)=>{
 const row=(await proc('sp_OdaSec',experience.selection(req.body,req.user)))[0];
 res.status(201).json(row);
}));
router.get('/secimler',guest,run(async(req,res)=>{
 send(res,await query(`SELECT s.SecimID,s.OdaID,s.Giris,s.Cikis,s.KisiSayisi,o.OdaNo,t.TipAdi
 FROM dbo.vw_AktifSecim s JOIN dbo.Oda o ON o.OdaID=s.OdaID JOIN dbo.OdaTipi t ON t.OdaTipiID=o.OdaTipiID
 WHERE s.MisafirID=@mid ORDER BY s.SecimID DESC`,{mid:req.user.MisafirID}));
}));
router.post('/secimler/:id/onay',guest,run(async(req,res)=>{
 const SecimID=int(req.params.id,'Seçim');
 const s=(await query("SELECT OdaID,CONVERT(char(10),Giris,23) Giris,CONVERT(char(10),Cikis,23) Cikis,KisiSayisi FROM dbo.vw_AktifSecim WHERE SecimID=@SecimID AND MisafirID=@mid",{SecimID,mid:req.user.MisafirID}))[0];
 if(!s)throw new AppError(409,'Seçim artık geçerli değil. Lütfen yeniden arayın.');
 const r=await proc('sp_RezervasyonOlustur',{...s,SecimID,MisafirID:req.user.MisafirID,BeklenenTutar:amount(req.body.BeklenenTutar)});
 res.status(201).json(r[0]);
}));
router.get('/kategoriler/puanlar',run(async(req,res)=>send(res,await query(`SELECT t.OdaTipiID,t.TipAdi,COUNT(y.RezervasyonID) Adet,
 AVG(CAST(y.Hizmet AS decimal(5,2))) Hizmet, AVG(CAST(y.Temizlik AS decimal(5,2))) Temizlik,
 SUM(CASE WHEN y.Ornek=1 THEN 1 ELSE 0 END) OrnekSayisi
 FROM dbo.OdaTipi t LEFT JOIN dbo.KategoriYorumu y ON y.OdaTipiID=t.OdaTipiID GROUP BY t.OdaTipiID,t.TipAdi`))));
router.get('/kategoriler/:id/yorumlar',run(async(req,res)=>send(res,await query('SELECT TOP 100 Hizmet,Temizlik,Metin,Ornek,Tarih FROM dbo.KategoriYorumu WHERE OdaTipiID=@id ORDER BY Tarih DESC,RezervasyonID DESC',{id:int(req.params.id,'Kategori')}))));
router.post('/yorumlar',guest,run(async(req,res)=>{
 await proc('sp_YorumEkle',experience.rating(req.body,req.user));res.status(201).json({message:'Yorumunuz yayımlandı.'});
}));

module.exports=router;
