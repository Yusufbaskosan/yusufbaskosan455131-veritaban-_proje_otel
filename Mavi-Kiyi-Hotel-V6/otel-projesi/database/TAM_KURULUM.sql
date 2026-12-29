-- SSMS: tamamını çalıştırın. Yalnızca yeni bir OtelDB veritabanında çalışır.
USE master;
GO
IF DB_ID('OtelDB') IS NULL CREATE DATABASE OtelDB;
GO
USE OtelDB;
GO
CREATE TABLE OdaTipi (
 OdaTipiID int IDENTITY PRIMARY KEY, TipAdi nvarchar(60) NOT NULL UNIQUE,
 Kapasite int NOT NULL CHECK(Kapasite>0), Aciklama nvarchar(300) NULL,
 TemelFiyat decimal(12,2) NOT NULL CHECK(TemelFiyat>=0)
);
CREATE TABLE Oda (
 OdaID int IDENTITY PRIMARY KEY, OdaNo nvarchar(15) NOT NULL UNIQUE, Kat int NOT NULL,
 OdaTipiID int NOT NULL REFERENCES OdaTipi(OdaTipiID),
 Durum varchar(15) NOT NULL DEFAULT 'bos' CHECK(Durum IN ('bos','dolu','temizlikte','bakimda'))
);
CREATE TABLE SezonFiyati (
 SezonID int IDENTITY PRIMARY KEY, OdaTipiID int NOT NULL REFERENCES OdaTipi(OdaTipiID),
 Baslangic date NOT NULL, Bitis date NOT NULL, GecelikFiyat decimal(12,2) NOT NULL CHECK(GecelikFiyat>=0),
 CHECK(Baslangic<Bitis), UNIQUE(OdaTipiID,Baslangic,Bitis)
);
CREATE TABLE Misafir (
 MisafirID int IDENTITY PRIMARY KEY, Ad nvarchar(60) NOT NULL, Soyad nvarchar(60) NOT NULL,
 KimlikNo nvarchar(30) NOT NULL UNIQUE, Telefon nvarchar(25) NOT NULL,
 Eposta nvarchar(254) NOT NULL UNIQUE, DogumTarihi date NOT NULL
);
CREATE TABLE Personel (
 PersonelID int IDENTITY PRIMARY KEY, Ad nvarchar(60) NOT NULL, Soyad nvarchar(60) NOT NULL,
 Gorev varchar(20) NOT NULL CHECK(Gorev IN ('resepsiyon','kat_gorevlisi','yonetici')),
 IseGiris date NOT NULL
);
CREATE TABLE Kullanici (
 KullaniciID int IDENTITY PRIMARY KEY, KullaniciAdi nvarchar(100) NOT NULL UNIQUE,
 SifreHash nvarchar(250) NOT NULL, Rol varchar(15) NOT NULL CHECK(Rol IN ('misafir','resepsiyon','yonetici')),
 MisafirID int NULL REFERENCES Misafir(MisafirID), PersonelID int NULL REFERENCES Personel(PersonelID),
 CHECK((Rol='misafir' AND MisafirID IS NOT NULL AND PersonelID IS NULL)
 OR (Rol IN ('resepsiyon','yonetici') AND PersonelID IS NOT NULL AND MisafirID IS NULL))
);
CREATE UNIQUE INDEX UX_Kullanici_Misafir ON Kullanici(MisafirID) WHERE MisafirID IS NOT NULL;
CREATE UNIQUE INDEX UX_Kullanici_Personel ON Kullanici(PersonelID) WHERE PersonelID IS NOT NULL;
CREATE TABLE Rezervasyon (
 RezervasyonID int IDENTITY PRIMARY KEY, MisafirID int NOT NULL REFERENCES Misafir(MisafirID),
 OdaID int NOT NULL REFERENCES Oda(OdaID), Giris date NOT NULL, Cikis date NOT NULL,
 KisiSayisi int NOT NULL CHECK(KisiSayisi>0),
 Durum varchar(15) NOT NULL DEFAULT 'onayli' CHECK(Durum IN ('beklemede','onayli','iptal','tamamlandi')),
 Olusturma datetime2 NOT NULL DEFAULT SYSDATETIME(),
 CHECK(Giris<Cikis AND DATEDIFF(day,Giris,Cikis)<=365)
);
CREATE TABLE Konaklama (
 KonaklamaID int IDENTITY PRIMARY KEY, RezervasyonID int NOT NULL UNIQUE REFERENCES Rezervasyon(RezervasyonID),
 GercekGiris datetime2 NOT NULL DEFAULT SYSDATETIME(), GercekCikis datetime2 NULL,
 GirisPersonelID int NOT NULL REFERENCES Personel(PersonelID),
 CikisPersonelID int NULL REFERENCES Personel(PersonelID),
 CHECK(GercekCikis IS NULL OR GercekCikis>=GercekGiris)
);
CREATE TABLE EkHizmet (
 HizmetID int IDENTITY PRIMARY KEY, HizmetAdi nvarchar(100) NOT NULL UNIQUE,
 BirimFiyat decimal(12,2) NOT NULL CHECK(BirimFiyat>=0)
);
CREATE TABLE KonaklamaHizmeti (
 KonaklamaHizmetID int IDENTITY PRIMARY KEY, KonaklamaID int NOT NULL REFERENCES Konaklama(KonaklamaID),
 HizmetID int NOT NULL REFERENCES EkHizmet(HizmetID), Adet int NOT NULL CHECK(Adet>0),
 BirimFiyat decimal(12,2) NOT NULL CHECK(BirimFiyat>=0), Tarih datetime2 NOT NULL DEFAULT SYSDATETIME()
);
CREATE TABLE Odeme (
 OdemeID int IDENTITY PRIMARY KEY, KonaklamaID int NOT NULL UNIQUE REFERENCES Konaklama(KonaklamaID),
 Tutar decimal(12,2) NOT NULL CHECK(Tutar>=0),
 OdemeTuru varchar(10) NOT NULL CHECK(OdemeTuru IN ('nakit','kart')), Tarih datetime2 NOT NULL DEFAULT SYSDATETIME()
);
CREATE TABLE TemizlikKaydi (
 TemizlikID int IDENTITY PRIMARY KEY, OdaID int NOT NULL REFERENCES Oda(OdaID),
 PersonelID int NOT NULL REFERENCES Personel(PersonelID),
 Tarih datetime2 NOT NULL DEFAULT SYSDATETIME(), Durum varchar(15) NOT NULL CHECK(Durum IN ('bekliyor','tamamlandi'))
);
CREATE TABLE IslemLog (
 LogID bigint IDENTITY PRIMARY KEY, TabloAdi varchar(30) NOT NULL, Islem varchar(10) NOT NULL,
 KayitID int NOT NULL, Tarih datetime2 NOT NULL DEFAULT SYSDATETIME(),
 EskiDeger nvarchar(max) NULL, YeniDeger nvarchar(max) NULL
);
-- OdaNo ve Eposta UNIQUE kısıtları da indeks oluşturur.
CREATE INDEX IX_Rezervasyon_OdaTarih ON Rezervasyon(OdaID,Giris,Cikis) INCLUDE(Durum);
CREATE INDEX IX_Rezervasyon_Tarih ON Rezervasyon(Giris,Cikis) INCLUDE(OdaID,Durum);
CREATE INDEX IX_Rezervasyon_Misafir ON Rezervasyon(MisafirID,Giris);
CREATE INDEX IX_Temizlik_Oda ON TemizlikKaydi(OdaID,Tarih DESC);
CREATE INDEX IX_Odeme_Tarih ON Odeme(Tarih) INCLUDE(Tutar);
GO
CREATE TRIGGER trg_Rezervasyon_Cakisma ON Rezervasyon AFTER INSERT, UPDATE AS
BEGIN
 SET NOCOUNT ON;
 -- Aynı oda için kilitlenen aralıkta çakışma kontrolü. Eşzamanlı deadlock halinde SQL Server bir işlemi geri alır.
 IF EXISTS (SELECT 1 FROM inserted i JOIN Rezervasyon r WITH(UPDLOCK,HOLDLOCK)
 ON r.OdaID=i.OdaID AND r.RezervasyonID<>i.RezervasyonID AND i.Giris<r.Cikis AND i.Cikis>r.Giris
 WHERE i.Durum<>'iptal' AND r.Durum<>'iptal')
 THROW 50001,N'Aynı oda için çakışan rezervasyon var.',1;
 IF EXISTS(SELECT 1 FROM inserted i JOIN Oda o ON o.OdaID=i.OdaID JOIN OdaTipi t ON t.OdaTipiID=o.OdaTipiID
 WHERE i.KisiSayisi>t.Kapasite) THROW 50002,N'Oda kapasitesi aşıldı.',1;
