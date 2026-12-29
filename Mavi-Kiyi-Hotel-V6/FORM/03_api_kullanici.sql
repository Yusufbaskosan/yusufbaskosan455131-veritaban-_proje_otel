-- SSMS'de yetkili hesapla, bir kez çalıştırın. Önce parolayı değiştirin ve .env ile eşleştirin.
USE master;
GO
IF SUSER_ID('otel_api') IS NULL
 CREATE LOGIN otel_api WITH PASSWORD='Degistir_Guclu_123!', CHECK_POLICY=ON;
GO
USE OtelDB;
GO
IF USER_ID('otel_api') IS NULL CREATE USER otel_api FOR LOGIN otel_api;
ALTER ROLE db_datareader ADD MEMBER otel_api;
ALTER ROLE db_datawriter ADD MEMBER otel_api;
GRANT EXECUTE TO otel_api;
GO
