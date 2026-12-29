-- V3/V4/V5 için tek dosya. Önce V5 önkoşulları kurulur.
-- Final (V5): V3 veya V4 kurulu otelde güvenli ek güncelleme.
-- Veritabanı ve mevcut kayıtlar silinmez. Önce yedek almak önerilir.
USE OtelDB;
GO
IF OBJECT_ID('dbo.RezervasyonGece','U') IS NULL
BEGIN
 CREATE TABLE dbo.RezervasyonGece(
  RezervasyonID int NOT NULL REFERENCES dbo.Rezervasyon(RezervasyonID),
  Tarih date NOT NULL,
  Fiyat decimal(12,2) NOT NULL CHECK(Fiyat>=0),
  CONSTRAINT PK_RezervasyonGece PRIMARY KEY(RezervasyonID,Tarih)
 );
END;
GO
-- Sadece açık/gelecek mevcut rezervasyonları güncelleme anındaki tarifeden sabitle.
-- Geçmiş tahsilatları ve eskiden tamamlanan konaklamaları değiştirme.
SET XACT_ABORT ON;
BEGIN TRY
 BEGIN TRAN;
 ;WITH N AS (SELECT TOP(365) ROW_NUMBER() OVER(ORDER BY object_id)-1 n FROM sys.all_objects)
 INSERT dbo.RezervasyonGece(RezervasyonID,Tarih,Fiyat)
 SELECT r.RezervasyonID,DATEADD(day,n.n,r.Giris),dbo.fn_OdaTutari(r.OdaID,DATEADD(day,n.n,r.Giris),DATEADD(day,n.n+1,r.Giris))
 FROM dbo.Rezervasyon r JOIN N n ON n.n<DATEDIFF(day,r.Giris,r.Cikis)
 WHERE r.Durum IN ('onayli','beklemede')
 AND (r.Cikis>CAST(GETDATE() AS date) OR EXISTS(SELECT 1 FROM dbo.Konaklama k WHERE k.RezervasyonID=r.RezervasyonID AND k.GercekCikis IS NULL))
 AND NOT EXISTS(SELECT 1 FROM dbo.RezervasyonGece g WHERE g.RezervasyonID=r.RezervasyonID);
 COMMIT;
END TRY BEGIN CATCH IF @@TRANCOUNT>0 ROLLBACK; THROW; END CATCH;
GO
-- Mevcut rezervasyonun fiyatını sakla; yeni fiyat tarife değişiminden etkilenmesin.
ALTER PROCEDURE dbo.sp_RezervasyonOlustur @MisafirID int,@OdaID int,@Giris date,@Cikis date,@KisiSayisi int,@BeklenenTutar decimal(12,2)=NULL AS
BEGIN
 SET NOCOUNT ON; SET XACT_ABORT ON;
 IF @Giris IS NULL OR @Cikis IS NULL OR @Giris>=@Cikis OR DATEDIFF(day,@Giris,@Cikis)>365 OR @KisiSayisi<1
 THROW 50004,N'Geçersiz tarih aralığı veya kişi sayısı.',1;
 IF @Giris<CAST(GETDATE() AS date) THROW 50005,N'Geçmişe rezervasyon yapılamaz.',1;
 BEGIN TRY
 BEGIN TRAN;
 DECLARE @tip int,@temel decimal(12,2),@kapasite int;
 SELECT @tip=OdaTipiID FROM dbo.Oda WITH(UPDLOCK,HOLDLOCK) WHERE OdaID=@OdaID AND Durum<>'bakimda';
 IF @tip IS NULL THROW 50006,N'Oda kullanılamıyor.',1;
 SELECT @temel=TemelFiyat,@kapasite=Kapasite FROM dbo.OdaTipi WITH(HOLDLOCK) WHERE OdaTipiID=@tip;
 IF @KisiSayisi>@kapasite THROW 50002,N'Oda kapasitesi aşıldı.',1;
 IF EXISTS(SELECT 1 FROM dbo.Rezervasyon WITH(UPDLOCK,HOLDLOCK) WHERE OdaID=@OdaID AND Durum<>'iptal' AND Giris<@Cikis AND Cikis>@Giris)
 THROW 50001,N'Aynı oda için çakışan rezervasyon var.',1;
 INSERT dbo.Rezervasyon(MisafirID,OdaID,Giris,Cikis,KisiSayisi) VALUES(@MisafirID,@OdaID,@Giris,@Cikis,@KisiSayisi);
 DECLARE @id int=SCOPE_IDENTITY(),@tarih date=@Giris,@fiyat decimal(12,2),@toplam decimal(12,2)=0;
 WHILE @tarih<@Cikis
 BEGIN
  SET @fiyat=NULL;
  SELECT @fiyat=GecelikFiyat FROM dbo.SezonFiyati WITH(HOLDLOCK) WHERE OdaTipiID=@tip AND Baslangic<=@tarih AND Bitis>@tarih;
  SET @fiyat=COALESCE(@fiyat,@temel);
  INSERT dbo.RezervasyonGece(RezervasyonID,Tarih,Fiyat) VALUES(@id,@tarih,@fiyat);
  SET @toplam=@toplam+@fiyat;
  SET @tarih=DATEADD(day,1,@tarih);
 END;
 IF @BeklenenTutar IS NOT NULL AND @toplam<>@BeklenenTutar
 THROW 50041,N'Fiyat değişti, yeni fiyatı görmek için tekrar arayın.',1;
 COMMIT;
 SELECT @id RezervasyonID,@toplam ToplamFiyat;
 END TRY BEGIN CATCH IF @@TRANCOUNT>0 ROLLBACK; THROW; END CATCH;
