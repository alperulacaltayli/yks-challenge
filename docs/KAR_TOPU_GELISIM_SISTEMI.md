# YKS Challenge — Kar Topu Etkili Öğrenme ve Gelişim Sistemi

> Durum: Ürün ve teknik tasarım önerisi  
> Tarih: 14 Aralık 2026  
> Hedef depo: `alperulacaltayli/yks-challenge`  
> Bu belge bir uygulama şartnamesi ve yol haritasıdır. Henüz kod veya veritabanı değişikliği yapıldığı anlamına gelmez.

## 1. Amaç ve ürün ilkesi

YKS Challenge yalnızca puan toplayan bir yarışma sitesi olmamalıdır. Hedef; öğrencinin bireysel öğrenmesini, kalıcı bilgi edinmesini, akran desteğini ve takım gelişimini birbirini besleyen bir döngüye dönüştürmektir.

**Kar topu etkisi:** Bir öğrencinin öğrenmesi başka öğrencilerin öğrenmesini kolaylaştırır; grubun gelişmesi de her öğrencinin yeni öğrenme fırsatlarını, motivasyonunu ve çalışma sürekliliğini artırır.

Sistemin üç temel işlevi:
1. **Öğrenme platformu:** Konu öğrenimi, aktif hatırlama, değerlendirme ve aralıklı tekrar.
2. **Sosyal gelişim platformu:** Akran desteği, çalışma ortaklığı, bilgi paylaşımı ve ekip çalışması.
3. **Rekabet platformu:** Kişisel gelişim, öğrenme kalıcılığı ve takım başarısını görünür kılan adil rekabet.

Temel ürün ilkesi: Oyunlaştırma öğrenmenin yerine geçmemeli; öğrenmeyi desteklemelidir. Puan, rozet ve seri gibi mekanizmalar doğrulanabilir öğrenme davranışlarına bağlanmalıdır.

## 2. Mevcut ürünün başlangıç noktası

İlk incelemede görülen mevcut yapı:
- GitHub Pages üzerinde statik HTML, CSS ve JavaScript istemcisi.
- Supabase üzerinde kullanıcı/profil, PostgreSQL verileri, oda/üyelik, raporlar, konu ilerlemesi ve RPC işlemleri.
- Oda koduyla katılım ve oda içi katılımcı görünümü.
- TYT/AYT konu programı (inceleme sırasında 305 konu olarak görüldü).
- Konu tamamlama ve çalışma raporu akışı.
- Test/PDF arşivi ve test puanı yaklaşımı.
- Supabase Realtime ile canlı güncellemeler.
- Sıralama, grup istatistikleri ve rapor geçmişi.

Bu mevcut işlevler korunmalı; yeni motorlar bunların üzerine aşamalı olarak eklenmelidir. Geliştirme öncesinde güncel `main` dalı, SQL şeması, RLS politikaları, RPC fonksiyonları ve istemci kodu tekrar doğrulanmalıdır. Bu belge belirli bir dosyanın veya fonksiyonun güncel içeriğinin garantisi değildir.

### Mevcut tasarımda ele alınması gereken sınırlamalar

- Rapor gönderimi ile gerçek öğrenme başarısı birbirinden ayrılmalı.
- Kullanıcının girdiği çalışma süresi tek başına başarı kanıtı sayılmamalı.
- Test tamamlama ve puanlama, sunucuda doğrulanabilir değerlendirme kayıtlarına dayanmalı.
- Tek bir toplam puan; öğrenme kalıcılığı, kişisel gelişim ve akran katkısını açıklamakta yetersiz.
- Öğrencilerin birbirine yardım etmesini sağlayan yapılandırılmış iş akışı eksik.
- Zayıf konulara geri dönüşü planlayan tekrar kuyruğu gerekli.
- Yeni başlayan veya geride kalan öğrencinin sürekli aynı sıralamanın altında kalmasını önleyecek kişisel gelişim ölçüleri gerekli.

## 3. Araştırma temeli ve tasarım sonuçları

### 3.1 Öz Belirleme Teorisi

Öğrenme motivasyonunda üç temel ihtiyaç dikkate alınmalıdır:
- **Özerklik:** Öğrencinin hedef ve çalışma tercihleri üzerinde söz sahibi olması.
- **Yeterlilik:** İlerlemesini ve gelişen becerisini görebilmesi.
- **İlişkililik:** Bir topluluğa ait olması ve anlamlı sosyal etkileşim kurabilmesi.