END;
GO
CREATE TRIGGER trg_Konaklama_Durum ON Konaklama AFTER INSERT,UPDATE AS
BEGIN
 SET NOCOUNT ON;
 UPDATE o SET Durum=CASE WHEN i.GercekCikis IS NULL THEN 'dolu' ELSE 'temizlikte' END
 FROM Oda o JOIN Rezervasyon r ON r.OdaID=o.OdaID JOIN inserted i ON i.RezervasyonID=r.RezervasyonID
 LEFT JOIN deleted d ON d.KonaklamaID=i.KonaklamaID
 WHERE (d.KonaklamaID IS NULL AND i.GercekCikis IS NULL) OR (d.KonaklamaID IS NOT NULL AND d.GercekCikis IS NULL AND i.GercekCikis IS NOT NULL);
 -- Gerçek çıkışta bekleyen temizlik kaydı otomatik oluşturulur.
 INSERT TemizlikKaydi(OdaID,PersonelID,Durum)
 SELECT r.OdaID,COALESCE(i.CikisPersonelID,i.GirisPersonelID),'bekliyor'
 FROM inserted i JOIN deleted d ON d.KonaklamaID=i.KonaklamaID
 JOIN Rezervasyon r ON r.RezervasyonID=i.RezervasyonID
 WHERE d.GercekCikis IS NULL AND i.GercekCikis IS NOT NULL;
