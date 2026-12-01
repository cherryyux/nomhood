# nomhood

Komşuların ne pişirdiğini gördüğün, piksel avatarlı bir tarif paylaşım uygulaması.

- Akış, piksel mahalle haritası, tarif kitabı ve başkalarının kitapları
- Katmanlı piksel avatar: tür, vücut, yüz, saç, kıyafet, aksesuar
- E-posta ve şifreyle giriş, veriler Supabase'de

## Dosyalar

| Dosya | Ne işe yarar |
| --- | --- |
| `index.html` | Uygulamanın tamamı |
| `config.js` | Supabase adresi ve anahtarı. Boşken uygulama test modunda çalışır, veriler sadece o tarayıcıda durur |
| `supabase.js` | Supabase istemcisi (@supabase/supabase-js 2.119.2) |
| `schema.sql` | Veritabanı tabloları, güvenlik kuralları ve örnek komşular |
| `cizim.sql` | Fotoğraftan çizim seçeneği. Eski kurulumlarda bir kez çalıştır |
| `ml/` | Tarayıcıda çalışan yemek tanıma modeli (fotoğraf sunucuya gitmez) |
| `begeni.sql` | Beğeniler (kalp). Eski kurulumlarda bir kez çalıştır |
| `yorumlar.sql` | Yorumlar tablosu. Eski kurulumlarda bir kez çalıştır (schema.sql zaten içeriyor) |

## Kurulum

1. supabase.com'da ücretsiz bir proje aç.
2. SQL Editor'da `schema.sql` dosyasının içeriğini çalıştır.
3. Authentication > Sign In / Providers > Email bölümünde test için "Confirm email" seçeneğini kapat.
4. Project Settings > API sayfasındaki Project URL ve anon (ya da publishable) anahtarını `config.js` içine yaz.
5. GitHub'da Settings > Pages bölümünden `main` dalını yayına al.

Örnek komşuların isimleri `schema.sql` dosyasının sonundaki "ÖRNEK KOMŞULAR" bölümünden değiştirilebilir. Dosyayı tekrar çalıştırmak isimleri günceller.