Ürün karşılıkları:
- Kişisel hedefler ve öneriler; ancak zorunlu tek bir çalışma yolu olmaması.
- Konu ve beceri bazlı gelişim göstergeleri.
- Çalışma ortaklığı, ekip görevleri ve güvenli bilgi paylaşımı.

Ödüller aşırı kontrol edici olmamalı. Öğrenci yalnızca puan için değil, gelişimini anladığı ve kendi hedefini benimsediği için çalışabilmelidir.

### 3.2 Aktif hatırlama ve aralıklı tekrar

Bir konuyu yeniden okumakla bilgiyi kaynağa bakmadan hatırlamaya çalışmak aynı şey değildir. Sistem:
- Kısa, düşük riskli hatırlama kontrolleri,
- Soru çözümü ve açıklama,
- Aralıklı tekrar,
- Yanlışların ve kavram eksiklerinin analizi
sunmalıdır.

Örnek başlangıç tekrar aralıkları 1, 3, 7 ve 14 gün olabilir. Bunlar evrensel veya değişmez bilimsel aralıklar değildir; öğrenci performansı ve konu zorluğuna göre uyarlanmalıdır.

Tekrar görevleri yeni konu akışını kilitlememelidir. Öğrenci yeni konuya ilerlerken eski konularını ayrı bir tekrar kuyruğunda sürdürebilmelidir.

### 3.3 Akran öğrenmesi ve sosyal düzenleme

Akran etkileşimi yalnızca başkalarının puanını görmekten ibaret olmamalıdır. Öğrenci:
- Bir konuyu açıklayabilmeli,
- Bir arkadaşından yardım isteyebilmeli,
- Bir açıklamayı değerlendirip geri bildirim verebilmeli,
- Birlikte hedef belirleyebilmeli,
- Ortak bir çalışma çıktısı üretebilmelidir.

Akran katkısı ölçülürken popülerlik veya beğeni sayısı tek ölçüt olmamalıdır. İçeriğin yararlılığı, doğruluğu ve öğrenen kişinin gerçekten fayda görmesi önemlidir.

### 3.4 Liderlik tabloları ve oyunlaştırma

Tek bir genel sıralama bazı öğrenciler için ulaşılmaz hale gelebilir. Farklı başarı biçimleri ayrı gösterilmelidir:
- Genel öğrenme başarısı,
- Kişisel gelişim,
- Öğrenme kalıcılığı,
- Hedef tutarlılığı,
- Akran katkısı,
- Takım başarısı.

Sıralamalar utandırma, cezalandırma veya sürekli geride gösterme aracı olmamalıdır. Öğrenci kendi gelişimini özel olarak görebilmeli; toplulukta gösterilecek verileri ve raporları kontrol edebilmelidir.

### 3.5 Hedef belirleme ve ilerleme takibi

Hedefler ölçülebilir, ulaşılabilir ve dönemli olmalıdır. Öğrenci:
- Haftalık hedef belirlemeli,
- Tamamlanan adımları görmeli,
- Hedefini gerektiğinde değiştirebilmeli,
- Dönem sonunda neyin işe yaradığını değerlendirebilmelidir.

Hedef takibi destekleyici olmalı; kaçırılan günler için ağır ceza veya utandırıcı bildirim üretmemelidir.

## 4. Kar topu döngüsü

Önerilen temel döngü:

1. **Bireysel çalışma:** Öğrenci seviyesine ve hedeflerine uygun konuyu çalışır.
2. **Öğrenmeyi gösterme:** Kısa değerlendirme, soru çözümü veya aktif hatırlama ile öğrendiğini sınar.
3. **Gelişimi görünür kılma:** Konu seviyesi, tekrar durumu ve kişisel ilerlemesi güncellenir.
4. **Sosyal katkı:** Öğrenci açıklama paylaşır, yardım alır/verir veya takım görevine katılır.
5. **Ortak ilerleme:** Takımın ve odanın öğrenme hedefleri gelişir.
6. **Yeni fırsat:** Sistem yeni tekrar, çalışma ortağı veya gelişim hedefi önerir.

Bu döngü her kullanıcı için zorunlu sosyal katılım gerektirmemelidir. Tek başına çalışmayı tercih eden öğrenci de tüm temel öğrenme özelliklerinden yararlanabilmelidir.

## 5. Ürün modülleri

### 5.1 Kişisel Gelişim Motoru

Her öğrenci için kişisel gelişim profili oluşturulmalı. Profil yalnızca toplam puan göstermemelidir.

Önerilen boyutlar:
- **Konu ilerlemesi:** Tamamlanan konu ve kazanımlar.
- **Öğrenme başarısı:** Değerlendirme sonuçları ve soru doğruluğu.
- **Kalıcılık:** Gecikmeli tekrar performansı.
- **Düzenlilik:** Öğrencinin kendi belirlediği hedeflere devamı.
- **Gelişim:** Önceki dönem veya başlangıç düzeyine göre değişim.