END;
GO
CREATE TRIGGER trg_Rezervasyon_Log ON Rezervasyon AFTER INSERT,UPDATE,DELETE AS
BEGIN
 SET NOCOUNT ON;
 INSERT IslemLog(TabloAdi,Islem,KayitID,EskiDeger,YeniDeger)
 SELECT 'Rezervasyon',CASE WHEN d.RezervasyonID IS NULL THEN 'INSERT' WHEN i.RezervasyonID IS NULL THEN 'DELETE' ELSE 'UPDATE' END,
 COALESCE(i.RezervasyonID,d.RezervasyonID),
 CASE WHEN d.RezervasyonID IS NOT NULL THEN (SELECT d.RezervasyonID AS RezervasyonID,d.MisafirID AS MisafirID,d.OdaID AS OdaID,d.Giris AS Giris,d.Cikis AS Cikis,d.KisiSayisi AS KisiSayisi,d.Durum AS Durum,d.Olusturma AS Olusturma FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) END,
 CASE WHEN i.RezervasyonID IS NOT NULL THEN (SELECT i.RezervasyonID AS RezervasyonID,i.MisafirID AS MisafirID,i.OdaID AS OdaID,i.Giris AS Giris,i.Cikis AS Cikis,i.KisiSayisi AS KisiSayisi,i.Durum AS Durum,i.Olusturma AS Olusturma FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) END
 FROM inserted i FULL JOIN deleted d ON i.RezervasyonID=d.RezervasyonID;
END;
GO
CREATE TRIGGER trg_Odeme_Log ON Odeme AFTER INSERT,UPDATE,DELETE AS
BEGIN
 SET NOCOUNT ON;
 INSERT IslemLog(TabloAdi,Islem,KayitID,EskiDeger,YeniDeger)
 SELECT 'Odeme',CASE WHEN d.OdemeID IS NULL THEN 'INSERT' WHEN i.OdemeID IS NULL THEN 'DELETE' ELSE 'UPDATE' END,
 COALESCE(i.OdemeID,d.OdemeID),
 CASE WHEN d.OdemeID IS NOT NULL THEN (SELECT d.OdemeID AS OdemeID,d.KonaklamaID AS KonaklamaID,d.Tutar AS Tutar,d.OdemeTuru AS OdemeTuru,d.Tarih AS Tarih FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) END,
 CASE WHEN i.OdemeID IS NOT NULL THEN (SELECT i.OdemeID AS OdemeID,i.KonaklamaID AS KonaklamaID,i.Tutar AS Tutar,i.OdemeTuru AS OdemeTuru,i.Tarih AS Tarih FOR JSON PATH,WITHOUT_ARRAY_WRAPPER) END
 FROM inserted i FULL JOIN deleted d ON i.OdemeID=d.OdemeID;
END;
GO
CREATE TRIGGER trg_Sezon_Cakisma ON SezonFiyati AFTER INSERT,UPDATE AS
BEGIN
 SET NOCOUNT ON;
 IF EXISTS(SELECT 1 FROM inserted i JOIN SezonFiyati s WITH(UPDLOCK,HOLDLOCK)
 ON s.OdaTipiID=i.OdaTipiID AND s.SezonID<>i.SezonID AND i.Baslangic<s.Bitis AND i.Bitis>s.Baslangic)
 THROW 50003,N'Sezon aralıkları çakışamaz.',1;
END;
GO
CREATE FUNCTION fn_OdaTutari(@OdaID int,@Giris date,@Cikis date)
RETURNS decimal(12,2)
AS
BEGIN
 DECLARE @toplam decimal(12,2)=0,@tip int,@temel decimal(12,2),@fiyat decimal(12,2);
 SELECT @tip=t.OdaTipiID,@temel=t.TemelFiyat FROM Oda o JOIN OdaTipi t ON t.OdaTipiID=o.OdaTipiID WHERE o.OdaID=@OdaID;
 WHILE @Giris<@Cikis
 BEGIN
  SET @fiyat=NULL;
  SELECT @fiyat=GecelikFiyat FROM SezonFiyati WHERE OdaTipiID=@tip AND Baslangic<=@Giris AND Bitis>@Giris;
  SET @toplam=@toplam+COALESCE(@fiyat,@temel);
  SET @Giris=DATEADD(day,1,@Giris);
 END;
 RETURN @toplam;
END;
GO
CREATE PROCEDURE sp_BosOdalar @Giris date,@Cikis date,@OdaTipiID int=NULL,@KisiSayisi int=1 AS
BEGIN
 SET NOCOUNT ON;
 IF @Giris IS NULL OR @Cikis IS NULL OR @Giris>=@Cikis OR DATEDIFF(day,@Giris,@Cikis)>365 OR @KisiSayisi<1
 THROW 50004,N'Geçersiz tarih aralığı veya kişi sayısı.',1;
 SELECT o.OdaID,o.OdaNo,o.Kat,t.TipAdi,t.Kapasite,o.Durum,dbo.fn_OdaTutari(o.OdaID,@Giris,@Cikis) ToplamFiyat
 FROM Oda o JOIN OdaTipi t ON t.OdaTipiID=o.OdaTipiID
 WHERE o.Durum<>'bakimda' AND t.Kapasite>=@KisiSayisi AND (@OdaTipiID IS NULL OR o.OdaTipiID=@OdaTipiID)
 AND NOT EXISTS(SELECT 1 FROM Rezervasyon r WHERE r.OdaID=o.OdaID AND r.Durum<>'iptal' AND r.Giris<@Cikis AND r.Cikis>@Giris)
 ORDER BY o.OdaNo;
