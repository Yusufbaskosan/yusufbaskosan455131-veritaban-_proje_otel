-- DEMO veritabanında, temiz kurulumdan sonra çalıştırın. Başarılı check-in/out demo verisini değiştirir.
USE OtelDB;
GO
SET NOCOUNT ON;
SELECT COUNT(*) AS OdaSayisi FROM Oda;
SELECT COUNT(*) AS MisafirSayisi FROM Misafir;
SELECT COUNT(*) AS RezervasyonSayisi FROM Rezervasyon;
SELECT name FROM sys.triggers WHERE parent_class=1;
SELECT name FROM sys.procedures WHERE name LIKE 'sp[_]%';
SELECT name FROM sys.views WHERE name LIKE 'vw[_]%';
GO
-- 1. Çakışan tarihler: doğrudan INSERT, uygulama kullanılmadan engellenir.
DECLARE @r int,@o int,@g date,@c date;
SELECT TOP 1 @r=RezervasyonID,@o=OdaID,@g=Giris,@c=Cikis FROM Rezervasyon WHERE Durum='onayli' ORDER BY RezervasyonID;
BEGIN TRY
 BEGIN TRAN;
 INSERT Rezervasyon(MisafirID,OdaID,Giris,Cikis,KisiSayisi) VALUES(1,@o,@g,@c,1);
 ROLLBACK;
 SELECT 'FAIL: cakisma engellenmedi' Sonuc;
END TRY BEGIN CATCH
 IF @@TRANCOUNT>0 ROLLBACK;
 SELECT CASE WHEN ERROR_NUMBER()=50001 THEN 'PASS: cakisma engellendi' ELSE 'FAIL: beklenmeyen hata' END Sonuc,ERROR_NUMBER() Hata,ERROR_MESSAGE() Mesaj;
END CATCH;
GO
-- 2. Check-in -> dolu; geçersiz ödeme -> rollback; başarılı ödeme -> temizlikte.
DECLARE @r int,@o int,@k int;
SELECT TOP 1 @r=r.RezervasyonID,@o=r.OdaID FROM Rezervasyon r JOIN Oda o ON r.OdaID=o.OdaID
 WHERE r.Durum='onayli' AND r.Giris=CAST(GETDATE() AS date) AND o.Durum='bos'
 AND NOT EXISTS(SELECT 1 FROM Konaklama k WHERE k.RezervasyonID=r.RezervasyonID) ORDER BY r.RezervasyonID;
IF @r IS NULL THROW 50020,N'Bugün için hazır demo rezervasyon yok.',1;
EXEC sp_CheckIn @r,1;
SELECT @k=KonaklamaID FROM Konaklama WHERE RezervasyonID=@r;
SELECT CASE WHEN Durum='dolu' THEN 'PASS' ELSE 'FAIL' END AS CheckIn,Durum FROM Oda WHERE OdaID=@o;
EXEC sp_HizmetEkle @k,1,2;
EXEC sp_KonaklamaTutari @k;
DECLARE @rapor TABLE(KonaklamaID int,OdaTutari decimal(12,2),HizmetTutari decimal(12,2),Toplam decimal(12,2));
INSERT @rapor EXEC sp_KonaklamaTutari @k;
DECLARE @yanlis decimal(12,2),@dogru decimal(12,2);
SELECT @dogru=Toplam,@yanlis=Toplam+1 FROM @rapor;
BEGIN TRY
 EXEC sp_CheckOut @k,1,'kart',@yanlis;
 SELECT 'FAIL: yanlis tutar kabul edildi' Sonuc;
END TRY BEGIN CATCH
 SELECT ERROR_NUMBER() Hata,ERROR_MESSAGE() Mesaj;
END CATCH;
SELECT CASE WHEN k.GercekCikis IS NULL AND o.Durum='dolu' AND r.Durum='onayli' AND p.OdemeID IS NULL
 THEN 'PASS: rollback' ELSE 'FAIL: rollback' END Sonuc
FROM Konaklama k JOIN Rezervasyon r ON r.RezervasyonID=k.RezervasyonID JOIN Oda o ON o.OdaID=r.OdaID
LEFT JOIN Odeme p ON p.KonaklamaID=k.KonaklamaID WHERE k.KonaklamaID=@k;
EXEC sp_CheckOut @k,1,'kart',@dogru;
SELECT CASE WHEN k.GercekCikis IS NOT NULL AND o.Durum='temizlikte' AND r.Durum='tamamlandi' AND p.OdemeID IS NOT NULL
 THEN 'PASS: checkout' ELSE 'FAIL: checkout' END Sonuc,p.Tutar,o.Durum
