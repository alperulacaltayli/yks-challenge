# YKS Challenge
İki kişilik YKS 2028 konu tamamlama mücadelesi.

## İlk sürüm
- Askerî görsel kimlik: koyu zeytin, kömür ve açık gri.
- Notion'daki Gerçek Türk Gerçek Hedef sayfasından alınan 305 konuluk, tarihli ve ön koşullu sıra.
- TYT / AYT, ders, durum ve metin filtreleri.
- Konu detayları, öğrenme hedefleri, Notion kayıtları ve AYT kaynak durum dosyaları.
- Yerel prototipte rapor kaydetme ve konu başına 1 puan.

## Takvim kaynağı
https://app.notion.com/p/432c0bac95d381b2889ad5afc8e51d69
Başlangıç: 10 Aralık 2026. 305. konu: 10 Ekim 2027.
Sıra, Notion kayıtlarındaki Sıra alanından alınmıştır. Tarihli konu satırı olmayan örnek görev kayıtları dışarıda bırakılmıştır.

## Yayınlama
GitHub deposunda Settings → Pages → Build and deployment → GitHub Actions seçin.
Adres: https://alperulacaltayli.github.io/yks-challenge/

## Senkronizasyon
Şu an ilerleme ve raporlar yalnızca bu tarayıcıdaki localStorage alanında tutulur; iki kullanıcı arasında henüz senkronize edilmez. supabase/schema.sql iki üyeli challenge, davet kodu ve ortak rapor görünürlüğü için başlangıç şemasıdır. Supabase projesi ve istemci bağlantısı sonraki adımdır. İstemciye yalnızca anon key konur; service_role key asla eklenmez.