Bu göstergeler ayrı tutulmalıdır. Tek bir “öğrenme yeterliliği” puanı kullanılacaksa formülü açıklanmalı, ağırlıkları test edilmeli ve kullanıcıya bunun yaklaşık bir gösterge olduğu belirtilmelidir.

Önerilen ekran:
- Bu haftaki hedef ve tamamlanma durumu.
- Son 7/30 günlük çalışma özeti.
- Konu bazlı güçlü ve geliştirilmesi gereken alanlar.
- Yaklaşan tekrarlar.
- Önceki döneme göre değişim.
- Öğrencinin seçtiği bir sonraki hedef.

### 5.2 Öğrenme Değerlendirme Motoru

Konu raporu göndermek tek başına “öğrenildi” anlamına gelmemelidir.

Önerilen akış:
1. Öğrenci konu çalışmasını kaydeder.
2. Konuya bağlı kısa değerlendirme veya aktif hatırlama görevi açılır.
3. Sonuç ve yanlış türleri kaydedilir.
4. Konu için geçici öğrenme seviyesi hesaplanır.
5. Tekrar kuyruğuna görev eklenir.
6. Gecikmeli değerlendirme ile kalıcılık yeniden ölçülür.

Değerlendirme türleri:
- Çoktan seçmeli kısa test,
- Kaynağa bakmadan kavram/formül hatırlama,
- Soru çözümü,
- Kısa açıklama veya örnek üretme.

İlk sürümde mevcut soru/PDF arşivinden doğrulanabilir testlerle başlanabilir. Öğrencinin cevaplarını sisteme girmesi mümkün değilse yalnızca “test çözdüm” işaretlemesi kesin başarı kanıtı sayılmamalı; ayrı bir beyan olarak tutulmalıdır.

### 5.3 Aralıklı Tekrar Merkezi

Her öğrenci için konu bazlı tekrar kuyruğu:
- Konu ve kazanım,
- Son çalışma zamanı,
- Son değerlendirme sonucu,
- Sonraki tekrar tarihi,
- Tekrar sayısı,
- Öğrenme seviyesi,
- Tekrar durumu.

İlk sürümde basit kural tabanlı planlama yeterlidir:
- İlk çalışma sonrası kısa kontrol,
- Başarılı hatırlamada aralığı artırma,
- Başarısız veya düşük güvenli yanıtta daha erken tekrar,
- Uzun süre tekrar edilmeyen konuyu yeniden kuyruğa alma.

Örnek 1/3/7/14 günlük aralıklar başlangıç varsayımıdır. Gerçek verilerle iyileştirilmeli; kullanıcıya tekrar tarihini değiştirme olanağı verilmelidir.

### 5.4 Çalışma Ortaklığı

Öğrenciler birbirini tamamlayan alanlarda çalışma ortağı arayabilmelidir.

Örnek: Matematikte güçlü, fizikte desteğe ihtiyaç duyan öğrenci; fizikte güçlü, matematikte desteğe ihtiyaç duyan öğrenciyle eşleşebilir.

Özellikler:
- İstek gönderme ve kabul etme,
- Ortak hedef belirleme,
- Konu bazlı yardım isteği,
- Ortak oturum/çalışma kaydı,
- Karşılıklı geri bildirim,
- Eşleşmeyi sonlandırma ve engelleme.

Eşleştirme öneri niteliğinde olmalı; otomatik zorunlu eşleştirme yapılmamalıdır. Öğrencilerin özel raporları veya kişisel bilgileri rıza olmadan paylaşılmamalıdır.

### 5.5 Küçük Takımlar ve Takım Görevleri

Mevcut oda yapısı korunarak oda içinde 3–5 kişilik küçük ekipler denenebilir.

Takım özellikleri:
- Takım üyeleri,
- Haftalık ortak hedef,
- Görev listesi,
- Üye bazlı katkı görünümü,
- Takım ilerleme geçmişi,
- Tamamlanan görevler.

Görev örnekleri:
- Takım üyelerinin belirli bir konu için değerlendirmeyi tamamlaması,
- Belirli sayıda aralıklı tekrarın gerçekleştirilmesi,
- Birkaç öğrencinin karşılıklı konu açıklaması yapması,
- Her üyenin kendi kişisel hedefinden bir adım tamamlaması.