FROM Konaklama k JOIN Rezervasyon r ON r.RezervasyonID=k.RezervasyonID JOIN Oda o ON o.OdaID=r.OdaID
LEFT JOIN Odeme p ON p.KonaklamaID=k.KonaklamaID WHERE k.KonaklamaID=@k;
SELECT TOP 10 * FROM IslemLog ORDER BY LogID DESC;
SELECT TOP 1 TemizlikID,Durum FROM TemizlikKaydi WHERE OdaID=@o ORDER BY TemizlikID DESC;
EXEC sp_TemizlikTamamla @o,1;
SELECT Durum FROM Oda WHERE OdaID=@o;
GO
-- 3. Gece gece sezon hesabı: örnek sezon öncesinden 4 gece, ilk 2 temel, son 2 sezon.
DECLARE @g date=(SELECT DATEADD(day,-2,MIN(Baslangic)) FROM dbo.SezonFiyati WHERE OdaTipiID=1),@c date;
SET @c=DATEADD(day,4,@g);
SELECT dbo.fn_OdaTutari(1,@g,@c) AS Gercek,CAST(2*1800+2*2250 AS decimal(12,2)) Beklenen,
 CASE WHEN dbo.fn_OdaTutari(1,@g,@c)=8100 THEN 'PASS' ELSE 'FAIL' END Sonuc;
SELECT * FROM vw_GunlukGirisCikis;
SELECT * FROM vw_OdaDurum;
DECLARE @y int=YEAR(GETDATE()),@a int=MONTH(GETDATE());
EXEC sp_AylikRapor @y,@a;
GO
-- 4. Fiyat sabitleme: geçici rezervasyonu, değişen tarifeyi ve tüm logları geri alır.
-- Yalnızca V6 kurulumu tamamlandıktan sonra çalıştırılır.
DECLARE @g date=DATEADD(day,90,CAST(GETDATE() AS date)),@c date=DATEADD(day,92,CAST(GETDATE() AS date)),@o int,@tip int,@m int,@r int,@eski decimal(12,2),@yeni decimal(12,2);
SELECT TOP 1 @o=o.OdaID,@tip=o.OdaTipiID FROM Oda o WHERE o.Durum<>'bakimda'
AND NOT EXISTS(SELECT 1 FROM Rezervasyon r WHERE r.OdaID=o.OdaID AND r.Durum<>'iptal' AND r.Giris<@c AND r.Cikis>@g) ORDER BY o.OdaID;
SELECT @m=MIN(MisafirID) FROM Misafir;
IF @o IS NULL THROW 50044,N'Fiyat testi için müsait oda bulunamadı.',1;
BEGIN TRY
 BEGIN TRAN;
 EXEC dbo.sp_RezervasyonOlustur @m,@o,@g,@c,1;
 SELECT @r=MAX(RezervasyonID) FROM dbo.Rezervasyon WHERE MisafirID=@m AND OdaID=@o AND Giris=@g AND Cikis=@c;
 SELECT @eski=SUM(Fiyat) FROM dbo.RezervasyonGece WHERE RezervasyonID=@r;
 UPDATE dbo.OdaTipi SET TemelFiyat=TemelFiyat+100 WHERE OdaTipiID=@tip;
 SELECT @yeni=SUM(Fiyat) FROM dbo.RezervasyonGece WHERE RezervasyonID=@r;
 SELECT CASE WHEN @eski=@yeni AND @eski IS NOT NULL AND (SELECT COUNT(*) FROM dbo.RezervasyonGece WHERE RezervasyonID=@r)=2 THEN 'PASS: fiyat sabit' ELSE 'FAIL: fiyat sabit degil' END Sonuc,@eski Onceki,@yeni Sonraki;
 ROLLBACK;
END TRY BEGIN CATCH IF @@TRANCOUNT>0 ROLLBACK; THROW; END CATCH;
GO
-- 5. Haftalık takvim ve fiyat tablosu
DECLARE @bas date=CAST(GETDATE() AS date),@bit date=DATEADD(day,7,CAST(GETDATE() AS date));
EXEC dbo.sp_ResepsiyonTakvimi @bas,@bit;
SELECT COUNT(*) AS SabitGeceler FROM dbo.RezervasyonGece;
GO
