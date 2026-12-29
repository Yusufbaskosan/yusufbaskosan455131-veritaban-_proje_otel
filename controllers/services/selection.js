const {int,range,str,AppError}=require('./validation');
function selection(b,u){
 return {MisafirID:int(u.MisafirID,'Misafir'),OdaID:int(b.OdaID,'Oda'),...range(b),KisiSayisi:int(b.KisiSayisi,'Kişi sayısı')};
}
function rating(b,u){
 for(const v of [b.Hizmet,b.Temizlik])if(!['string','number'].includes(typeof v)||!/^[1-5]$/.test(String(v)))throw new AppError(400,'Puanlar 1 ile 5 arasında olmalı.');
 const Hizmet=int(b.Hizmet,'Hizmet'),Temizlik=int(b.Temizlik,'Temizlik');
 return {MisafirID:int(u.MisafirID,'Misafir'),RezervasyonID:int(b.RezervasyonID,'Rezervasyon'),Hizmet,Temizlik,Metin:str(b.Metin,'Yorum',600)};
}
module.exports={selection,rating};