END;
GO
CREATE PROCEDURE sp_KonaklamaTutari @KonaklamaID int AS
BEGIN
 SET NOCOUNT ON;
 SELECT k.KonaklamaID,f.OdaTutari,h.HizmetTutari,f.OdaTutari+h.HizmetTutari Toplam
 FROM Konaklama k JOIN Rezervasyon r ON r.RezervasyonID=k.RezervasyonID
 CROSS APPLY(SELECT dbo.fn_OdaTutari(r.OdaID,r.Giris,r.Cikis) OdaTutari) f
 CROSS APPLY(SELECT COALESCE(SUM(Adet*BirimFiyat),0) HizmetTutari FROM KonaklamaHizmeti WHERE KonaklamaID=k.KonaklamaID) h
 WHERE k.KonaklamaID=@KonaklamaID;
END;
GO
CREATE PROCEDURE sp_AylikRapor @Yil int,@Ay int AS
BEGIN
 SET NOCOUNT ON;
 DECLARE @bas date=DATEFROMPARTS(@Yil,@Ay,1),@son date,@kapasite int,@dolu int;
 SET @son=DATEADD(month,1,@bas);
 SELECT @kapasite=COUNT(*)*DATEDIFF(day,@bas,@son) FROM Oda;
 SELECT @dolu=COALESCE(SUM(DATEDIFF(day,CASE WHEN Giris<@bas THEN @bas ELSE Giris END,CASE WHEN Cikis>@son THEN @son ELSE Cikis END)),0)
 FROM Rezervasyon WHERE Durum IN ('onayli','tamamlandi') AND Giris<@son AND Cikis>@bas;
 SELECT @Yil Yil,@Ay Ay,@dolu DoluOdaGece,@kapasite ToplamOdaGece,
 CAST(100.0*@dolu/NULLIF(@kapasite,0) AS decimal(6,2)) DolulukYuzdesi,
 (SELECT COALESCE(SUM(Tutar),0) FROM Odeme WHERE Tarih>=@bas AND Tarih<@son) Gelir;
END;
GO
CREATE VIEW vw_GunlukGirisCikis AS
 SELECT r.RezervasyonID,m.Ad,m.Soyad,o.OdaNo,r.Giris,r.Cikis,r.Durum,k.KonaklamaID,
 k.GercekGiris,k.GercekCikis,
 CASE WHEN r.Giris=CAST(GETDATE() AS date) THEN 'giris' ELSE 'cikis' END Islem
 FROM Rezervasyon r JOIN Misafir m ON m.MisafirID=r.MisafirID JOIN Oda o ON o.OdaID=r.OdaID
 LEFT JOIN Konaklama k ON k.RezervasyonID=r.RezervasyonID
 WHERE r.Durum<>'iptal' AND (r.Giris=CAST(GETDATE() AS date) OR r.Cikis=CAST(GETDATE() AS date));
GO
CREATE VIEW vw_OdaDurum AS
 SELECT o.OdaID,o.OdaNo,o.Kat,t.TipAdi,o.Durum,
 (SELECT MAX(Tarih) FROM TemizlikKaydi WHERE OdaID=o.OdaID AND Durum='tamamlandi') SonTemizlik
 FROM Oda o JOIN OdaTipi t ON t.OdaTipiID=o.OdaTipiID;
GO
CREATE PROCEDURE sp_RezervasyonOlustur @MisafirID int,@OdaID int,@Giris date,@Cikis date,@KisiSayisi int AS
BEGIN
 SET NOCOUNT ON; SET XACT_ABORT ON;
 IF @Giris<CAST(GETDATE() AS date) THROW 50005,N'Geçmişe rezervasyon yapılamaz.',1;
 BEGIN TRY
 BEGIN TRAN;
 IF NOT EXISTS(SELECT 1 FROM Oda WITH(UPDLOCK,HOLDLOCK) WHERE OdaID=@OdaID AND Durum<>'bakimda')
 THROW 50006,N'Oda kullanılamıyor.',1;
 INSERT Rezervasyon(MisafirID,OdaID,Giris,Cikis,KisiSayisi) VALUES(@MisafirID,@OdaID,@Giris,@Cikis,@KisiSayisi);
 DECLARE @id int=SCOPE_IDENTITY();
 COMMIT;
 SELECT @id RezervasyonID;
 END TRY BEGIN CATCH IF @@TRANCOUNT>0 ROLLBACK; THROW; END CATCH;
END;
GO
CREATE PROCEDURE sp_CheckIn @RezervasyonID int,@PersonelID int AS
BEGIN
 SET NOCOUNT ON; SET XACT_ABORT ON;
 BEGIN TRY BEGIN TRAN;
 DECLARE @oda int;
 SELECT @oda=OdaID FROM Rezervasyon WITH(UPDLOCK,HOLDLOCK) WHERE RezervasyonID=@RezervasyonID AND Durum='onayli'
 AND CAST(GETDATE() AS date)>=Giris AND CAST(GETDATE() AS date)<Cikis;
 IF @oda IS NULL OR NOT EXISTS(SELECT 1 FROM Oda WITH(UPDLOCK,HOLDLOCK) WHERE OdaID=@oda AND Durum='bos')
 THROW 50007,N'Rezervasyon bugün girişe uygun değil veya oda hazır değil.',1;
 INSERT Konaklama(RezervasyonID,GirisPersonelID) VALUES(@RezervasyonID,@PersonelID);
 DECLARE @id int=SCOPE_IDENTITY(); COMMIT; SELECT @id KonaklamaID;
 END TRY BEGIN CATCH IF @@TRANCOUNT>0 ROLLBACK; THROW; END CATCH;