Takım ödülü tek bir öğrencinin yüksek aktivitesiyle kazanılmamalıdır. Katkı dağılımı görünür olmalı ve her üyeye makul katılım yolu sunulmalıdır. Görevler öğrencileri gereğinden fazla çalışmaya zorlamamalı; dinlenme ve okul yükü dikkate alınmalıdır.

### 5.6 Bilgi Merkezi

Öğrencilerin oluşturduğu ve geliştirdiği öğrenme materyalleri için ayrı bir alan.

İçerik türleri:
- Kısa konu anlatımı,
- Çözümlü soru açıklaması,
- Sık yapılan hata,
- Formül/kavram kartı,
- Çalışma notu,
- Tekrar önerisi.

İçerik iş akışı:
1. Öğrenci içerik oluşturur.
2. Konu/kazanım etiketi ekler.
3. Diğer öğrenciler faydalı/iyileştirilmeli geri bildirimi verir.
4. Hatalı içerik bildirilebilir.
5. Gerekirse editör/moderatör incelemesi yapılır.
6. İçerik güncellenir ve sürüm geçmişi tutulur.

Beğeni sayısı içerik doğruluğunun yerine geçmemelidir. Yanlış eğitim içeriğini bildirme ve düzeltme mekanizması şarttır.

### 5.7 Gelişim Temelli Rekabet

Önerilen ayrı sıralama kategorileri:
- Genel öğrenme başarısı,
- Dönem içindeki kişisel gelişim,
- Öğrenme kalıcılığı,
- Kişisel hedef tutarlılığı,
- Doğrulanmış akran katkısı,
- Takım başarısı.

Sıralama dönemleri haftalık/aylık olabilir. Yeni katılanlar için dönemsel sıralama, eski kullanıcıların birikmiş toplam puan avantajını azaltır.

Puanların anlamı açık olmalı. Çalışma saati tek başına başarı puanı olmamalı. Rapor sayısı veya tekrar eden işlemlerle sınırsız puan kazanılması engellenmelidir.

## 6. Önerilen ana panel ve gezinme

Ana panelde şu bölümler bulunabilir:
1. Günlük/haftalık hedefim.
2. Kişisel gelişimim.
3. Bugünkü tekrarlarım.
4. Sıradaki çalışma önerim.
5. Takımımın haftalık durumu.
6. Sosyal gelişim akışı.
7. Bilgi Merkezi'nden konuya uygun içerik.
8. Yaklaşan değerlendirmeler.

Önerilen navigasyon:
- Ana Merkez
- Kişisel Gelişim
- Konu Programı
- Tekrar Merkezi
- Çalışma Ekipleri
- Bilgi Merkezi
- Rekabet
- Rapor Arşivi
- Grup Analizi
- Veri Havuzu

Mevcut sayfalar bir anda kaldırılmamalı; yeni gezinme kademeli devreye alınmalı.

## 7. Puanlama ve ödül ilkeleri

Mevcut konu/test puanları geriye dönük uyumluluk için korunabilir. Yeni metrikler ayrı tutulmalıdır.

Önerilen ödül kaynakları:
- Konu tamamlama: mevcut konu ilerlemesi.
- Değerlendirme: öğrenme başarısı kaydı.
- Gecikmeli tekrar: kalıcılık göstergesi.
- Kişisel hedef: düzenlilik göstergesi.
- Akran katkısı: doğrulanmış yardım/öğretim katkısı.
- Takım görevi: takım başarısı.

Kurallar:
- Aynı olay birden fazla kez puan üretmemeli.
- Çalışma süresi doğrudan öğrenme puanına dönüşmemeli.
- Sadece rapor sayısını artırmak ödül getirmemeli.
- Akran katkısı karşılıklı oy anlaşmalarıyla şişirilememeli.
- Öğrencinin kendi başlangıç düzeyine göre gelişimi ayrıca gösterilmeli.
- Puanların ağırlıkları küçük bir pilot grupta test edilmeli.

İlk aşamada karmaşık tek puan formülü yerine ayrı göstergeler ve anlaşılır rozetler tercih edilmelidir.

## 8. Teknik mimari ve veri modeli

Mevcut teknoloji yığını korunabilir:
- Frontend: GitHub Pages, HTML/CSS/JavaScript.
- Backend/veri: Supabase PostgreSQL.
- Kimlik: mevcut Supabase Auth yaklaşımı.
- Canlı güncelleme: Supabase Realtime.
- Yetki: PostgreSQL RLS ve sunucu tarafı RPC.

Önerilen yeni tablolar (mevcut şema ile isim/alan çakışmaları kontrol edilerek uyarlanmalı):

