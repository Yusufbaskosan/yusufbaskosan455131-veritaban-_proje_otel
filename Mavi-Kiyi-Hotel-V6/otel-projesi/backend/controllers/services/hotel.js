// Business operations are delegated to SQL Server to preserve atomicity.
const {proc}=require('../repositories/db');
const {int,range,str,amount}=require('./validation');
module.exports={
 availability:b=>proc('sp_BosOdalar',{...range(b),OdaTipiID:b.OdaTipiID?int(b.OdaTipiID,'Oda tipi'):null,KisiSayisi:int(b.KisiSayisi||1,'Kişi sayısı')}),
 reserve:(b,u)=>proc('sp_RezervasyonOlustur',{MisafirID:u.MisafirID,OdaID:int(b.OdaID,'Oda'),...range(b),KisiSayisi:int(b.KisiSayisi,'Kişi sayısı'),BeklenenTutar:b.BeklenenTutar==null?null:amount(b.BeklenenTutar)}),
 checkIn:(b,u)=>proc('sp_CheckIn',{RezervasyonID:int(b.RezervasyonID,'Rezervasyon'),PersonelID:u.PersonelID}),
 service:b=>proc('sp_HizmetEkle',{KonaklamaID:int(b.KonaklamaID,'Konaklama'),HizmetID:int(b.HizmetID,'Hizmet'),Adet:int(b.Adet,'Adet')}),
 total:id=>proc('sp_KonaklamaTutari',{KonaklamaID:int(id,'Konaklama')}),
 checkOut:(b,u)=>proc('sp_CheckOut',{KonaklamaID:int(b.KonaklamaID,'Konaklama'),PersonelID:u.PersonelID,OdemeTuru:str(b.OdemeTuru,'Ödeme türü',10),BeklenenTutar:amount(b.BeklenenTutar)}),
 clean:(b,u)=>proc('sp_TemizlikTamamla',{OdaID:int(b.OdaID,'Oda'),PersonelID:u.PersonelID}),
 report:b=>proc('sp_AylikRapor',{Yil:int(b.Yil,'Yıl'),Ay:int(b.Ay,'Ay')})
};
