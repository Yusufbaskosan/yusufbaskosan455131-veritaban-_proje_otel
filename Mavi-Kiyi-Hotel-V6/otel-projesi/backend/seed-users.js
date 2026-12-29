const {db,sql}=require('./config'),{query}=require('./repositories/db'),{hash}=require('./services/auth');
// Demo hesapları güncellenir; KullaniciID, MisafirID ve PersonelID korunur.
const accounts=[
 {old:'misafir',name:'yusuf',pw:'yusuf123',role:'misafir',mid:31,pid:null},
 {old:'resepsiyon',name:'betül',pw:'betül123',role:'resepsiyon',mid:null,pid:1},
 {old:'yonetici',name:'hakan',pw:'hakan123',role:'yonetici',mid:null,pid:2}
];
(async()=>{const pool=await db();const tx=new sql.Transaction(pool);await tx.begin(sql.ISOLATION_LEVEL.SERIALIZABLE);
try{
 for(const u of accounts){
  const rows=await query('SELECT KullaniciID,KullaniciAdi,Rol,MisafirID,PersonelID FROM dbo.Kullanici WITH(UPDLOCK,HOLDLOCK) WHERE KullaniciAdi=@old OR KullaniciAdi=@name OR (@mid IS NOT NULL AND MisafirID=@mid) OR (@pid IS NOT NULL AND PersonelID=@pid)',{old:u.old,name:u.name,mid:u.mid,pid:u.pid},tx);
  if(rows.length>1||rows.some(r=>r.Rol!==u.role||r.MisafirID!==u.mid||r.PersonelID!==u.pid||![u.old,u.name].includes(r.KullaniciAdi)))
   throw Error('Demo hesap çakışması: '+u.name+'. Hiçbir değişiklik uygulanmadı.');
  const params={name:u.name,pw:hash(u.pw),role:u.role,mid:u.mid,pid:u.pid};
  if(rows.length) await query('UPDATE dbo.Kullanici SET KullaniciAdi=@name,SifreHash=@pw WHERE KullaniciID=@id',{...params,id:rows[0].KullaniciID},tx);
  else await query('INSERT dbo.Kullanici(KullaniciAdi,SifreHash,Rol,MisafirID,PersonelID) VALUES(@name,@pw,@role,@mid,@pid)',params,tx);
 }
 await tx.commit();
 console.log('Demo hesaplar güncellendi: hakan (yönetici), betül (resepsiyon), yusuf (misafir).');
 console.log('Mevcut rezervasyonlar ve kullanıcı ilişkileri korundu.');
}catch(e){await tx.rollback().catch(()=>{});throw e}finally{await pool.close()}
})().catch(e=>{console.error(e.message);process.exitCode=1});
