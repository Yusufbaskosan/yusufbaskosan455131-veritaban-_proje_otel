# V6 • Ders sunumu ve form

**Yusuf Başkoşan 455131 · Habip Kotan 455091**

## Sunum için kısa akış

1. Normal pencerede yusuf, gizli pencerede betül ile giriş yapın. Her ikisinde de üç gün sonrası giriş, beş gün sonrası çıkış ve iki misafir seçin. Önce resepsiyonda uygun odaları listeleyin ve farklı bir konuk adına bir odayı seçin. Henüz onaylamayın.
2. Yusuf ile aynı odada **Odayı seç** ve **Beklemede bırak** düğmelerini kullanın. Sayfayı yenileyin. Geri sayım gösterilmeden bekleyen seçim kartı geri gelir. Resepsiyonda önceden açılan listeden aynı odayı kesinleştirmeyi deneyin. Çakışma uyarısını gösterin. Takvimi yenileyince tarihlerde **Bekliyor** görünür. Yeni arama o odayı listelemez.
3. Yusuf ile **Devam et → Rezerve et · Otelde öde** seçin. Bilet numarasını gösterin. Bekleme bitmeden onaylanan rezervasyon beşinci dakikada silinmez. Ayrıca başka bir seçim yapıp onaylamazsanız ilk seçim anından beş dakika sonra yeniden aramada oda görünür. Açık ekrandaki liste 12 saniyede bir yenilenir. Kişi aynı anda en çok üç seçim bekletebilir.
4. **Rezervasyonlarım** içinde çıkışı yapılmış kayıttan **Yorum yaz** seçin. Hizmet ve temizliğe farklı puan verip yayımlayın. Aynı kategorinin oda kartında ortalamaları ve yorumları açın. Örnek yorumlar etiketlidir.
5. İkinci terminalde backend klasöründeyken **npm.cmd run cakisma** çalıştırın. İki demo misafiri 150 gün sonrası aynı oda için eşzamanlı istek yollar. Bir seçim ve bir 50050 beklenir. Kazanan geçici seçim beş dakika sonra otomatik biter. Testi yalnızca yerel demo üzerinde kullanın.
6. DataGrip'te **10_CAKISMA_DEMO.sql** dosyasını çalıştırın. Beş satırın her birinde beklenen ve alınan hata numarasını karşılaştırın. 3. satırdaki 50001, hocanın istediği iki kesin rezervasyon çakışmasıdır. 4. satırda birinin çıkış günü başkası giriş yapabilir. 5. satır altı dakika önce başlatılmış seçimle süre sonunu simüle eder. Bunlar sıralı SQL testleridir. Her deneme geri alınır.
7. **04_test_senaryolari.sql** dosyasını kurulum gününde, müsait bir bugünkü onaylı demo rezervasyonu varken çalıştırın. İlk girişte dolu durumunu, yanlış ödeme sonrası açık konaklama ve sıfır ödeme kaydını, doğru ödeme sonrası temizlikte durumunu, IslemLog kayıtlarını ve temizlik sonrası boş durumunu gösterin. Başarılı çıkış demo verisini değiştirir. Uygun rezervasyon kalmadıysa resepsiyonda boş odaya bugün girişli rezervasyon açın.
8. Hakan ile aylık grafikleri ve logları gösterin. Postman'de 58 isteği sırayla çalıştırın. Oturum açma tokenları koleksiyon değişkenlerine aktarılır. Test yeni örnek kayıtlar oluşturur ve konaklama kapatır. Başarısız istekleri ayrıca inceleyin. Çakışma ve yetki ihlali isteklerinde 409 ve 403 beklenir.

## Form

- **Rapor** için backend içinde `npm.cmd run rapor` çalıştırın. Komut 05'in 30 tekrarlı ölçümünü ve 10'un beş denemesini kullanır. Üretilen **docs/Proje-Raporu-Olcumlu.pdf** dosyasının 7 ve 9. sayfalarını kontrol edip bu tek PDF'yi yükleyin. docs/yerel-sonuc.json ayrıntılı çıktıdır. FORM/Proje-Raporu.pdf ölçümsüz şablondur.
- **SQL** için FORM içindeki beş .sql dosyasını yükleyin. 09 yalnızca mevcut projeyi günceller, yeni kurulumun tamamı TAM_KURULUM.sql içindedir.
- **Postman/Swagger** için FORM/Otel.postman_collection.json dosyasını yükleyin.
- **Görev dağılımına** iki öğrencinin fiilen yaptığı işleri ayrı ayrı yazın. Raporda ChatGPT desteği açıkça belirtilmiştir.
- **Repo** için güncel dosyaları ve ölçülmüş PDF'yi ekleyin. .env, gerçek müşteri verisi ve node_modules yüklemeyin. hknaydin erişimini doğrulamadan onay kutusunu işaretlemeyin.
- **Video** için yukarıdaki akışı kendi ekranınızda kaydedip YouTube bağlantısını forma girin.
- Yönergede Flask, Spring Boot veya .NET yazıyor. Proje Node.js ve Express ile istendiği için bu tercihi hocayla teyit edin.
