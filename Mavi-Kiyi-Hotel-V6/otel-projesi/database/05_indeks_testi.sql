-- SSMS Messages sekmesindeki logical reads ve CPU/elapsed ms sonuçlarını rapora yazın.
-- Gerçek tabloya dokunmaz, aynı verinin en az 26.000 kopya satırlık temp benchmark'ı.
USE OtelDB;
GO
IF OBJECT_ID('tempdb..#RezTest') IS NOT NULL DROP TABLE #RezTest;
SELECT r.OdaID,DATEADD(day,n.n*40,r.Giris) Giris,DATEADD(day,n.n*40,r.Cikis) Cikis,r.Durum
INTO #RezTest FROM Rezervasyon r CROSS JOIN
(SELECT TOP (100) ROW_NUMBER() OVER(ORDER BY (SELECT NULL))-1 n FROM sys.all_objects) n;
DECLARE @bas date=CAST(GETDATE() AS date),@son date=DATEADD(day,10,CAST(GETDATE() AS date));
PRINT 'INDEKSSIZ';
SET STATISTICS IO ON; SET STATISTICS TIME ON;
SELECT COUNT(*) AS Sonuc FROM #RezTest WHERE OdaID=7 AND Giris<@son AND Cikis>@bas AND Durum<>'iptal' OPTION(RECOMPILE);
SET STATISTICS IO OFF; SET STATISTICS TIME OFF;
CREATE INDEX IX_Test_OdaTarih ON #RezTest(OdaID,Giris,Cikis) INCLUDE(Durum);
PRINT 'INDEKSLI';
SET STATISTICS IO ON; SET STATISTICS TIME ON;
SELECT COUNT(*) AS Sonuc FROM #RezTest WITH(INDEX(IX_Test_OdaTarih)) WHERE OdaID=7 AND Giris<@son AND Cikis>@bas AND Durum<>'iptal' OPTION(RECOMPILE);
SET STATISTICS IO OFF; SET STATISTICS TIME OFF;
DROP TABLE #RezTest;
GO
-- İkinci deney: süreleri SQL sonuç tablosu olarak görmek için 30 tekrarlı test.
SET NOCOUNT ON;
IF OBJECT_ID('tempdb..#RezOlcum') IS NOT NULL DROP TABLE #RezOlcum;
SELECT r.OdaID,DATEADD(day,n.n*40,r.Giris) Giris,DATEADD(day,n.n*40,r.Cikis) Cikis,r.Durum
INTO #RezOlcum FROM Rezervasyon r CROSS JOIN
(SELECT TOP (100) ROW_NUMBER() OVER(ORDER BY (SELECT NULL))-1 n FROM sys.all_objects) n;
DECLARE @bas date=CAST(GETDATE() AS date),@son date=DATEADD(day,10,CAST(GETDATE() AS date)),@i int=0,@a bigint,@b bigint,@cnt1 int,@cnt2 int,@start datetime2,@satir int;
SELECT @satir=COUNT(*) FROM #RezOlcum;
SELECT @cnt1=COUNT(*) FROM #RezOlcum WHERE OdaID=7 AND Giris<@son AND Cikis>@bas AND Durum<>'iptal';
SET @start=SYSDATETIME();
WHILE @i<30 BEGIN
 SELECT @cnt1=COUNT(*) FROM #RezOlcum WHERE OdaID=7 AND Giris<@son AND Cikis>@bas AND Durum<>'iptal';
 SET @i+=1;
END;
SET @a=DATEDIFF_BIG(microsecond,@start,SYSDATETIME());
CREATE INDEX IX_Olcum_OdaTarih ON #RezOlcum(OdaID,Giris,Cikis) INCLUDE(Durum);
SELECT @cnt2=COUNT(*) FROM #RezOlcum WITH(INDEX(IX_Olcum_OdaTarih)) WHERE OdaID=7 AND Giris<@son AND Cikis>@bas AND Durum<>'iptal';
SET @i=0; SET @start=SYSDATETIME();
WHILE @i<30 BEGIN
 SELECT @cnt2=COUNT(*) FROM #RezOlcum WITH(INDEX(IX_Olcum_OdaTarih)) WHERE OdaID=7 AND Giris<@son AND Cikis>@bas AND Durum<>'iptal';
 SET @i+=1;
END;
SET @b=DATEDIFF_BIG(microsecond,@start,SYSDATETIME());
SELECT N'İndekssiz' Durum,@satir Satir,@cnt1 Eslesen,30 Tekrar,CAST(@a/30000.0 AS decimal(14,4)) Ortalama_ms
UNION ALL
SELECT N'İndeksli',@satir,@cnt2,30,CAST(@b/30000.0 AS decimal(14,4));
DROP TABLE #RezOlcum;
GO