END;
GO
ALTER PROCEDURE dbo.sp_KonaklamaTutari @KonaklamaID int AS
BEGIN
 SET NOCOUNT ON;
 SELECT k.KonaklamaID,f.OdaTutari,h.HizmetTutari,f.OdaTutari+h.HizmetTutari Toplam
 FROM dbo.Konaklama k JOIN dbo.Rezervasyon r ON r.RezervasyonID=k.RezervasyonID
 CROSS APPLY(SELECT CAST(COALESCE((SELECT SUM(g.Fiyat) FROM dbo.RezervasyonGece g WHERE g.RezervasyonID=r.RezervasyonID),dbo.fn_OdaTutari(r.OdaID,r.Giris,r.Cikis)) AS decimal(12,2)) OdaTutari) f
 CROSS APPLY(SELECT CAST(COALESCE(SUM(Adet*BirimFiyat),0) AS decimal(12,2)) HizmetTutari FROM dbo.KonaklamaHizmeti WHERE KonaklamaID=k.KonaklamaID) h
 WHERE k.KonaklamaID=@KonaklamaID;
END;
GO
-- Oda durumunun elle düzenlenmesi açık konaklamalar ile çelişemez.
CREATE OR ALTER TRIGGER dbo.trg_Oda_Operasyon ON dbo.Oda AFTER INSERT,UPDATE AS
BEGIN
 SET NOCOUNT ON;
 IF EXISTS(SELECT 1 FROM inserted i WHERE
 (i.Durum='dolu' AND NOT EXISTS(SELECT 1 FROM dbo.Rezervasyon r JOIN dbo.Konaklama k ON k.RezervasyonID=r.RezervasyonID WHERE r.OdaID=i.OdaID AND k.GercekCikis IS NULL))
 OR (i.Durum<>'dolu' AND EXISTS(SELECT 1 FROM dbo.Rezervasyon r JOIN dbo.Konaklama k ON k.RezervasyonID=r.RezervasyonID WHERE r.OdaID=i.OdaID AND k.GercekCikis IS NULL)))
 THROW 50042,N'Oda durumu açık konaklama ile çelişiyor.',1;
