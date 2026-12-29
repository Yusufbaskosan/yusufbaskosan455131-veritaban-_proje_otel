# Otel Rezervasyon ve Konaklama Yönetim Sistemi

**Node.js + Express.js + Microsoft SQL Server | Türkçe web arayüzü**

## Mavi Kıyı Hotel V6
Mevcut çalışan veritabanınız için GUNCELLEME.md dosyasına bakın. SQL tablolarını yeniden oluşturmayın. V3/V4/V5 için DataGrip üzerinde yalnızca database/09_GUNCELLE.sql dosyasını çalıştırın. Eski backend/.env ayarlarını yeni backend dizinine taşıyın. BASLAT.cmd çalıştırın.

## V6 oda seçimi ve sunum
- Odayı seçmek aynı tarihler için 5 dakikalık geçici seçim oluşturur. Ekran kapatılsa da SQL Server zamanı geçerlidir. Sayaç gösterilmez. **Beklemede bırak** ile sayfaya dönülür. **Devam et** ile ücret ödemeden rezervasyon kesinleşir. Seçim otomatik olarak paraya veya satışa dönüşmez.
- Misafir en çok üç etkin seçim tutabilir. Aynı seçimi tekrar yapmak süreyi uzatmaz. Fiyat onayda sabitlenir. Otelde çıkışta ödeme kaydı oluşturulur.
- Kategori yorumlarında hizmet ve temizlik 1–5 yıldızla değerlendirilir. Tamamlanmış konaklama başına bir değerlendirme alınır. Örnekler etiketlidir. Tanıtımlar hem üst görselde hem oda aralarında değişir. Duraklat düğmesi ikisini de durdurur.
- Backend içinde npm.cmd run rapor ile yerel performans ve çakışma sonuçlarını PDF'ye aktarın. npm.cmd run cakisma ile iki eşzamanlı isteği deneyin. Bu komutlar sadece demo içindir. TESLIM_KONTROL.md sunum sırasını açıklar.
- Yeni istekler: POST ve GET /api/secimler, POST /api/secimler/:id/onay, GET /api/kategoriler/puanlar, GET /api/kategoriler/:id/yorumlar, POST /api/yorumlar.

## Hızlı kurulum (Windows / VS Code / SSMS)

1. ZIP dosyasını bir klasöre çıkart. SQL Server 2016 SP1+ (2019/2022 önerilir), SSMS ve Node.js 20+ kurulu olmalı. SQL Server hizmeti çalışıyor olmalı.
2. SSMS ile sunucuya Windows Authentication üzerinden bağlan. **Yeni, boş OtelDB** için `database/TAM_KURULUM.sql` dosyasını aç → Execute. Ara sonuçta en az 24 oda, 60 misafir, 260 rezervasyon beklenir. SQL betiği mevcut aynı isimli tabloları silmez; ikinci kez çalıştırmayın. Zaten OtelDB varsa önce yedek alın veya ayrı ad kullanın (SQL ve .env birlikte değiştirilmelidir).
3. SQL Server Configuration Manager: SQL Server Network Configuration → Protocols → TCP/IP Enabled. Sabit port kullanacaksan IPAll altında TCP Dynamic Ports boş, TCP Port 1433 yap; SQL Server servisini yeniden başlat. Sunucu Properties → Security → SQL Server and Windows Authentication mode (Mixed Mode); gerekirse yeniden başlat. Yerel bilgisayar dışında port açmak gerekmez.
4. SSMS'de `database/03_api_kullanici.sql` dosyasını aç. İçindeki demo SQL parolasını kendi güçlü parolanla değiştirip çalıştır. Kullanıcı zaten varsa mevcut parolayı kullan veya yetkili hesapla ALTER LOGIN yap.
5. VS Code → File → Open Folder → ZIP'ten çıkan **otel-projesi** klasörünü aç. Terminal → New Terminal:

   ```powershell
   Set-Location backend
   Copy-Item .env.example .env
   npm.cmd install
   ```

   CMD kullanıyorsan `copy .env.example .env`; Linux/macOS'ta `cp .env.example .env`.

6. `backend/.env` dosyasını aç. SQL Server ayarlarını gir:
   - DB_SERVER=localhost, DB_PORT=1433
   - DB_DATABASE=OtelDB
   - DB_USER=otel_api, DB_PASSWORD=4. adımda belirlediğin SQL parolası
   - JWT_SECRET için rastgele 32+ karakter kullan: `node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"`
   - SQLEXPRESS için sabit port en kolay yöntemdir. Adlandırılmış örnek ile bağlanacaksan DB_INSTANCE=SQLEXPRESS ve SQL Server Browser hizmeti çalışmalı; DB_PORT kullanılmaz. DB_SERVER yalnızca makine adı olmalı.
