# YKS 2027 Müfredat ve Öğrenme Veritabanı

Bu arşiv, YKS 2027 hazırlığında kullanılacak **makine tarafından işlenebilir** bir müfredat veri tabanıdır.
Bir yapay zekâ öğretmenin (AI tutor) öğrenciyi sıfırdan başlayarak TYT ve AYT'ye hazırlaması için
tasarlanmıştır: konu listesi, öğrenme hedefleri, ön koşul grafiği, sınav analizi ve ders çalışma rehberlerini
tek bir tutarlı yapıda sunar.

- **Sürüm:** 1.0
- **Toplam alt konu kaydı:** 305
- **Ders kategorisi:** 10 (TYT/AYT × Matematik, Geometri, Fizik, Kimya, Biyoloji)
- **Kodlama:** UTF-8 (BOM'suz)
- **Veri formatı:** JSON (makine okunur) + Markdown (insan okunur)

## 1. Klasör yapısı

```
YKS_2027_MUFREDAT/
├── README.md                      Bu dosya
├── MASTER_INDEX.json              Merkezi indeks (ders, konu, ID, dosya yolları)
├── MASTER_LEARNING_ORDER.json     Tüm dersleri kapsayan genel öğrenme sırası
├── SUBJECT_RELATIONS.json         Dersler/konular arası bağlantılar
├── TYT/
│   ├── Matematik/  topics.json, learning_objectives.json, prerequisites.json, exam_analysis.json, course_guide.md
│   ├── Geometri/   ...
│   ├── Fizik/      ...
│   ├── Kimya/      ...
│   └── Biyoloji/   ...
├── AYT/            (aynı beş ders, aynı beş dosya)
├── SOURCES/        official_sources.md, curriculum_references.md, exam_statistics.md
└── VALIDATION/     missing_topics.json, duplicate_topics.json, broken_dependencies.json, validation_report.md
```

## 2. Dosyaların görevleri

| Dosya | İçerik |
|---|---|
| `topics.json` | Dersin tüm konu kayıtları, `learning_order` sırasıyla. Aşağıdaki şemaya uyar. |
| `learning_objectives.json` | Konu ID'si anahtarlı hedef nesneleri: `kavramlar`, `beceriler`, `formuller_kurallar`, `konu_sonunda_yapabilmeli`. |
| `prerequisites.json` | Konu ID'si anahtarlı ön koşul nesneleri: `onceki_konular`, `sonraki_konular`, `diger_derslerle_iliskiler`, `neden_bu_sirada`. |
| `exam_analysis.json` | Konu ID'si anahtarlı sınav analizi: `osym_gecmis_sinavlarda_gorulme`, `soru_sikligi_verisi`, `sinav_onemi`, `diger_konularla_iliskisi`. |
| `course_guide.md` | Dersin kapsamı, önerilen sıra, sık hatalar, TYT/AYT farkı, toplam süre. |
| `MASTER_INDEX.json` | 10 dersin tamamı, her konunun ID'si, ana konusu, alt konusu, sırası ve hangi dosyada olduğu. |
| `MASTER_LEARNING_ORDER.json` | Dersler arası ön koşulları gözeten tek global sıra; `temel`/`orta`/`ileri` fazları. |
| `SUBJECT_RELATIONS.json` | Konu düzeyinde dersler arası kenarlar (`from_id`, `to_id`, `relation_type`, `aciklama`) ve ders düzeyi özet. |
| `SOURCES/*` | Resmî kaynak listesi, ders bazlı müfredat referansları, sınav istatistikleri politikası. |
| `VALIDATION/*` | Gerçek doğrulama çıktıları: eksik konu, tekrar, kırık bağımlılık ve genel rapor. |

## 3. JSON şeması

### 3.1 `topics.json` kaydı

Her kayıt **tam olarak** şu alanları içerir:

| Alan | Tip | Açıklama |
|---|---|---|
| `id` | string | Benzersiz kimlik. Şema: `TYT-MAT-001`, `AYT-FIZ-014`. |
| `course` | string | Ders adı: `Matematik`, `Geometri`, `Fizik`, `Kimya`, `Biyoloji`. |
| `exam_type` | string | `TYT` veya `AYT`. |
| `category` | string | Ana konu (ünite) adı. `topic` ile aynı değeri taşır. |
| `topic` | string | Ana konu adı; alt konuları gruplar. |
| `subtopic` | string | Alt konu (yaprak düğüm); öğrenme birimi. |
| `learning_order` | integer | Ders içi sıra; 1'den başlar, ardışıktır. |
| `prerequisites` | string[] | Önce öğrenilmesi gereken konu ID'leri. |
| `next_topics` | string[] | Bu konuya bağlı sonraki konu ID'leri. |
| `learning_objectives` | string[] | Konu sonunda kazanılması gereken davranışlar. |
| `required_skills` | string[] | Gerekli beceriler. |
| `formulas` | string[] | Bilinmesi gereken formül/kurallar (sözel konularda boş olabilir). |
| `importance` | enum | `cok_yuksek` \| `yuksek` \| `orta` \| `dusuk`. |
| `estimated_difficulty` | enum | `kolay` \| `orta` \| `zor` \| `cok_zor`. |
| `estimated_learning_time` | string | Örnek: `"4 saat"`. |
| `completion_criteria` | string[] | Konunun tamamlanmış sayılması için ölçütler. |
| `sources` | string[] | `SOURCES/` içinde belgelenen kaynak anahtarları. |

**Enum tanımları**

- `importance`: `cok_yuksek` = doğrudan ve sık sorulan, sonraki konulara temel; `yuksek` = doğrudan soru gelebilir;
  `orta` = destekleyici; `dusuk` = yardımcı bilgi.
- `estimated_difficulty`: `kolay` = tek adım; `orta` = iki-üç adım; `zor` = çok adımlı/soyut; `cok_zor` = üst düzey sentez.

### 3.2 `learning_objectives.json`

```json
{
  "TYT-MAT-001": {
    "kavramlar": ["doğal sayılar", "tam sayılar"],
    "beceriler": ["sayı kümelerini ayırma"],
    "formuller_kurallar": ["N ⊂ Z ⊂ Q ⊂ R"],
    "konu_sonunda_yapabilmeli": ["verilen sayının kümesini belirler"]
  }
}
```

### 3.3 `prerequisites.json`

```json
{
  "TYT-MAT-002": {
    "onceki_konular": ["TYT-MAT-001"],
    "sonraki_konular": ["TYT-MAT-003"],
    "diger_derslerle_iliskiler": ["Fizik (TYT): Sabit hızlı hareket"],
    "neden_bu_sirada": "..."
  }
}
```

### 3.4 `exam_analysis.json`

```json
{
  "TYT-MAT-002": {
    "osym_gecmis_sinavlarda_gorulme": "nitel açıklama",
    "soru_sikligi_verisi": {"durum": "dogrulanmadi", "not": "..."},
    "sinav_onemi": "nitel açıklama",
    "diger_konularla_iliskisi": "..."
  }
}
```

> **Önemli:** `soru_sikligi_verisi` alanı bu arşivde **kasıtlı olarak** sayısal veri içermez.
> Doğrulanmamış soru sayısı/yüzdesi üretilmemiştir.

### 3.5 `MASTER_LEARNING_ORDER.json`

```json
{
  "total": 305,
  "phase_thresholds": {"temel_son_kayit": 101, "orta_son_kayit": 203},
  "entries": [
    {"global_order": 1, "id": "TYT-MAT-001", "phase": "temel", "rationale": "..."}
  ]
}
```

`phase` değerleri `temel`, `orta`, `ileri` olup genel sıranın ilk, orta ve son üçte birine göre atanır.
Sıra, ön koşul grafiğinin geçerli bir topolojik sırasıdır; ayrıca her AYT dersinin ilk konusu,
aynı dersin TYT konularının tamamını ön koşul olarak alır.

### 3.6 `SUBJECT_RELATIONS.json`

```json
{
  "subjects_level": [{"from_subject": "Matematik", "to_subject": "Fizik", "aciklama": "..."}],
  "edge_count": 45,
  "edges": [
    {"from_id": "TYT-MAT-012", "to_id": "TYT-FIZ-013", "relation_type": "arac_gerekli", "aciklama": "..."}
  ]
}
```

`relation_type` değerleri: `on_kosul`, `arac_gerekli`, `kavramsal_destek`, `ortak_kavram`.

## 4. ID şeması

`{EXAM}-{DERS}-{SIRA}`

- `EXAM`: `TYT` veya `AYT`
- `DERS`: `MAT`, `GEO`, `FIZ`, `KIM`, `BIY`
- `SIRA`: 3 haneli, ders içinde 001'den başlayan ardışık numara

Örnek: `TYT-MAT-001`, `AYT-GEO-024`, `TYT-BIY-027`.

## 5. Bir AI tutor bu arşivi nasıl kullanmalı?

### 5.1 Öğrenci modeli kurma
1. Öğrencinin hedefini al (TYT/AYT, hedef sıralama, günlük süre).
2. `MASTER_INDEX.json` ile dersleri ve konu sayılarını yükle.
3. Her konu için `importance` ve `estimated_difficulty` alanlarını kullanarak öncelik skoru üret:
   `skor = importance_ağırlığı × (1 / difficulty_ağırlığı)`.
4. Öğrencinin mevcut seviyesini `prerequisites` zinciri üzerinden test et: bir konuya başlamadan
   `prerequisites` listesindeki tüm ID'ler "tamamlandı" olmalı.

### 5.2 Günlük plan üretme
1. `MASTER_LEARNING_ORDER.json` sırasını takip et; `phase = temel` olanlardan başla.
2. Aynı gün içinde en fazla 2 farklı dersin konusunu karıştır (blok çalışma).
3. Bir konuyu `estimated_learning_time` süresine göre 1–3 oturuma böl.
4. Oturum sonunda `completion_criteria` maddelerini tek tek sorgula; hepsi karşılanmadan
   `next_topics` içindeki konuya geçme.

### 5.3 Soru üretme ve değerlendirme
1. `learning_objectives.json` → `kavramlar` ve `formuller_kurallar` alanlarından soru üret.
2. `exam_analysis.json` → `sinav_onemi` alanına göre soru zorluğunu ayarla.
3. `soru_sikligi_verisi` alanı `dogrulanmadi` ise **sınavda çıkma olasılığı hakkında sayısal iddia kurma**;
   yalnızca nitel ifade kullan.
4. Yanlış cevaplarda ilgili `prerequisites` ID'lerine geri dön ve eksik ön koşulu tamamlat.

### 5.4 İlerleme takibi
- Her konu için `{id, durum: baslanmadi|calisiliyor|tamamlandi, dogru_orani, tarih}` kaydı tut.
- `MASTER_LEARNING_ORDER.json` üzerinde ilerleme yüzdesi = tamamlanan / toplam.
- Faz geçişinde (`temel` → `orta`) tüm `temel` konuların `completion_criteria` maddelerini yeniden test et.

## 6. Veri kalitesi ve sınırlar

- Konu kapsamı MEB öğretim programları ve ÖSYM sınav kapsamına dayanır; ancak **yıl bazlı resmî
  konu dağılımı değişiklikleri** için ilgili yılın ÖSYM kılavuzu esas alınmalıdır.
- **Soru sıklığı istatistikleri üretilmemiştir.** Tüm ilgili alanlar `dogrulanmadi` olarak işaretlidir.
- `estimated_learning_time`, `importance` ve `estimated_difficulty` **pedagojik tahminlerdir**, resmî veri değildir.
- Doğrulama sonuçları `VALIDATION/validation_report.md` içinde gerçek sayılarla raporlanmıştır.

## 7. Doğrulama

Arşiv üretiminden sonra şu kontroller programatik olarak çalıştırılmıştır: ID benzersizliği,
konu/alt konu tekrarı, tüm bağlantı hedeflerinin varlığı, döngüsüzlük (gerçek topolojik sıralama),
JSON ayrıştırma, klasör/dosya bütünlüğü, kaynak anahtarı tutarlılığı, UTF-8 kodlaması ve kapsam sayımı.
Sonuçlar `VALIDATION/validation_report.md` dosyasındadır.