END;
GO
-- Takvim: tarih aralığında rezervasyon ve gerçek oda durumunu tek SQL nesnesinde gösterir.
CREATE OR ALTER PROCEDURE dbo.sp_ResepsiyonTakvimi @Baslangic date,@Bitis date AS
BEGIN
 SET NOCOUNT ON;
 IF @Baslangic IS NULL OR @Bitis IS NULL OR @Baslangic>=@Bitis OR DATEDIFF(day,@Baslangic,@Bitis)>31
 THROW 50043,N'Takvim aralığı en fazla 31 gün olmalıdır.',1;
 SELECT o.OdaID,o.OdaNo,o.Durum OdaDurumu,t.TipAdi,r.RezervasyonID,r.Giris,r.Cikis,r.Durum,
  m.Ad,m.Soyad,k.KonaklamaID,k.GercekCikis
 FROM dbo.Oda o JOIN dbo.OdaTipi t ON t.OdaTipiID=o.OdaTipiID
 LEFT JOIN dbo.Rezervasyon r ON r.OdaID=o.OdaID AND r.Durum<>'iptal' AND r.Giris<@Bitis AND r.Cikis>@Baslangic
 LEFT JOIN dbo.Misafir m ON m.MisafirID=r.MisafirID
 LEFT JOIN dbo.Konaklama k ON k.RezervasyonID=r.RezervasyonID
 ORDER BY o.OdaNo,r.Giris;
END;
GO
SELECT (SELECT COUNT(*) FROM dbo.Oda) Oda,(SELECT COUNT(*) FROM dbo.Misafir) Misafir,
 (SELECT COUNT(*) FROM dbo.Rezervasyon) Rezervasyon,(SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0) Tablo,
 (SELECT COUNT(*) FROM sys.triggers WHERE is_ms_shipped=0) [Trigger],(SELECT COUNT(*) FROM sys.procedures WHERE is_ms_shipped=0) Prosedur,
 (SELECT COUNT(*) FROM dbo.RezervasyonGece) SabitGece;
GO

USE OtelDB;
GO
-- Geçici seçimler birer satış değildir. Saat kaynağı SQL Server UTC.
IF OBJECT_ID('dbo.OdaSecim','U') IS NULL
BEGIN
 CREATE TABLE dbo.OdaSecim(
 SecimID int IDENTITY PRIMARY KEY, OdaID int NOT NULL REFERENCES dbo.Oda(OdaID),
 MisafirID int NOT NULL REFERENCES dbo.Misafir(MisafirID), Giris date NOT NULL,Cikis date NOT NULL,
 KisiSayisi int NOT NULL CHECK(KisiSayisi>0), BaslangicUTC datetime2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
 BitisUTC AS DATEADD(minute,5,BaslangicUTC) PERSISTED,
 CHECK(Giris<Cikis AND DATEDIFF(day,Giris,Cikis)<=365));
 CREATE INDEX IX_Secim_Oda ON dbo.OdaSecim(OdaID,Giris,Cikis) INCLUDE(BaslangicUTC,MisafirID);
 CREATE INDEX IX_Secim_Misafir ON dbo.OdaSecim(MisafirID,BaslangicUTC);
END;
IF OBJECT_ID('dbo.KategoriYorumu','U') IS NULL
BEGIN
 CREATE TABLE dbo.KategoriYorumu(
 RezervasyonID int PRIMARY KEY REFERENCES dbo.Rezervasyon(RezervasyonID),
 OdaTipiID int NOT NULL REFERENCES dbo.OdaTipi(OdaTipiID),
 Hizmet tinyint NOT NULL CHECK(Hizmet BETWEEN 1 AND 5),
 Temizlik tinyint NOT NULL CHECK(Temizlik BETWEEN 1 AND 5),
 Metin nvarchar(600) NOT NULL CHECK(LEN(LTRIM(RTRIM(Metin)))>0),
 Ornek bit NOT NULL DEFAULT 0, Tarih datetime2 NOT NULL DEFAULT SYSDATETIME());
 CREATE INDEX IX_Yorum_Tip ON dbo.KategoriYorumu(OdaTipiID,Tarih DESC) INCLUDE(Hizmet,Temizlik);