| Tablo | Amaç | Önemli alan önerileri |
|---|---|---|
| `study_sessions` | Çalışma oturumları | id, user_id, topic_id, started_at, ended_at, status |
| `daily_goals` | Günlük/haftalık hedef | id, user_id, period_start, period_end, goal_type, target, status |
| `learning_mastery` | Konu öğrenme durumu | user_id, topic_id, mastery_level, last_assessed_at |
| `review_queue` | Tekrar planı | id, user_id, topic_id, due_at, interval_days, status |
| `quiz_attempts` | Değerlendirme sonuçları | id, user_id, quiz_id, score, completed_at |
| `study_teams` | Ekipler | id, room_id, name, created_at |
| `team_members` | Ekip üyelikleri | team_id, user_id, joined_at, role |
| `team_missions` | Ortak görevler | id, team_id, period, mission_type, target, status |
| `peer_contributions` | Akran katkısı | id, contributor_id, recipient_id, topic_id, contribution_type, status |
| `knowledge_posts` | Bilgi Merkezi | id, author_id, topic_id, title, body, status |
| `activity_events` | Gelişim olayları | id, user_id, event_type, entity_id, created_at, metadata |

Bu tablo listesi doğrudan çalıştırılabilir SQL değildir. Mevcut şema, ilişkiler, enum'lar ve veri tipleri incelendikten sonra migration hazırlanmalıdır.

### 8.1 Sunucu tarafı güvenlik

- Puan ve ilerleme hesapları istemciye bırakılmamalı.
- RPC fonksiyonları kullanıcı kimliğini doğrulamalı; istemciden gelen user_id değerine körü körüne güvenmemeli.
- Aynı değerlendirme veya olayın iki kere işlenmesi idempotency anahtarı/unique constraint ile engellenmeli.
- Kullanıcı yalnızca kendi özel kayıtlarını okuyup değiştirebilmeli.
- Takım/oda verileri yalnızca yetkili üyelerce erişilebilir olmalı.
- Bilgi Merkezi yazıları için sahiplik, yayın durumu ve moderasyon politikası bulunmalı.
- Realtime kanalları da RLS/erişim modeline uygun olmalı.
- Puanı etkileyen kritik işlemler atomik veritabanı işlemleriyle yapılmalı.
- Servis rolü anahtarı tarayıcıya asla konulmamalı; yalnızca güvenli sunucu ortamında kullanılmalı.

### 8.2 Olay temelli kayıt

Önemli eylemler `activity_events` tablosuna kaydedilebilir:
- topic_completed
- assessment_completed
- review_completed
- goal_completed
- peer_contribution_submitted
- peer_contribution_verified
- team_mission_progressed
- knowledge_post_published

Olay kaydı, bildirim ve analiz üretmek için kullanılabilir. Hassas metin veya gereksiz kişisel bilgi metadata alanına konulmamalıdır.

### 8.3 Veri bütünlüğü ve performans

- user_id, topic_id, team_id ve due_at gibi sık filtrelenen alanlara uygun indeksler eklenmeli.
- Büyük olay tabloları için dönemsel arşivleme/temizleme politikası düşünülmeli.
- İstatistikler her sayfa açılışında tüm ham kayıtlar taranarak hesaplanmamalı; gerektiğinde özet tablolar veya materialized view kullanılmalı.
- Migration'lar sürümlenmeli ve geri alma planı bulunmalı.
- Üretim verisinde değişiklik öncesi yedek ve test ortamı kullanılmalı.

## 9. Mahremiyet, güvenlik ve sağlıklı kullanım

Kullanıcıların önemli bölümü reşit olmayan öğrenciler olabileceği için güvenli varsayılanlar kullanılmalıdır.

- Profilde gerçek ad, okul, telefon, adres gibi bilgiler zorunlu tutulmamalı.
- Özel çalışma raporları varsayılan olarak gizli olmalı.
- Paylaşım açık rıza ile yapılmalı ve sonradan geri alınabilmeli.
- Öğrenciler kullanıcı engelleyebilmeli ve uygunsuz içeriği bildirebilmeli.
- Özel mesajlaşma ilk sürümde gerekli değildir; yapılandırılmış çalışma isteği ve içerik yorumu yeterli olabilir.
- Bildirimler baskı kurmamalı; kullanıcı sessize alma ve bildirim tercihlerine sahip olmalı.
- Günlük seri kaybı, cezalandırma ve utandırma tasarımı kullanılmamalı.
- Aşırı çalışma teşvik edilmemeli; dinlenme günleri ve gerçekçi hedefler desteklenmeli.
- Öğrencinin performansı kamuya açık şekilde aşağılayıcı biçimde sıralanmamalı.

