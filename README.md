# YKS Challenge — Rekabet Merkezi

Çok katılımcılı YKS konu tamamlama odası.

## Özellikler
- Kullanıcı adı, profil rengi ve isteğe bağlı profil fotoğrafı.
- Oda oluşturma ve davet koduyla katılma; oda başına en fazla 50 katılımcı.
- Zoom benzeri katılımcı kartları; aktif konu, rapor bildirimi, profil ve rapor geçmişi.
- Ana puan: her konu raporu +1. İkincil puan: her farklı PDF testi +1.
- Sunucu tarafında konu sırası kontrolü; herkes kendi ilerlemesinden sorumlu.
- Grup puan tablosu, ortalama ilerleme ve raporlanan çalışma süresi analizi.
- Kişisel gelişim sayfası ve kullanıcıya özel haftalık konu hedefi.
- Bilgi Paslaşması: oda üyelerinin soru hazırladığı, soruların iki farklı kişiye dağıtıldığı adaptif grup oyunu.
- Soru yazarı hedef arkadaş seçebilir; arkadaşın önceki yanlışlarından gelen konu tekrar önerileri profilinde ve soru hazırlama ekranında görünür.
- Tüm cevaplar gönderilince doğru cevaplar, açıklamalar ve kimin neyi yanlış yaptığı oda üyelerine açılır.
- Oyun puanı ve konu bazlı öğrenme performansı ayrı tutulur; kişisel “Ne öğrendim?” raporları özel arşivde saklanır.
- Site içi PDF görüntüleme ve indirme.

## Supabase kurulumu
1. Supabase projesi oluştur.
2. SQL Editor'de önce `supabase/schema.sql`, ardından `supabase/topic_catalog.sql` dosyasını çalıştır.
3. Authentication → Providers → Anonymous Sign-Ins özelliğini etkinleştir.
4. Project Settings → API içinden Project URL ve anon/public key değerlerini al.
5. `config.js` içindeki iki placeholder'ı doldur.
6. GitHub Pages yeni commit'i otomatik yayınlar.

Yalnızca anon/public key kullanılır. `service_role` anahtarı tarayıcıya konmaz.

## PDF arşivine test ekleme
PDF'leri `assets/pdfs/` içine koy. `data/tests.json` içindeki `tests` dizisine şu biçimde kayıt ekle:
`{"id":"TYT-MAT-001","topic_id":"TYT-MAT-001","title":"Konu kazanım testi","pdf":"assets/pdfs/TYT-MAT-001.pdf","answer_key":"assets/pdfs/TYT-MAT-001-cevap.pdf","provider":"MEB"}`
Cevap anahtarı yoksa `answer_key` alanını çıkar. Her test kimliği, her kullanıcıya bir kez puan kazandırır.

## Yayın
https://alperulacaltayli.github.io/yks-challenge/

## Sınırlar
Bu depo statik GitHub Pages üzerinde çalışır; çok kullanıcılı veriler Supabase'te tutulur. Supabase projesi ve anahtarları tanımlanmadan oda/hesap sistemi çalışmaz. Anonim profiller tarayıcı oturumuna bağlıdır; oturum silinirse hesap kurtarma yoktur. Bu sürüm profil kartı/rapor ekranıdır, canlı kamera veya sesli Zoom görüşmesi değildir.


Güncel sürüm: çok katılımcılı profil/oda arayüzü, Supabase senkronizasyonu, ayrı konu-test puanları ve grup analiz ekranı.


## Tarihî sözler ve disiplin arşivi
- `data/historical_quotes.json` dosyası, kaynak bilgisi bulunan kamu malı alıntıları ve YKS Challenge tarafından yazılmış editoryal hatırlatmaları içerir.
- Ana sayfada her yeni sayfa yüklemesinde arşivden rastgele bir kayıt gösterilir; tarayıcıda son gösterilen kayıt tutulduğu için arka arkaya aynı kayıt seçilmez.
- `kind: quotation` doğrudan alıntıyı, `kind: editorial` ise tarihî şahsiyetlere atfedilmeyen özgün editoryal metni belirtir. Editoryal notlar tarihî kişilerin sözü gibi sunulmaz.