END;
GO
CREATE OR ALTER VIEW dbo.vw_AktifSecim AS
 SELECT SecimID,OdaID,MisafirID,Giris,Cikis,KisiSayisi FROM dbo.OdaSecim
 WHERE BitisUTC>SYSUTCDATETIME();
GO
CREATE OR ALTER TRIGGER dbo.trg_SecimKontrol ON dbo.OdaSecim AFTER INSERT,UPDATE AS
BEGIN
 SET NOCOUNT ON;
 IF EXISTS(SELECT 1 FROM inserted i JOIN dbo.OdaSecim s WITH(UPDLOCK,HOLDLOCK)
 ON i.OdaID=s.OdaID AND i.SecimID<>s.SecimID AND s.Giris<i.Cikis AND i.Giris<s.Cikis
 WHERE s.BitisUTC>SYSUTCDATETIME() AND i.BitisUTC>SYSUTCDATETIME())
 THROW 50050,N'Oda bu tarihler için geçici olarak ayrılmış.',1;
 IF EXISTS(SELECT 1 FROM inserted i JOIN dbo.Rezervasyon r WITH(UPDLOCK,HOLDLOCK)
 ON r.OdaID=i.OdaID AND r.Giris<i.Cikis AND i.Giris<r.Cikis
 WHERE r.Durum<>'iptal' AND i.BitisUTC>SYSUTCDATETIME())
 THROW 50001,N'Aynı odada çakışan rezervasyon var.',1;
END;
GO
CREATE OR ALTER TRIGGER dbo.trg_Rezervasyon_Secim ON dbo.Rezervasyon AFTER INSERT,UPDATE AS
BEGIN
 SET NOCOUNT ON;
 IF EXISTS(SELECT 1 FROM inserted i JOIN dbo.OdaSecim s WITH(UPDLOCK,HOLDLOCK)
 ON s.OdaID=i.OdaID AND s.Giris<i.Cikis AND i.Giris<s.Cikis
 WHERE i.Durum<>'iptal' AND s.BitisUTC>SYSUTCDATETIME())
 THROW 50050,N'Bu oda seçilen tarihlerde geçici olarak ayrılmış.',1;
END;
GO
CREATE OR ALTER PROCEDURE dbo.sp_OdaSec @MisafirID int,@OdaID int,@Giris date,@Cikis date,@KisiSayisi int AS
BEGIN
 SET NOCOUNT ON; SET XACT_ABORT ON;
 IF @Giris<CAST(GETDATE() AS date) OR @Cikis<=@Giris OR DATEDIFF(day,@Giris,@Cikis)>365 OR @KisiSayisi<1
 THROW 50004,N'Tarih aralığı veya kişi sayısı geçersiz.',1;
 BEGIN TRY
 BEGIN TRAN;
 DECLARE @id int,@m int,@o int;
 SELECT @m=MisafirID FROM dbo.Misafir WITH(UPDLOCK,HOLDLOCK) WHERE MisafirID=@MisafirID;
 IF @m IS NULL THROW 50051,N'Misafir bulunamadı.',1;
 SELECT @o=o.OdaID FROM dbo.Oda o WITH(UPDLOCK,HOLDLOCK) JOIN dbo.OdaTipi t ON t.OdaTipiID=o.OdaTipiID
 WHERE o.OdaID=@OdaID AND o.Durum<>'bakimda' AND t.Kapasite>=@KisiSayisi;
 IF @o IS NULL THROW 50006,N'Oda kullanılamıyor veya kapasitesi yetersiz.',1;
 DELETE FROM dbo.OdaSecim WHERE MisafirID=@MisafirID AND BitisUTC<=SYSUTCDATETIME();
 SELECT @id=SecimID FROM dbo.vw_AktifSecim WHERE OdaID=@OdaID AND MisafirID=@MisafirID AND Giris=@Giris AND Cikis=@Cikis AND KisiSayisi=@KisiSayisi;
 IF @id IS NULL
 BEGIN
  IF (SELECT COUNT(*) FROM dbo.vw_AktifSecim WHERE MisafirID=@MisafirID)>=3
  THROW 50052,N'Bekleyen seçimlerinizden birini tamamlayıp tekrar deneyin.',1;
  IF EXISTS(SELECT 1 FROM dbo.OdaSecim WITH(UPDLOCK,HOLDLOCK)
    WHERE OdaID=@OdaID AND Giris<@Cikis AND Cikis>@Giris AND BitisUTC>SYSUTCDATETIME())
   THROW 50050,N'Oda bu tarihler için geçici olarak ayrılmış.',1;
  IF EXISTS(SELECT 1 FROM dbo.Rezervasyon WITH(UPDLOCK,HOLDLOCK)
    WHERE OdaID=@OdaID AND Giris<@Cikis AND Cikis>@Giris AND Durum<>'iptal')
   THROW 50001,N'Aynı oda için çakışan rezervasyon var.',1;
  INSERT dbo.OdaSecim(OdaID,MisafirID,Giris,Cikis,KisiSayisi) VALUES(@OdaID,@MisafirID,@Giris,@Cikis,@KisiSayisi);
  SET @id=SCOPE_IDENTITY();
 END;
 COMMIT;
 SELECT @id SecimID;
 END TRY BEGIN CATCH IF @@TRANCOUNT>0 ROLLBACK; THROW; END CATCH;