## 10. Başarı ölçümü

Sistemin başarısı yalnızca ziyaretçi, tıklama veya puan artışıyla ölçülmemelidir.

Önerilen ürün metrikleri:

| Metrik | Tanım |
|---|---|
| Günlük aktif öğrenen | O gün anlamlı öğrenme eylemi yapan tekil kullanıcı |
| Haftalık aktiflik | Haftada en az bir öğrenme oturumu/değerlendirme yapan kullanıcı |
| 1/7/30 günlük geri dönüş | İlk kullanım sonrası devam oranı |
| Hedef tamamlama oranı | Tamamlanan hedef / belirlenen hedef |
| Gecikmeli hatırlama | 7/30 gün sonraki değerlendirme başarısı |
| Tekrar zamanında tamamlama | Tamamlanan tekrar / vadesi gelen tekrar |
| Akran öğrenme katkısı | Doğrulanmış katkı ve katkı alan öğrencinin değerlendirme değişimi |
| Takım katılım dağılımı | Katkının takım üyeleri arasındaki dağılımı |
| İçerik yararlılığı | Bilgi Merkezi içeriğinin değerlendirme ve düzeltme durumu |

Metrikler kullanıcıları cezalandırmak için değil, ürünün hangi bölümlerinin gerçekten işe yaradığını anlamak için kullanılmalıdır. Başlangıç değerleri ölçülmeden hedef yüzdeler belirlenmemelidir.

## 11. Aşamalı geliştirme yol haritası

### Aşama 0 — Mevcut sistemi doğrulama
- [ ] Güncel `main` dalını ve dosya yapısını tekrar incele.
- [ ] Supabase şemasını, RLS politikalarını ve RPC fonksiyonlarını belgele.
- [ ] Mevcut puanlama ve rapor akışının gerçek davranışını test et.
- [ ] Test kataloğu ve PDF arşivinin durumunu doğrula.
- [ ] Yeni tabloların mevcut tablolarla çakışmadığını kontrol et.

### Aşama 1 — Kişisel gelişim temeli
- [x] Haftalık kişisel konu hedefi (ilk sürüm).
- [ ] Haftalık özet.
- [ ] Konu bazlı değerlendirme kaydı.
- [ ] Kişisel gelişim görünümü.
- [ ] Olay kayıt altyapısı.
- [ ] Sunucu tarafı doğrulama ve idempotency.

**Çıkış ölçütü:** Öğrenci kendi hedefini belirleyebiliyor, değerlendirme sonucu güvenilir kaydediliyor ve gelişimini görebiliyor.

### Aşama 2 — Aralıklı tekrar
- [ ] Tekrar kuyruğu.
- [ ] Tekrar zamanlama kuralları.
- [ ] Tekrar tamamlama ekranı.
- [ ] Başarıya göre aralık güncelleme.
- [ ] 7/30 günlük kalıcılık raporu.

**Çıkış ölçütü:** Öğrenci konu çalışmasından sonra planlı tekrar alıyor ve gecikmeli öğrenme verisi raporlanabiliyor.

### Aşama 3 — Akran desteği ve ekipler
- [ ] Çalışma ortağı talebi.
- [ ] İzinli eşleşme.
- [ ] 3–5 kişilik ekipler.
- [ ] Ekip hedefleri ve görevleri.
- [ ] Katkı kayıtları.
- [ ] Engelleme ve bildirme kontrolleri.

**Çıkış ölçütü:** Öğrenciler güvenli biçimde ortak hedef oluşturabiliyor ve katkılar kayıt altına alınabiliyor.

### Aşama 4 — Bilgi Merkezi ve gelişim rekabeti
- [ ] Öğrenci içerik oluşturma.
- [ ] İçerik bildirme ve moderasyon.
- [ ] Farklı sıralama kategorileri.
- [ ] Dönemsel sıralamalar.
- [ ] Takım başarı geçmişi.

**Çıkış ölçütü:** Öğrenci katkıları doğrulanabiliyor; rekabet yalnızca toplam puana bağlı kalmıyor.

### Aşama 5 — Kişiselleştirme
- [ ] Zayıf konu analizi.
- [ ] Tekrar önerileri.
- [ ] Çalışma ortağı önerileri.
- [ ] Öğrenciye özel görev önerileri.
- [ ] Pilot verilerle algoritma iyileştirmesi.

**Çıkış ölçütü:** Öneriler gerçek öğrenme verisine dayanıyor ve kullanıcı tarafından anlaşılabiliyor/değiştirilebiliyor.

## 12. İlk sürüm için kapsam sınırı