END;
GO
CREATE PROCEDURE sp_HizmetEkle @KonaklamaID int,@HizmetID int,@Adet int AS
BEGIN
 SET NOCOUNT ON; SET XACT_ABORT ON;
 BEGIN TRY BEGIN TRAN;
 IF NOT EXISTS(SELECT 1 FROM Konaklama WITH(UPDLOCK,HOLDLOCK) WHERE KonaklamaID=@KonaklamaID AND GercekCikis IS NULL)
 THROW 50008,N'Açık konaklama bulunamadı.',1;
 INSERT KonaklamaHizmeti(KonaklamaID,HizmetID,Adet,BirimFiyat)
 SELECT @KonaklamaID,HizmetID,@Adet,BirimFiyat FROM EkHizmet WHERE HizmetID=@HizmetID;
 IF @@ROWCOUNT=0 THROW 50009,N'Hizmet bulunamadı.',1;
 COMMIT;
 END TRY BEGIN CATCH IF @@TRANCOUNT>0 ROLLBACK; THROW; END CATCH;
END;
GO
CREATE PROCEDURE sp_CheckOut @KonaklamaID int,@PersonelID int,@OdemeTuru varchar(10),@BeklenenTutar decimal(12,2)=NULL AS
BEGIN
 SET NOCOUNT ON; SET XACT_ABORT ON;
 BEGIN TRY BEGIN TRAN;
 DECLARE @r int,@toplam decimal(12,2);
 SELECT @r=RezervasyonID FROM Konaklama WITH(UPDLOCK,HOLDLOCK)
 WHERE KonaklamaID=@KonaklamaID AND GercekCikis IS NULL;
 IF @r IS NULL THROW 50010,N'Açık konaklama bulunamadı.',1;
 DECLARE @t TABLE(KonaklamaID int,OdaTutari decimal(12,2),HizmetTutari decimal(12,2),Toplam decimal(12,2));
 INSERT @t EXEC sp_KonaklamaTutari @KonaklamaID;
 SELECT @toplam=Toplam FROM @t;
 UPDATE Konaklama SET GercekCikis=SYSDATETIME(),CikisPersonelID=@PersonelID WHERE KonaklamaID=@KonaklamaID;
 UPDATE Rezervasyon SET Durum='tamamlandi' WHERE RezervasyonID=@r;
 IF @BeklenenTutar IS NOT NULL AND @BeklenenTutar<>@toplam THROW 50012,N'Girilen ödeme tutarı hesapla uyuşmuyor. İşlem geri alındı.',1;
 -- Geçersiz ödeme türü CHECK kısıtını ihlal eder; yukarıdaki güncellemeler de geri alınır.
 INSERT Odeme(KonaklamaID,Tutar,OdemeTuru) VALUES(@KonaklamaID,@toplam,@OdemeTuru);
 COMMIT;
 SELECT @KonaklamaID KonaklamaID,@toplam Toplam;
 END TRY BEGIN CATCH IF @@TRANCOUNT>0 ROLLBACK; THROW; END CATCH;
END;
GO
CREATE PROCEDURE sp_TemizlikTamamla @OdaID int,@PersonelID int AS
BEGIN
 SET NOCOUNT ON; SET XACT_ABORT ON;
 BEGIN TRY BEGIN TRAN;
 UPDATE Oda SET Durum='bos' WHERE OdaID=@OdaID AND Durum='temizlikte';
 IF @@ROWCOUNT=0 THROW 50011,N'Oda temizlikte değil.',1;
 UPDATE TemizlikKaydi SET Durum='tamamlandi',PersonelID=@PersonelID,Tarih=SYSDATETIME()
 WHERE TemizlikID=(SELECT TOP 1 TemizlikID FROM TemizlikKaydi WHERE OdaID=@OdaID AND Durum='bekliyor' ORDER BY Tarih DESC,TemizlikID DESC);
 IF @@ROWCOUNT=0 INSERT TemizlikKaydi(OdaID,PersonelID,Durum) VALUES(@OdaID,@PersonelID,'tamamlandi');
 COMMIT;
 END TRY BEGIN CATCH IF @@TRANCOUNT>0 ROLLBACK; THROW; END CATCH;
END;
GO
USE OtelDB;
GO
SET XACT_ABORT ON;
BEGIN TRAN;
INSERT OdaTipi(TipAdi,Kapasite,Aciklama,TemelFiyat) VALUES
(N'Standart',2,N'Çift kişilik oda',1800),(N'Deluxe',3,N'Geniş oda',2600),(N'Suit',4,N'Aile süiti',3900);
DECLARE @i int=1;
WHILE @i<=20
BEGIN
 INSERT Oda(OdaNo,Kat,OdaTipiID) VALUES(CAST(100+@i AS nvarchar(15)),CASE WHEN @i<=10 THEN 1 ELSE 2 END,CASE WHEN @i<=10 THEN 1 WHEN @i<=16 THEN 2 ELSE 3 END);
 SET @i+=1;