END;
GO
CREATE OR ALTER PROCEDURE dbo.sp_YorumEkle @MisafirID int,@RezervasyonID int,@Hizmet int,@Temizlik int,@Metin nvarchar(600) AS
BEGIN
 SET NOCOUNT ON;
 INSERT dbo.KategoriYorumu(RezervasyonID,OdaTipiID,Hizmet,Temizlik,Metin)
 SELECT r.RezervasyonID,o.OdaTipiID,@Hizmet,@Temizlik,@Metin
 FROM dbo.Rezervasyon r JOIN dbo.Oda o ON o.OdaID=r.OdaID JOIN dbo.Konaklama k ON k.RezervasyonID=r.RezervasyonID
 WHERE r.MisafirID=@MisafirID AND r.RezervasyonID=@RezervasyonID AND r.Durum='tamamlandi' AND k.GercekCikis IS NOT NULL;
 IF @@ROWCOUNT=0 THROW 50054,N'Yalnızca tamamladığınız konaklamayı değerlendirebilirsiniz.',1;
END;
GO
-- Kurgu yorumlar yalnızca örnek veri setindeki konaklamalara eklenir.
;WITH A AS (
 SELECT r.RezervasyonID,o.OdaTipiID,ROW_NUMBER() OVER(PARTITION BY o.OdaTipiID ORDER BY r.RezervasyonID) n
 FROM dbo.Rezervasyon r JOIN dbo.Oda o ON o.OdaID=r.OdaID JOIN dbo.Konaklama k ON k.RezervasyonID=r.RezervasyonID JOIN dbo.Misafir m ON m.MisafirID=r.MisafirID
 WHERE r.Durum='tamamlandi' AND k.GercekCikis IS NOT NULL AND m.KimlikNo LIKE N'DEMO-%' AND m.Eposta LIKE N'%@example.test' AND r.MisafirID<>31)
INSERT dbo.KategoriYorumu(RezervasyonID,OdaTipiID,Hizmet,Temizlik,Metin,Ornek)
SELECT RezervasyonID,OdaTipiID,CASE n WHEN 1 THEN 5 ELSE 4 END,CASE n WHEN 2 THEN 5 ELSE 4 END,
 CASE (OdaTipiID-1)*2+n WHEN 1 THEN N'Kısa bir konaklama için rahattı. Resepsiyonda hızlıca işlem yaptık.'
 WHEN 2 THEN N'Oda tertemizdi, kahvaltı saatleri biraz daha uzun olabilirdi.'
 WHEN 3 THEN N'Geniş oda ve hızlı oda servisi seyahatimizi kolaylaştırdı.'
 WHEN 4 THEN N'Banyo bakımlıydı. İkinci gün havlu talebimiz karşılandı.'
 WHEN 5 THEN N'Ailecek rahat ettik, oturma bölümünü çok kullandık.'
 ELSE N'Girişte oda hazırdı, temizliğinden memnun kaldık.' END,1