7. Terminal hâlâ backend klasöründeyken:

   ```powershell
   npm.cmd run seed
   npm.cmd start
   ```

   İlk komut örnek hesapları oluşturur veya mevcut demo hesaplarını yeni isimlerle günceller (SQL'deki demo misafir/personel kayıtları gerekli). İkinci komut sunucuyu başlatır.
8. Tarayıcıda **http://127.0.0.1:3000** adresine git. Sağlık kontrolü: http://127.0.0.1:3000/api/health.

## Final yenilikleri
- Resepsiyon haftalık takvimi, mevcut veya yeni misafirle doğrudan rezervasyon, konaklama folyosu.
- RezervasyonGece ile onaylanan gecelik fiyat saklama; yanlış teklif ve çakışma transaction ile geri alınır.
- Yerel demo ve gerçek sistem sınırları için GUNCELLEME.md ve TESLIM_KONTROL.md.

## Demo hesapları (lokal eğitim ortamı)
| Rol | Kullanıcı adı | Şifre |
|---|---|---|
| Misafir | yusuf | yusuf123 |
| Resepsiyon | betül | betül123 |
| Yönetici | hakan | hakan123 |

Demo hesapları ve güvenilen yerel sertifika ayarı gerçek üretim ortamı için uygun değildir. .env, node_modules ve gerçek kimlik bilgileri GitHub'a yüklenmemelidir. Örnek veriler kurgu amaçlıdır.

## 5 dakikada sunum
1. Misafir olarak giriş → bugünden sonraki 3. gün ile 5. gün arası oda ara → rezervasyon yap → rezervasyon listende gör → iptal et.
2. Resepsiyon → bugünün onaylı rezervasyonundan check-in → oda durumu dolu.
3. Ek hizmet (kahvaltı 2 adet) ekle → hesabı görüntüle.
4. Check-out → kart/nakit ödeme → oda temizlikte → temizlik tamamlandı → boş.
5. Yönetici → oda tipi/oda/sezon/hizmet/personel listele, ekle/güncelle/sil; aylık rapor ve logları göster.
6. SSMS `database/04_test_senaryolari.sql`: çakışma, rollback, tetikleyici, sezon fiyatı. Bu betik başarılı checkout ile bir demo rezervasyonunu tamamlar. İlk kurulum gününde çalıştır.
7. SSMS `database/05_indeks_testi.sql`: Messages sekmesindeki gerçek logical reads, CPU ve elapsed ms değerlerini `docs/indeks_olcum.csv` dosyasına ve rapora aktar. 26.000+ satırlı temp tablo; verilerin aynı sonucu döndürdüğünü kontrol et.

## Postman
`tests/Otel.postman_collection.json` dosyasını Import ile yükle. Collection Runner'da sırayla çalıştır veya istekleri tek tek gönder. Girişler tokenları collection variables'a kaydeder. Yeni kurulum tarihinde checkout testi için bugünün uygun rezervasyonunu listeden seçer; başarılı checkout demo durumunu değiştirir. Önce Postman veya SQL testinden birini yap; ikincisi farklı uygun rezervasyon kullanmalı. Testler varsayılan 127.0.0.1:3000 adresini kullanır.

## GitHub teslimi
Önce GitHub'da boş bir repository oluştur. Proje kökünde:
```bash
git init
git add .
git commit -m "Otel rezervasyon sistemi"
git branch -M main
git remote add origin https://github.com/KULLANICI/DEPO.git
git push -u origin main
```
GitHub bağlantısını teslim formuna ekleyin. Kısa bir ekran kaydı ile 6 maddelik demo akışını gösterin, YouTube'a yükleyip bağlantıyı ekleyin. Video veya GitHub deposu burada oluşturulmadı.

## İçerik
- database: 17 tablo, 10 trigger, 11 prosedür, 3 view, fonksiyon, indeksler, örnek veri, SQL testleri
- backend: Entity → Repository → Service → Controller, JWT ve rol kontrolü, tuzlu scrypt şifre özeti
- frontend: HTML/CSS/JS, üç rol
- docs: rapor, ER diyagramı, ölçüm şablonu
- tests: Postman, birim ve SQL test senaryoları

## Sık hatalar
- Connection refused / ETIMEOUT: hizmet, TCP/IP, port ve server adını kontrol et.
- Login failed: Mixed Mode, kullanıcı/parola ve OtelDB erişimini kontrol et.
- Cannot find module: backend içinde npm.cmd install çalıştır.
- 'JWT_SECRET' hatası: .env dosya adını ve 32+ karakteri kontrol et.
- 409: çakışma, kapasite, geçersiz ödeme, FK nedeniyle bağlı kaydı silme gibi SQL kısıtları.
- Program çalışıyor ama oda yok: rezervasyon tarihleri ve oda kapasitesi önemli; 20 başlangıç demo odası kurulum günü iki gece rezerve; yeni odalar müsait.
- Öğretmen PDF'sinde Node.js sayılmamış; Node.js seçimini öğretmenle doğrula.

## Doğrulama durumu
Node.js sözdizimi ve 17 otomatik test (9 birim, 8 mock) bu çalışma ortamında başarılı. SQL Server ve bağımlılıklar burada çalıştırılamadığından gerçek MSSQL, REST, tarayıcı ve Postman entegrasyon testlerinin sonucu henüz ölçülmedi. SQL betik ve testleri yerel kurulumda çalıştırılmalıdır.