END;
INSERT Personel(Ad,Soyad,Gorev,IseGiris) VALUES(N'Deniz',N'Kaya','resepsiyon','2023-01-01'),(N'Ece',N'Yılmaz','yonetici','2022-01-01'),(N'Mert',N'Demir','kat_gorevlisi','2024-01-01');
INSERT EkHizmet(HizmetAdi,BirimFiyat) VALUES(N'Kahvaltı',350),(N'Spa',900),(N'Otopark',200),(N'Oda servisi',450);
DECLARE @bugun date=CAST(GETDATE() AS date);
INSERT SezonFiyati(OdaTipiID,Baslangic,Bitis,GecelikFiyat)
SELECT OdaTipiID,DATEADD(day,2,@bugun),DATEADD(day,32,@bugun),TemelFiyat*1.25 FROM OdaTipi;
SET @i=1;
WHILE @i<=50
BEGIN
 INSERT Misafir(Ad,Soyad,KimlikNo,Telefon,Eposta,DogumTarihi)
 VALUES(CONCAT(N'Misafir ',@i),N'Örnek',CONCAT('DEMO-',@i),CONCAT('555000',RIGHT('0000'+CAST(@i AS varchar(4)),4)),CONCAT('misafir',@i,'@example.test'),'1990-01-01');
 SET @i+=1;
END;
-- 180 geçmiş rezervasyon + 20 bugün giriş. Aynı odada çakışma yok.
SET @i=0;
WHILE @i<200
BEGIN
 DECLARE @offset int=(@i/20-9)*4;
 INSERT Rezervasyon(MisafirID,OdaID,Giris,Cikis,KisiSayisi,Durum)
 VALUES(@i%50+1,@i%20+1,DATEADD(day,@offset,@bugun),DATEADD(day,@offset+2,@bugun),2,
 CASE WHEN @i<180 THEN 'tamamlandi' ELSE 'onayli' END);
 SET @i+=1;
END;
INSERT Konaklama(RezervasyonID,GercekGiris,GercekCikis,GirisPersonelID,CikisPersonelID)
SELECT RezervasyonID,CAST(Giris AS datetime2),CAST(Cikis AS datetime2),1,1 FROM Rezervasyon WHERE Durum='tamamlandi';
INSERT Odeme(KonaklamaID,Tutar,OdemeTuru,Tarih)
SELECT k.KonaklamaID,dbo.fn_OdaTutari(r.OdaID,r.Giris,r.Cikis),'kart',k.GercekCikis
FROM Konaklama k JOIN Rezervasyon r ON r.RezervasyonID=k.RezervasyonID;
INSERT TemizlikKaydi(OdaID,PersonelID,Durum) SELECT OdaID,3,'tamamlandi' FROM Oda;
UPDATE Oda SET Durum='bos';
COMMIT;
SELECT (SELECT COUNT(*) FROM Oda) Oda,(SELECT COUNT(*) FROM Misafir) Misafir,(SELECT COUNT(*) FROM Rezervasyon) Rezervasyon;
GO
-- Mevcut proje için tek güncelleme. Tablo silmez; yeniden çalıştırılabilir.
-- Sunucuyu durdurun, DataGrip'te master bağlantısıyla Run SQL Script kullanın.
USE OtelDB;
GO
-- Önceki revizyondaki nesneler de burada bulunur (v1 ve v2 uyumlu).
ALTER PROCEDURE sp_CheckOut @KonaklamaID int,@PersonelID int,@OdemeTuru varchar(10),@BeklenenTutar decimal(12,2)=NULL AS
BEGIN
 SET NOCOUNT ON; SET XACT_ABORT ON;
 BEGIN TRY BEGIN TRAN;
 DECLARE @r int,@toplam decimal(12,2);
 SELECT @r=RezervasyonID FROM Konaklama WITH(UPDLOCK,HOLDLOCK)
 WHERE KonaklamaID=@KonaklamaID AND GercekCikis IS NULL;
 IF @r IS NULL THROW 50010,N'Açık konaklama bulunamadı.',1;
 DECLARE @t TABLE(KonaklamaID int,OdaTutari decimal(12,2),HizmetTutari decimal(12,2),Toplam decimal(12,2));
 INSERT @t EXEC sp_KonaklamaTutari @KonaklamaID;
 SELECT @toplam=Toplam FROM @t;
 UPDATE Konaklama SET GercekCikis=SYSDATETIME(),CikisPersonelID=@PersonelID WHERE KonaklamaID=@KonaklamaID;
 UPDATE Rezervasyon SET Durum='tamamlandi' WHERE RezervasyonID=@r;
 IF @BeklenenTutar IS NOT NULL AND @BeklenenTutar<>@toplam THROW 50012,N'Girilen ödeme tutarı hesapla uyuşmuyor. İşlem geri alındı.',1;
 -- Geçersiz ödeme türü CHECK kısıtını ihlal eder; yukarıdaki güncellemeler de geri alınır.
 INSERT Odeme(KonaklamaID,Tutar,OdemeTuru) VALUES(@KonaklamaID,@toplam,@OdemeTuru);
 COMMIT;
 SELECT @KonaklamaID KonaklamaID,@toplam Toplam;
 END TRY BEGIN CATCH IF @@TRANCOUNT>0 ROLLBACK; THROW; END CATCH;