FROM A WHERE n<=2 AND NOT EXISTS(SELECT 1 FROM dbo.KategoriYorumu y WHERE y.RezervasyonID=A.RezervasyonID);
GO
CREATE OR ALTER PROCEDURE dbo.sp_BosOdalar @Giris date,@Cikis date,@OdaTipiID int=NULL,@KisiSayisi int=1 AS
BEGIN
 SET NOCOUNT ON;
 IF @Giris IS NULL OR @Cikis IS NULL OR @Giris>=@Cikis OR DATEDIFF(day,@Giris,@Cikis)>365 OR @KisiSayisi<1
 THROW 50004,N'Geçersiz tarih aralığı veya kişi sayısı.',1;
 SELECT o.OdaID,o.OdaNo,o.Kat,o.OdaTipiID,t.TipAdi,t.Kapasite,o.Durum,dbo.fn_OdaTutari(o.OdaID,@Giris,@Cikis) ToplamFiyat
 FROM Oda o JOIN OdaTipi t ON t.OdaTipiID=o.OdaTipiID
 WHERE o.Durum<>'bakimda' AND t.Kapasite>=@KisiSayisi AND (@OdaTipiID IS NULL OR o.OdaTipiID=@OdaTipiID)
 AND NOT EXISTS(SELECT 1 FROM Rezervasyon r WHERE r.OdaID=o.OdaID AND r.Durum<>'iptal' AND r.Giris<@Cikis AND r.Cikis>@Giris)
 AND NOT EXISTS(SELECT 1 FROM dbo.vw_AktifSecim s WHERE s.OdaID=o.OdaID AND s.Giris<@Cikis AND s.Cikis>@Giris)
 ORDER BY o.OdaNo;
END;
GO
ALTER PROCEDURE dbo.sp_RezervasyonOlustur @MisafirID int,@OdaID int,@Giris date,@Cikis date,@KisiSayisi int,@BeklenenTutar decimal(12,2)=NULL,@SecimID int=NULL AS
BEGIN
 SET NOCOUNT ON; SET XACT_ABORT ON;
 IF @Giris IS NULL OR @Cikis IS NULL OR @Giris>=@Cikis OR DATEDIFF(day,@Giris,@Cikis)>365 OR @KisiSayisi<1
 THROW 50004,N'Geçersiz tarih aralığı veya kişi sayısı.',1;
 IF @Giris<CAST(GETDATE() AS date) THROW 50005,N'Geçmişe rezervasyon yapılamaz.',1;
 BEGIN TRY
 BEGIN TRAN;
 DECLARE @tip int,@temel decimal(12,2),@kapasite int;
 SELECT @tip=OdaTipiID FROM dbo.Oda WITH(UPDLOCK,HOLDLOCK) WHERE OdaID=@OdaID AND Durum<>'bakimda';
 IF @tip IS NULL THROW 50006,N'Oda kullanılamıyor.',1;
 SELECT @temel=TemelFiyat,@kapasite=Kapasite FROM dbo.OdaTipi WITH(HOLDLOCK) WHERE OdaTipiID=@tip;
 IF @KisiSayisi>@kapasite THROW 50002,N'Oda kapasitesi aşıldı.',1;
 IF EXISTS(SELECT 1 FROM dbo.Rezervasyon WITH(UPDLOCK,HOLDLOCK) WHERE OdaID=@OdaID AND Durum<>'iptal' AND Giris<@Cikis AND Cikis>@Giris)
 THROW 50001,N'Aynı oda için çakışan rezervasyon var.',1;
 IF @SecimID IS NOT NULL
 BEGIN
  DELETE dbo.OdaSecim WHERE SecimID=@SecimID AND MisafirID=@MisafirID AND OdaID=@OdaID
   AND Giris=@Giris AND Cikis=@Cikis AND KisiSayisi=@KisiSayisi AND BitisUTC>SYSUTCDATETIME();
  IF @@ROWCOUNT<>1 THROW 50053,N'Seçim geçerliliğini yitirdi. Odayı yeniden arayın.',1;
 END;
 IF EXISTS(SELECT 1 FROM dbo.OdaSecim WITH(UPDLOCK,HOLDLOCK)
   WHERE OdaID=@OdaID AND Giris<@Cikis AND Cikis>@Giris AND BitisUTC>SYSUTCDATETIME())
  THROW 50050,N'Bu oda seçilen tarihlerde geçici olarak ayrılmış.',1;
 INSERT dbo.Rezervasyon(MisafirID,OdaID,Giris,Cikis,KisiSayisi) VALUES(@MisafirID,@OdaID,@Giris,@Cikis,@KisiSayisi);
 DECLARE @id int=SCOPE_IDENTITY(),@tarih date=@Giris,@fiyat decimal(12,2),@toplam decimal(12,2)=0;
 WHILE @tarih<@Cikis
 BEGIN
  SET @fiyat=NULL;
  SELECT @fiyat=GecelikFiyat FROM dbo.SezonFiyati WITH(HOLDLOCK) WHERE OdaTipiID=@tip AND Baslangic<=@tarih AND Bitis>@tarih;
  SET @fiyat=COALESCE(@fiyat,@temel);
  INSERT dbo.RezervasyonGece(RezervasyonID,Tarih,Fiyat) VALUES(@id,@tarih,@fiyat);
  SET @toplam=@toplam+@fiyat;
  SET @tarih=DATEADD(day,1,@tarih);
 END;
 IF @BeklenenTutar IS NOT NULL AND @toplam<>@BeklenenTutar
 THROW 50041,N'Fiyat değişti, yeni fiyatı görmek için tekrar arayın.',1;
 COMMIT;
 SELECT @id RezervasyonID,@toplam ToplamFiyat;
 END TRY BEGIN CATCH IF @@TRANCOUNT>0 ROLLBACK; THROW; END CATCH;
