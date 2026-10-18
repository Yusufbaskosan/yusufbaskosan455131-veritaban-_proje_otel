# Hastane Otomasyonu Projesi

Veritabanı ödevinin kodları ve şeması burada. 

## Neler Var İçeride?
* **er_semasi.png**: Şemanın görseli.
* **SQL/01_create_tables.sql**: Tablo kurma kodları.

## Kurallar
1. **Doktor - Poliklinik (N:M):** Doktor birden fazla poliklinikte çalışabiliyor, poliklinikte de birden çok doktor olabiliyor. Araya ara tablo attık.
2. **Hasta - Poliklinik (N:M):** Hastalar polikliniklerde muayene oluyor, onu da muayene tablosuyla çözdük.
3. **Hasta - Tahlil - Doktor (N:M):** Doktor istiyor, hasta yaptırıyor. Tahlil tablosunda buluşuyorlar.
4. **Tahlil - Laboratuvar (1:N):** Tahliller labda yapılıyor.
5. **Hemşire - Servis (1:N):** Hemşire tek bir servise bakıyor.
6. **Servis - Poliklinik (1:N):** Servisler polikliniklere bağlı.

## Çalıştırma
