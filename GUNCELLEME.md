# Mavi Kıyı Hotel V6 • Var olan OtelDB ile çalıştırma

Bu adımlar V3, V4 veya V5 kurulu, 24 oda, 60 misafir ve 260 rezervasyonlu demo içindir. Yeni kurulum için README.md'yi kullanın.

1. VS Code'da eski sunucu açıksa terminale tıklayın, Ctrl+C yapın. Onay isterse Y ve Enter. Eski klasörü ve OtelDB'yi yedekleyin.
2. ZIP'i **yeni, ayrı bir klasöre** ayıklayın. Eski çalışan projenizin backend klasöründeki **.env** dosyasını yeni otel-projesi/backend içine kopyalayın. Parolaları değiştirmeyin. İnternetsiz kurulum için eskideki node_modules klasörünü de yeni backend içine kopyalayabilirsiniz. SQL Server (SQLEXPRESS) ve SQL Server Browser açık kalmalı.
3. DataGrip'te çalışan master@localhost bağlantısında **SQL Scripts → Run SQL Script** ile yeni **otel-projesi/database/09_GUNCELLE.sql** dosyasının tamamını tek sefer çalıştırın. Bağlantı localhost\SQLEXPRESS, Windows credentials. Dosya OtelDB'ye kendi geçer. Hata varsa ilerlemeyin. Son sonuçta özel ek tablolarınız yoksa 17 tablo, 10 tetikleyici, 11 prosedür ve 3 görünüm beklenir. Ara sonuç önceki sürümün sayılarıdır.
4. Eski veritabanında TAM_KURULUM.sql, 01, 02, 03 veya 08 çalıştırmayın. FORM klasörü teslim içindir.
5. Yeni **otel-projesi** klasörünü VS Code ile açıp Terminal → Yeni Terminal seçin. Her satırdan sonra Enter'a basın.

```powershell
Set-Location .\backend
npm.cmd install
npm.cmd run seed
npm.cmd run rapor
npm.cmd start
```

Zaten backend içindeyseniz ilk satırı, node_modules klasörünü taşıdıysanız install satırını atlayın. Seed yalnızca demo hesaplarının parolalarını belirtilen değerlere getirir. Rapor komutu uygulamanın başlaması için zorunlu değildir. Otomatik seçenek olarak aynı işlemler için **BASLAT.cmd** dosyasını çift tıklayabilirsiniz. İki yöntemi aynı anda kullanmayın.

6. Terminali açık tutun. http://localhost:3000 adresini açıp Ctrl+F5 yapın. Misafir yusuf / yusuf123, resepsiyon betül / betül123, yönetici hakan / hakan123. Eski oturum varsa çıkış yapıp tekrar girin.
7. Sunumda yeni bir terminal açıp backend klasöründe `npm.cmd run cakisma` çalıştırın. Ayrıntılar TESLIM_KONTROL.md içinde.

## Sorun olursa

- SQL hatasında ilk kırmızı satırı inceleyin. Invalid object name OdaSecim görürseniz doğru SQL örneğinde 09 dosyasının tamamının çalıştığını kontrol edin.
- Bağlantıyı http://localhost:3000/api/health üzerinden kontrol edin. db değeri OtelDB olmalı. Eski çalışan .env dosyanızdaki DB_SERVER=localhost ve DB_INSTANCE=SQLEXPRESS ayarlarını koruyun.
- EADDRINUSE alırsanız önce eski sunucuyu kapatın. API parolası veya JWT anahtarı içeren .env dosyasını göndermeyin.
- npm.cmd run rapor, 05 ve 10 dosyalarını okuyup demo veritabanında deney yapar. Deneme kayıtları geri alınır, kimlik numaralarında atlamalar olabilir. PDF açıkken yazma hatası olursa kapatıp tekrar deneyin.
