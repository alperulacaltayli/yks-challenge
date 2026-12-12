# Doğrulama Raporu

Bu rapor, `YKS_2027_MUFREDAT` arşivi üzerinde çalıştırılan bağımsız doğrulayıcının gerçek çıktısıdır. Sayılar arşivden yeniden okunarak üretilmiştir.

**Genel sonuç: BAŞARILI** (12 PASS / 0 FAIL)

## 1. Kontrol tablosu

| # | Kontrol | Sonuç | Ayrıntı |
|---|---|---|---|
| 8 | 8. UTF-8 kodlaması (BOM'suz) | **PASS** | 61 dosya tarandı, 0 hata |
| 6 | 6. Klasör ve dosya bütünlüğü | **PASS** | 10 ders klasörü × 5 dosya + 11 kök dosya kontrol edildi; eksik: 0 |
| 5 | 5. JSON dosyaları geçerli | **PASS** | 46 JSON dosyası ayrıştırıldı, hata: 0 |
| 0 | 0. Şema alanları ve enum'lar | **PASS** | 305 kayıt, 17 alan; hata: 0 |
| 1 | 1. ID benzersizliği | **PASS** | 305 kayıt, 305 benzersiz ID, tekrar: 0 |
| 2 | 2. Konu/alt konu tekrarı yok | **PASS** | 305 benzersiz (ders, ana konu, alt konu) üçlüsü; tekrar: 0 |
| 3 | 3. Tüm bağlantı ve kaynak ID'leri mevcut | **PASS** | ön koşul/sonraki bağ: 632, kullanılan kaynak anahtarı: 12, kırık: 0 |
| 7 | 7. Kaynak anahtarları SOURCES içinde | **PASS** | 12 anahtar kullanıldı, 17 anahtar belgelendi, eksik: 0 |
| 7b | 7b. Çapraz ders kenarları geçerli | **PASS** | 44 kenar, hatalı: 0 |
| 4a | 4a. Çevrim yok (topolojik sıralama) | **PASS** | 305 düğüm, 360 kenar, sıralanan: 305, çevrim: YOK |
| 4b | 4b. MASTER_LEARNING_ORDER geçerli topolojik sıra | **PASS** | 360 kenarın tamamı sıraya uyuyor |
| 9 | 9. Kapsam sayımı hedef aralıklarda | **PASS** | 10 dersin tamamı hedef aralıkta |

## 2. Konu sayıları

| Sınav | Ders | Konu sayısı | Hedef | Ana konu | Durum |
|---|---|---|---|---|---|
| TYT | Matematik | 44 | 40-48 | 13 | uygun |
| TYT | Geometri | 22 | 20-24 | 7 | uygun |
| TYT | Fizik | 32 | 26-32 | 12 | uygun |
| TYT | Kimya | 26 | 24-28 | 8 | uygun |
| TYT | Biyoloji | 27 | 24-30 | 8 | uygun |
| AYT | Matematik | 35 | 30-38 | 11 | uygun |
| AYT | Geometri | 24 | 22-26 | 8 | uygun |
| AYT | Fizik | 32 | 28-34 | 11 | uygun |
| AYT | Kimya | 29 | 26-32 | 8 | uygun |
| AYT | Biyoloji | 34 | 28-34 | 13 | uygun |

- **Toplam kayıt:** 305
- **TYT kayıt:** 151 · **AYT kayıt:** 154
- **Ana konu (ünite) toplamı:** 99

### Ana konu dağılımı

- **TYT Matematik:** Temel Kavramlar (5), Üslü ve Köklü Sayılar (4), Çarpanlara Ayırma ve Özdeşlikler (3), Birinci Dereceden Denklemler (3), Basit Eşitsizlikler (2), Oran-Orantı (2), Problemler (8), Kümeler (3), Fonksiyonlar (3), Polinomlar (2), İkinci Dereceden Denklemler (3), Permütasyon-Kombinasyon-Olasılık (4), Veri ve İstatistik (2)
- **TYT Geometri:** Temel Geometrik Kavramlar (3), Üçgenler (5), Çokgenler ve Dörtgenler (3), Çember ve Daire (3), Katı Cisimler (3), Analitik Geometri (3), Dönüşümler (2)
- **TYT Fizik:** Fizik Bilimine Giriş (2), Madde ve Özellikleri (3), Basınç ve Kaldırma Kuvveti (3), Isı ve Sıcaklık (4), Hareket (3), Kuvvet ve Newton Yasaları (3), İş, Güç ve Enerji (3), İtme ve Momentum (2), Elektrostatik ve Elektrik (3), Manyetizma (1), Dalgalar (3), Optik (2)
- **TYT Kimya:** Kimya Bilimi (3), Atom ve Periyodik Sistem (4), Kimyasal Türler Arası Etkileşimler (4), Maddenin Halleri (3), Kimyanın Temel Kanunları ve Hesaplamalar (5), Karışımlar (3), Asit, Baz ve Tuz (3), Kimya Her Yerde (1)
- **TYT Biyoloji:** Canlıların Ortak Özellikleri (2), Temel Bileşikler (5), Hücre (4), Hücre Bölünmeleri (3), Kalıtım (4), Ekosistem Ekolojisi (4), Güncel Çevre Sorunları (1), Canlıların Sınıflandırılması (4)
- **AYT Matematik:** Fonksiyonlar (4), Polinomlar (3), İkinci Derece Denklem ve Eşitsizlikler (3), Trigonometri (4), Logaritma (2), Diziler (3), Toplam-Çarpım Sembolleri (2), Limit ve Süreklilik (3), Türev (5), İntegral (4), Olasılık ve İstatistik (2)
- **AYT Geometri:** Çember ve Daire (İleri) (4), Katı Cisimler (İleri) (3), Analitik Geometri (7), Vektörler (2), Uzay Geometri (3), Dönüşümler (İleri) (2), Üçgende İleri Bağıntılar (2), Çokgenler (İleri) (1)
- **AYT Fizik:** Vektörler (2), Kuvvet ve Hareket (4), Enerji ve Momentum (3), Basit Harmonik Hareket (2), Dönme Hareketi (3), Elektrostatik (3), Elektrik Akımı ve Devreler (2), Manyetizma (3), Dalgalar (İleri) (2), Optik (İleri) (4), Modern Fizik (4)
- **AYT Kimya:** Modern Atom Teorisi (4), Gazlar (4), Sıvı Çözeltiler ve Çözünürlük (3), Kimyasal Tepkimelerde Enerji (3), Kimyasal Tepkimelerde Hız (3), Kimyasal Denge (4), Elektrokimya (2), Organik Kimyaya Giriş (6)
- **AYT Biyoloji:** Sinir Sistemi (3), Endokrin Sistem (3), Duyu Organları (3), Destek ve Hareket Sistemi (2), Sindirim Sistemi (2), Dolaşım ve Bağışıklık (4), Solunum Sistemi (2), Boşaltım Sistemi (2), Üreme ve Gelişme (3), Komünite ve Popülasyon Ekolojisi (2), Nükleik Asitler ve Protein Sentezi (3), Genetik Mühendisliği ve Biyoteknoloji (2), Bitki Biyolojisi (3)

## 3. Grafik büyüklükleri

- Düğüm (konu) sayısı: **305**
- Ders içi ön koşul kenarı: **316**
- Çapraz ders kenarı: **44**
- Toplam kenar (tekilleştirilmiş): **360**
- Çevrim kontrolü: **ÇEVRİM YOK** (Kahn topolojik sıralaması 305/305 düğümü sıraladı)
- MASTER_LEARNING_ORDER: **305** girdi, faz dağılımı: temel 102 / orta 102 / ileri 101

## 4. Dosya ve boyut

- Toplam dosya: **61**
- JSON dosyası: **46**
- Markdown dosyası: **15**
- Toplam boyut: **1049.3 KB** (1074450 bayt)

## 5. Doğrulanmayan içerik

- Konu başına soru sayısı/frekansı: **doğrulanmadı** (tüm `soru_sikligi_verisi` alanları `dogrulanmadi` olarak işaretli).
- `estimated_learning_time`, `importance`, `estimated_difficulty`: pedagojik tahmin, resmî veri değil.
- Yıl bazlı ÖSYM konu dağılımı değişiklikleri bu arşivde iddia edilmemiştir.

## 6. Sonuç

Tüm kontroller geçti. Arşiv, bir AI tutor tarafından müfredat bilgi tabanı olarak kullanılmaya hazırdır.
