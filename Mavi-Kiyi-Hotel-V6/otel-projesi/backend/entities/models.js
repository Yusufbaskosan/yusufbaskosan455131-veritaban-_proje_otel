// Entity metadata: yalnızca bu tanımlı alanlar dinamik SQL içinde kullanılabilir.
module.exports={
 odaTipleri:{table:'OdaTipi',id:'OdaTipiID',fields:['TipAdi','Kapasite','Aciklama','TemelFiyat']},
 odalar:{table:'Oda',id:'OdaID',fields:['OdaNo','Kat','OdaTipiID','Durum']},
 sezonlar:{table:'SezonFiyati',id:'SezonID',fields:['OdaTipiID','Baslangic','Bitis','GecelikFiyat']},
 hizmetler:{table:'EkHizmet',id:'HizmetID',fields:['HizmetAdi','BirimFiyat']},
 personeller:{table:'Personel',id:'PersonelID',fields:['Ad','Soyad','Gorev','IseGiris']}
};
