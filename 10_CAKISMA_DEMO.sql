-- DataGrip > Run SQL Script. Yalnızca demo veritabanı için.
-- Çakışmaları SQL Server fiilen dener. Deneme satırları geri alınır.
-- IDENTITY numaralarında boşluk oluşması normaldir.
USE OtelDB;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @o int,@a int,@b int,@g date=DATEADD(day,140,CONVERT(date,GETDATE())),@c date;
SET @c=DATEADD(day,2,@g);
SELECT @a=MIN(MisafirID),@b=MAX(MisafirID) FROM dbo.Misafir;
SELECT TOP(1) @o=OdaID FROM dbo.Oda o WHERE Durum<>'bakimda'
AND NOT EXISTS(SELECT 1 FROM dbo.Rezervasyon r WHERE r.OdaID=o.OdaID AND r.Durum<>'iptal' AND r.Giris<DATEADD(day,1,@c) AND r.Cikis>@g)
AND NOT EXISTS(SELECT 1 FROM dbo.vw_AktifSecim s WHERE s.OdaID=o.OdaID AND s.Giris<DATEADD(day,1,@c) AND s.Cikis>@g) ORDER BY OdaID;
IF @o IS NULL OR @a=@b OR @a IS NULL THROW 50060,N'Demo için iki misafir ve uygun oda gerekiyor.',1;
DECLARE @sonuc TABLE(Sira int,Senaryo nvarchar(90),Beklenen int,Alinan int,Aciklama nvarchar(1000));
DECLARE @n int=1,@bek int,@ad nvarchar(90),@hata int,@msg nvarchar(1000);
WHILE @n<=5
BEGIN
 SELECT @bek=CASE @n WHEN 1 THEN 50050 WHEN 2 THEN 50050 WHEN 3 THEN 50001 ELSE 0 END,
 @ad=CASE @n WHEN 1 THEN N'İki farklı misafir aynı odayı seçiyor' WHEN 2 THEN N'Geçici seçim varken doğrudan satış' WHEN 3 THEN N'Çakışan iki kesin rezervasyon' WHEN 4 THEN N'Çıkış günü başka müşteri giriş yapabilir' ELSE N'Süresi geçmiş seçim satışı engellemez' END;
 SET @hata=0; SET @msg=N'İşlem kabul edildi ve test geri alındı.';
 BEGIN TRY
  BEGIN TRAN;
  IF @n IN (1,2,5)
   INSERT dbo.OdaSecim(OdaID,MisafirID,Giris,Cikis,KisiSayisi,BaslangicUTC)
   VALUES(@o,@a,@g,@c,1,DATEADD(minute,CASE WHEN @n=5 THEN -6 ELSE 0 END,SYSUTCDATETIME()));
  ELSE
   INSERT dbo.Rezervasyon(MisafirID,OdaID,Giris,Cikis,KisiSayisi) VALUES(@a,@o,@g,@c,1);
  IF @n=1
   INSERT dbo.OdaSecim(OdaID,MisafirID,Giris,Cikis,KisiSayisi) VALUES(@o,@b,@g,@c,1);
  ELSE
   INSERT dbo.Rezervasyon(MisafirID,OdaID,Giris,Cikis,KisiSayisi)
   VALUES(@b,@o,CASE WHEN @n=4 THEN @c ELSE DATEADD(day,1,@g) END,DATEADD(day,1,@c),1);
  ROLLBACK;
 END TRY
 BEGIN CATCH
  SELECT @hata=ERROR_NUMBER(),@msg=ERROR_MESSAGE();
  IF @@TRANCOUNT>0 ROLLBACK;
 END CATCH;
 INSERT @sonuc VALUES(@n,@ad,@bek,@hata,@msg);
 SET @n+=1;
END;
SELECT Sira,Senaryo,Beklenen,Alinan,CASE WHEN Beklenen=Alinan THEN 'PASS' ELSE 'FAIL' END Sonuc,Aciklama FROM @sonuc ORDER BY Sira;
GO