END;
GO
ALTER TRIGGER trg_Konaklama_Durum ON Konaklama AFTER INSERT,UPDATE AS
BEGIN
 SET NOCOUNT ON;
 UPDATE o SET Durum=CASE WHEN i.GercekCikis IS NULL THEN 'dolu' ELSE 'temizlikte' END
 FROM Oda o JOIN Rezervasyon r ON r.OdaID=o.OdaID JOIN inserted i ON i.RezervasyonID=r.RezervasyonID
 LEFT JOIN deleted d ON d.KonaklamaID=i.KonaklamaID
 WHERE (d.KonaklamaID IS NULL AND i.GercekCikis IS NULL) OR (d.KonaklamaID IS NOT NULL AND d.GercekCikis IS NULL AND i.GercekCikis IS NOT NULL);
 -- Gerçek çıkışta bekleyen temizlik kaydı otomatik oluşturulur.
 INSERT TemizlikKaydi(OdaID,PersonelID,Durum)
 SELECT r.OdaID,COALESCE(i.CikisPersonelID,i.GirisPersonelID),'bekliyor'
 FROM inserted i JOIN deleted d ON d.KonaklamaID=i.KonaklamaID
 JOIN Rezervasyon r ON r.RezervasyonID=i.RezervasyonID
 WHERE d.GercekCikis IS NULL AND i.GercekCikis IS NOT NULL;
END;
GO
ALTER PROCEDURE sp_TemizlikTamamla @OdaID int,@PersonelID int AS
BEGIN
 SET NOCOUNT ON; SET XACT_ABORT ON;
 BEGIN TRY BEGIN TRAN;
 UPDATE Oda SET Durum='bos' WHERE OdaID=@OdaID AND Durum='temizlikte';
 IF @@ROWCOUNT=0 THROW 50011,N'Oda temizlikte değil.',1;
 UPDATE TemizlikKaydi SET Durum='tamamlandi',PersonelID=@PersonelID,Tarih=SYSDATETIME()
 WHERE TemizlikID=(SELECT TOP 1 TemizlikID FROM TemizlikKaydi WHERE OdaID=@OdaID AND Durum='bekliyor' ORDER BY Tarih DESC,TemizlikID DESC);
 IF @@ROWCOUNT=0 INSERT TemizlikKaydi(OdaID,PersonelID,Durum) VALUES(@OdaID,@PersonelID,'tamamlandi');
 COMMIT;
 END TRY BEGIN CATCH IF @@TRANCOUNT>0 ROLLBACK; THROW; END CATCH;
END;
GO
IF OBJECT_ID('dbo.Bildirim','U') IS NULL
BEGIN
 CREATE TABLE dbo.Bildirim (
  BildirimID int IDENTITY PRIMARY KEY,
  RezervasyonID int NOT NULL REFERENCES dbo.Rezervasyon(RezervasyonID),
  Tur varchar(20) NOT NULL CHECK(Tur IN ('onay','iptal','odeme')),
  Baslik nvarchar(120) NOT NULL,
  Mesaj nvarchar(400) NOT NULL,
  Tarih datetime2 NOT NULL DEFAULT SYSDATETIME(),
  Durum varchar(15) NOT NULL DEFAULT 'simulasyon' CHECK(Durum='simulasyon'),
  CONSTRAINT UQ_Bildirim_RezTur UNIQUE(RezervasyonID,Tur)
 );
 CREATE INDEX IX_Bildirim_Tarih ON dbo.Bildirim(Tarih DESC);
END;
GO
CREATE OR ALTER TRIGGER dbo.trg_Bildirim_Rezervasyon ON dbo.Rezervasyon AFTER INSERT,UPDATE AS
BEGIN
 SET NOCOUNT ON;
 INSERT dbo.Bildirim(RezervasyonID,Tur,Baslik,Mesaj)
 SELECT i.RezervasyonID,CASE i.Durum WHEN 'onayli' THEN 'onay' ELSE 'iptal' END,
 CASE i.Durum WHEN 'onayli' THEN N'Rezervasyonunuz onaylandı' ELSE N'Rezervasyonunuz iptal edildi' END,
 CONCAT(N'Rezervasyon R-',i.RezervasyonID,N' | ',CONVERT(nvarchar(10),i.Giris,23),N' – ',CONVERT(nvarchar(10),i.Cikis,23))
 FROM inserted i LEFT JOIN deleted d ON d.RezervasyonID=i.RezervasyonID
 WHERE i.Durum IN ('onayli','iptal') AND (d.RezervasyonID IS NULL OR d.Durum<>i.Durum)
 AND NOT EXISTS(SELECT 1 FROM dbo.Bildirim b WHERE b.RezervasyonID=i.RezervasyonID AND b.Tur=CASE i.Durum WHEN 'onayli' THEN 'onay' ELSE 'iptal' END);
END;
GO
CREATE OR ALTER TRIGGER dbo.trg_Bildirim_Odeme ON dbo.Odeme AFTER INSERT AS
BEGIN
 SET NOCOUNT ON;
 INSERT dbo.Bildirim(RezervasyonID,Tur,Baslik,Mesaj)
 SELECT k.RezervasyonID,'odeme',N'Konaklama ödeme özeti',CONCAT(N'Tahsilat kaydı: ',i.Tutar,N' TL · ',i.OdemeTuru)
 FROM inserted i JOIN dbo.Konaklama k ON k.KonaklamaID=i.KonaklamaID
 WHERE NOT EXISTS(SELECT 1 FROM dbo.Bildirim b WHERE b.RezervasyonID=k.RezervasyonID AND b.Tur='odeme');