İlk sürümde her şeyi aynı anda geliştirmeyin.

Öncelik sırası:
1. Kişisel gelişim motoru.
2. Öğrenme değerlendirmesi.
3. Aralıklı tekrar.
4. Çalışma ortaklığı ve küçük takım.
5. Bilgi Merkezi.
6. Gelişim temelli rekabet.
7. Kişiselleştirme.

İlk sürümde ertelenebilecekler:
- Karmaşık seviye/XP ekonomisi,
- Çok sayıda rozet ve animasyon,
- Otomatik herkese açık eşleştirme,
- Gelişmiş yapay zekâ önerileri,
- Gerçek zamanlı sohbet,
- Birbirine bağlı çok sayıda liderlik tablosu.

## Uygulama durumu — 14 Aralık 2026

- [x] Aşama 0 için güncel GitHub istemcisi ve Supabase tabloları/RLS/RPC yapısı yeniden incelendi.
- [x] Haftalık kişisel hedef tablosu Supabase'e eklendi; kullanıcı yalnızca kendi hedefini okuyup değiştirebilir.
- [x] Ana arayüze "Kişisel Gelişim" sayfası, haftalık hedef düzenleme ve 7 günlük hafta başlangıcına göre ilerleme özeti eklendi.
- [ ] Değerlendirme sonuçları ve aralıklı tekrar kuyruğu henüz uygulanmadı.

## 13. İlk teknik görev listesi

Uygulamaya geçerken aşağıdaki sırayı izle:

1. Güncel depo ve Supabase şemasını doğrula.
2. Mevcut rapor, konu tamamlama ve test RPC akışlarını haritala.
3. Veri modeli ve RLS politikaları için migration tasarla.
4. Kişisel hedefler ve öğrenme değerlendirmesini geliştir.
5. Tekrar kuyruğunu ve zamanlama işlerini ekle.
6. Ana panelde kişisel gelişim ve tekrar özetini göster.
7. Test ortamında tekrar gönderim, yetkisiz erişim ve eşzamanlı işlem testleri yap.
8. Küçük bir kullanıcı grubuyla pilot uygula.
9. Öğrenme kalıcılığı ve devamlılık verisini incele.
10. Sonuçlara göre ekip ve akran öğrenme modüllerini devreye al.

## 14. Araştırma kaynakları

Aşağıdaki çalışmalar tasarımın araştırma dayanaklarıdır. Çalışmaların sonuçları farklı yaş grupları, dersler ve uygulama koşullarında elde edilmiştir; YKS Challenge için aynı etki büyüklüklerinin garanti edildiği anlamına gelmez.

1. **Self-Determination Theory interventions — 2024 sistematik inceleme/meta-analiz.** Eğitimde özerklik, yeterlilik, ilişkililik ve motivasyon. Önceki araştırma taramasında 36 müdahale ve 11.792 katılımcı olarak raporlandı.  
   Kaynak arama: https://scholar.google.com/scholar?q=2024+self-determination+theory+interventions+meta-analysis+education

2. **The Science of Effective Learning / retrieval practice and spaced practice.** Aktif hatırlama ve aralıklı çalışmanın öğrenmeye etkisi.  
   Kaynak arama: https://scholar.google.com/scholar?q=The+Science+of+Effective+Learning+retrieval+practice+spaced+practice

3. **Retrieval, distributed and interleaved practice — 2026 meta-analysis.** Aktif hatırlama, dağıtılmış çalışma ve dönüşümlü pratik üzerine güncel meta-analiz.  
   Kaynak arama: https://scholar.google.com/scholar?q=2026+meta-analysis+retrieval+distributed+interleaved+practice+students

4. **The use of leaderboards in education — 2024 systematic review.** Eğitimde liderlik tablosu tasarımının motivasyon ve katılım üzerindeki etkileri.  
   Kaynak arama: https://scholar.google.com/scholar?q=2024+systematic+review+leaderboards+education+motivation

5. **Socially shared regulation of learning / peer learning — 2025.** Akran etkileşimi ve ortak öğrenme düzenlemesi.  
   Kaynak arama: https://scholar.google.com/scholar?q=2025+peer+learning+socially+shared+regulation+of+learning+students

6. **Harkin et al. (2016), Does monitoring goal progress promote goal attainment?** Hedef ilerlemesini izlemenin hedefe ulaşmayla ilişkisini inceleyen meta-analiz.  
   Kaynak arama: https://scholar.google.com/scholar?q=Harkin+2016+Does+monitoring+goal+progress+promote+goal+attainment

