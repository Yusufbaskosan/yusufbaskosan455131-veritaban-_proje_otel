Table poliklinik {
  poliklinik_id integer [primary key]
  poliklinik_ad varchar(100)
  bina_blok varchar(20)
}

Table doktor {
  doktor_id integer [primary key]
  ad varchar(50)
  soyad varchar(50)
  unvan varchar(50)
  poliklinik_ic integer
}

Table servis {
  servis_id integer [primary key]
  servis_adi varchar(100)
  kat_no integer
  poliklinik_ic integer
}

Table hemsire {
  hemsire_id integer [primary key]
  ad varchar(50)
  soyad varchar(50)
  telefon varchar(15)
  servis_id integer
}

Table hasta {
  hasta_id integer [primary key]
  tc_numarasi char(11)
  ad varchar(50)
  soyad varchar(50)
  dogum_tarihi date
  telefon varchar(15)
}

Table laboratuvar {
  laboratuvar_id integer [primary key]
  lab_adi varchar(100)
  oda_no varchar(20)
}

Table tahlil {
  tahlil_id integer [primary key]
  tahlil_adi varchar(50)
  aciklama text
  laboratuvar_ic integer
}

Table muayene_olunabilir {
  muayene_id integer [primary key]
  hasta_id integer
  poliklinik_ic integer
  sikayet text
  tarih timestamp
}

Table istersen_yaptir {
  islem_id integer [primary key]
  hasta_id integer
  doktor_id integer
  tahlil_id integer
  sonuc text
  talep_tarihi timestamp
}

// İlişkiler (Foreign Key Bağlantıları)
Ref: doktor.poliklinik_ic > poliklinik.poliklinik_id
Ref: servis.poliklinik_ic > poliklinik.poliklinik_id
Ref: hemsire.servis_id > servis.servis_id
Ref: muayene_olunabilir.hasta_id > hasta.hasta_id
Ref: muayene_olunabilir.poliklinik_ic > poliklinik.poliklinik_id
Ref: istersen_yaptir.hasta_id > hasta.hasta_id
Ref: istersen_yaptir.doktor_id > doktor.doktor_id
Ref: istersen_yaptir.tahlil_id > tahlil.tahlil_id
Ref: tahlil.laboratuvar_ic > laboratuvar.laboratuvar_id