END;
GO
-- En az 24 oda, 60 misafir, 260 rezervasyon. Var olan satırlara dokunulmaz.
SET XACT_ABORT ON;
BEGIN TRY
 BEGIN TRAN;
 DECLARE @n int=1,@tip int,@oda int,@misafir int,@personel int,@g date,@c date,@r int,@k int,@f decimal(12,2);
 SELECT @tip=MIN(OdaTipiID) FROM dbo.OdaTipi WHERE Kapasite>=2;
 SELECT @personel=MIN(PersonelID) FROM dbo.Personel WHERE Gorev='resepsiyon';
 IF @tip IS NULL OR @personel IS NULL THROW 50031,N'Önce temel demo kurulumu yapılmalıdır.',1;
 WHILE (SELECT COUNT(*) FROM dbo.Oda)<24
 BEGIN
  IF NOT EXISTS(SELECT 1 FROM dbo.Oda WHERE OdaNo=CONCAT('3',RIGHT('00'+CAST(@n AS varchar(5)),2))) 
   INSERT dbo.Oda(OdaNo,Kat,OdaTipiID,Durum) VALUES(CONCAT('3',RIGHT('00'+CAST(@n AS varchar(5)),2)),3,@tip,'bos');
  SET @n+=1;
  IF @n>99 THROW 50032,N'Ek oda numarası oluşturulamadı.',1;
 END;
 SET @n=1;
 WHILE (SELECT COUNT(*) FROM dbo.Misafir)<60
 BEGIN
  IF NOT EXISTS(SELECT 1 FROM dbo.Misafir WHERE KimlikNo=CONCAT('REV3-',@n) OR Eposta=CONCAT('rev3-',@n,'@example.test'))
   INSERT dbo.Misafir(Ad,Soyad,KimlikNo,Telefon,Eposta,DogumTarihi)
   VALUES(CONCAT(N'Konuk ',@n),N'Demo',CONCAT('REV3-',@n),CONCAT('555101',RIGHT('0000'+CAST(@n AS varchar(4)),4)),CONCAT('rev3-',@n,'@example.test'),'1992-06-15');
  SET @n+=1;
 END;
 SELECT @misafir=MIN(MisafirID) FROM dbo.Misafir;
 SET @n=1;
 WHILE (SELECT COUNT(*) FROM dbo.Rezervasyon)<260
 BEGIN
  -- İki gece, geçmişte. Her oda aralığı veritabanı triggerı ile ayrıca doğrulanır.
  SET @g=DATEADD(day,-(4+@n*3),CAST(GETDATE() AS date));
  SET @c=DATEADD(day,2,@g);
  SET @oda=NULL;
  SELECT TOP 1 @oda=o.OdaID FROM dbo.Oda o JOIN dbo.OdaTipi t ON t.OdaTipiID=o.OdaTipiID
  WHERE t.Kapasite>=2 AND NOT EXISTS(SELECT 1 FROM dbo.Rezervasyon r WHERE r.OdaID=o.OdaID AND r.Durum<>'iptal' AND r.Giris<@c AND r.Cikis>@g)
  ORDER BY (SELECT COUNT(*) FROM dbo.Rezervasyon r WHERE r.OdaID=o.OdaID),o.OdaID;
  IF @oda IS NOT NULL
  BEGIN
   SELECT @misafir=COALESCE((SELECT MIN(MisafirID) FROM dbo.Misafir WHERE MisafirID>@misafir),(SELECT MIN(MisafirID) FROM dbo.Misafir));
   INSERT dbo.Rezervasyon(MisafirID,OdaID,Giris,Cikis,KisiSayisi,Durum) VALUES(@misafir,@oda,@g,@c,2,'tamamlandi');
   SET @r=SCOPE_IDENTITY();
   INSERT dbo.Konaklama(RezervasyonID,GercekGiris,GercekCikis,GirisPersonelID,CikisPersonelID)
    VALUES(@r,CAST(@g AS datetime2),CAST(@c AS datetime2),@personel,@personel);
   SET @k=SCOPE_IDENTITY();
   SET @f=dbo.fn_OdaTutari(@oda,@g,@c);
   INSERT dbo.Odeme(KonaklamaID,Tutar,OdemeTuru,Tarih) VALUES(@k,@f,'kart',CAST(@c AS datetime2));
  END;
  SET @n+=1;
  IF @n>2000 THROW 50033,N'Örnek rezervasyon oluşturulamadı.',1;
 END;
 -- Hâlihazırda onaylanan rezervasyonlar için geriye dönük demo bildirimleri.
 INSERT dbo.Bildirim(RezervasyonID,Tur,Baslik,Mesaj)
 SELECT r.RezervasyonID,'onay',N'Rezervasyonunuz onaylandı',CONCAT(N'Rezervasyon R-',r.RezervasyonID,N' | ',CONVERT(nvarchar(10),r.Giris,23),N' – ',CONVERT(nvarchar(10),r.Cikis,23))
 FROM dbo.Rezervasyon r WHERE r.Durum='onayli' AND NOT EXISTS(SELECT 1 FROM dbo.Bildirim b WHERE b.RezervasyonID=r.RezervasyonID AND b.Tur='onay');
 COMMIT;
END TRY
BEGIN CATCH
 IF @@TRANCOUNT>0 ROLLBACK;
 THROW;
END CATCH;
GO
SELECT (SELECT COUNT(*) FROM dbo.Oda) Oda,(SELECT COUNT(*) FROM dbo.Misafir) Misafir,
 (SELECT COUNT(*) FROM dbo.Rezervasyon) Rezervasyon,(SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0) Tablo,
 (SELECT COUNT(*) FROM sys.triggers WHERE is_ms_shipped=0) [Trigger];
GO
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