Araştırma notu: Bu kaynaklar geliştirme öncesinde DOI, yayıncı sayfası ve örneklem bilgileri üzerinden yeniden doğrulanmalıdır. Buradaki özetler ürün tasarımı için yön gösterir; nedensel garanti veya kesin başarı vaadi değildir.

## 15. Nihai ürün ilkesi

YKS Challenge'ın başarısı öğrencilerin sitede daha fazla zaman geçirmesi değil, daha etkili ve sürdürülebilir öğrenmesidir.

Başarı döngüsü:

**Öğren → Hatırla → Değerlendir → Geliştir → Paylaş → Birlikte ilerle → Yeniden öğren.**

Bu döngünün her adımı güvenilir veriyle desteklenmeli; öğrencinin özerkliği, mahremiyeti ve sağlıklı çalışma dengesi korunmalıdır.


## 16. Uygulanan özellik: Bilgi Paslaşması

2026-12-14 itibarıyla ilk çalışan sürüm GitHub deposuna ve bağlı Supabase projesine uygulandı.

### Oyun akışı
1. Oda üyesi yeni oyun açar. Oyun açıldığı anda o anki oda üyeleri katılımcı listesine sabitlenir.
2. Her katılımcı bir soru, doğru cevap, açıklama, konu ve zorluk seviyesi gönderir; ayrıca soruyu özellikle ölçmek istediği bir arkadaşına yöneltir.
3. Oyun en az üç katılımcıyla ve herkes sorusunu gönderdiğinde başlatılabilir.
4. Her soru hedeflenen arkadaşına ve hedef dışında ikinci bir katılımcıya atanır. Soru sahibi kendi sorusunu cevaplayamaz.
5. Her katılımcı kendi cevaplarını gönderir. Cevaplar tamamlanana kadar diğer oyuncuların cevapları görünmez.
6. Tüm cevaplar gönderilince cevap anahtarları ve açıklamalar açılır; oda üyeleri kimin hangi soruda doğru/yanlış yaptığını görebilir.
7. Her katılımcı “Bu oyunda ne öğrendin?” raporunu gönderir. Bu serbest metinli rapor yalnızca sahibine görünür.
8. Herkes rapor gönderince oyun tamamlanır ve oyun puanları gösterilir.

### Puan ve gelişim
- Doğru cevap +10 oyun puanı, yanlış cevap 0 puan. Hız puanı yok.
- Oyun puanı ile konu bazlı öğrenme ölçümü ayrı tutulur.
- Konu bazlı ölçüm, her kullanıcının doğru/yanlış cevap geçmişinden beslenir.
- Yanlış cevaplanan konu tekrar önerisi olarak profilinde görünür.
- Aynı konuda art arda iki doğru ölçümden sonra tekrar önerisi kaldırılır.
- Soru hazırlama ekranı, seçilen arkadaşın tekrar önerilerini konu butonlarıyla gösterir. Öğrenci bu önerilerden birini seçerek yeni soru hazırlayabilir.
- Profil kartında ilk tekrar konusu kısa bir işaretle gösterilir; profil ayrıntısında tüm konu göstergeleri ve açıklanmış cevap geçmişi görünür.

### Güvenlik ve ilk sürüm sınırları
- Doğru cevaplar quiz_answer_keys tablosunda ayrı tutulur ve yalnızca soru yazarına açıktır.
- Katılımcıların cevapları oyun açıklama aşamasına geçmeden oda üyelerine açılmaz.
- Yazma ve oyun aşaması geçişleri doğrulama yapan RPC fonksiyonlarıyla yürütülür.
- Tablolarda RLS etkin; oyun, soru, atama ve tekrar verileri oda üyeliğiyle sınırlandırılmıştır.
- Öğrenme raporları kişiye özeldir; arkadaşların görebildiği şey konu bazlı performans ve açıklanmış cevap sonuçlarıdır.
- Otomatik cevap kontrolü büyük/küçük harf ve boşluk farkını yok sayar; matematiksel eşdeğerlikleri yorumlamaz. Eksi, artı, kesir ve noktalama işaretleri korunur. Bu nedenle soru sahibi tek ve açık bir cevap gösterimi belirlemelidir.
- İlk sürümde soru kalitesi otomatik puanlanmaz; oyun puanı yalnızca cevap doğruluğundan gelir.


Uygulama güvenliği notu: Quiz işlemlerinin ayrıcalıklı veritabanı mantığı private şemasında tutulur. İstemcinin çağırdığı public RPC uçları SECURITY INVOKER sarmalayıcılarıdır; private fonksiyonlarda oturum ve oyun üyeliği doğrulanır. Cevap anahtarı tablosu doğrudan istemciye açık değildir.