END;
GO
CREATE OR ALTER PROCEDURE dbo.sp_ResepsiyonTakvimi @Baslangic date,@Bitis date AS
BEGIN
 SET NOCOUNT ON;
 IF @Baslangic IS NULL OR @Bitis IS NULL OR @Baslangic>=@Bitis OR DATEDIFF(day,@Baslangic,@Bitis)>31
 THROW 50043,N'Takvim aralığı en fazla 31 gün olmalıdır.',1;
 SELECT o.OdaID,o.OdaNo,o.Durum OdaDurumu,t.TipAdi,r.RezervasyonID,r.Giris,r.Cikis,r.Durum,
  m.Ad,m.Soyad,k.KonaklamaID,k.GercekCikis
 FROM dbo.Oda o JOIN dbo.OdaTipi t ON t.OdaTipiID=o.OdaTipiID
 LEFT JOIN dbo.Rezervasyon r ON r.OdaID=o.OdaID AND r.Durum<>'iptal' AND r.Giris<@Bitis AND r.Cikis>@Baslangic
 LEFT JOIN dbo.Misafir m ON m.MisafirID=r.MisafirID
 LEFT JOIN dbo.Konaklama k ON k.RezervasyonID=r.RezervasyonID
 UNION ALL
 SELECT o.OdaID,o.OdaNo,o.Durum,t.TipAdi,NULL,s.Giris,s.Cikis,'secim',NULL,NULL,NULL,NULL
 FROM dbo.vw_AktifSecim s JOIN dbo.Oda o ON o.OdaID=s.OdaID JOIN dbo.OdaTipi t ON t.OdaTipiID=o.OdaTipiID
 WHERE s.Giris<@Bitis AND s.Cikis>@Baslangic
 ORDER BY OdaNo,Giris;
END;
GO
SELECT (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0) Tablo,
(SELECT COUNT(*) FROM sys.triggers WHERE is_ms_shipped=0) Tetikleyici,
(SELECT COUNT(*) FROM sys.procedures WHERE is_ms_shipped=0) Prosedur,
(SELECT COUNT(*) FROM sys.views WHERE is_ms_shipped=0) Gorunum;
GO
