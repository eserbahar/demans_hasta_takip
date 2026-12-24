# Teknik Geliştirme Geçmişi

Bu dosya, başka bir geliştiricinin projeyi kaldığı yerden sürdürebilmesi için teknik kararları ve tamamlanan işleri özetler.

## Proje ve GitHub

- Flutter proje adı: `demans_1`
- GitHub repository: `eserbahar/demans_hasta_takip`
- Ana dal: `main`
- Gerçek Supabase key'leri bu dosyada tutulmaz.

## Supabase bağlantısı

- Flutter bağımlılığı: `supabase_flutter`
- Başlatma dosyası: `lib/main.dart`
- Yapılandırma `--dart-define` ile sağlanır:

```powershell
flutter run `
  --dart-define="SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co" `
  --dart-define="SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY"
```

- İstemci uygulamasında `publishableKey` kullanılır.
- `service_role` key kesinlikle Flutter uygulamasına eklenmez.
- Gerçek key'ler Git'e, README'ye veya teknik geçmişe yazılmamalıdır.

## Veritabanı

Migration dosyaları:

```text
supabase/migrations/001_initial_schema.sql
supabase/migrations/002_activity_tracking.sql
supabase/migrations/003_lock_user_roles.sql
supabase/migrations/004_account_deletion.sql
supabase/migrations/005_patient_blood_type.sql
supabase/migrations/006_medication_log_snapshot.sql
supabase/migrations/007_medication_meal_timing.sql
supabase/migrations/008_function_permissions.sql
supabase/migrations/009_optional_urine_amount.sql
```

`006`, `007` ve `009` gerçek projede çalıştırıldı. `008` (yalnızca yetkileri daraltır) için çalıştırıldığına dair onay yok; Supabase Security Advisor'da yaklaşık 6 uyarı kaldıysa çalıştırılmıştır, 15 uyarı varsa çalıştırılmamıştır.

`001` ile oluşturulan tablolar:

- `profiles`
- `patients`
- `patient_access`
- `medications`
- `medication_logs`
- `fluid_entries`
- `urine_entries`
- `daily_notes`
- `alerts`

Şemada ayrıca:

- user role enum'ları: `patient`, `caregiver`, `doctor`, `admin`
- ilaç log status enum'ı
- `updated_at` trigger'ları
- yeni Auth kullanıcısı için otomatik profil trigger'ı
- hasta erişimi için helper function'lar
- RLS politikaları
- authenticated rolü için tablo izinleri

`002` ile eklenenler (9 kategorili günlük takip için, **ek/additive** — hiçbir mevcut tablo/veri değiştirilmedi/silinmedi):

- Yeni enum: `activity_category` (`physical`, `mental`, `social`)
- Mevcut `medication_logs`, `fluid_entries`, `urine_entries` tablolarına `rating smallint` kolonu (1-5, nullable)
- Yeni tablolar: `nutrition_entries`, `bowel_entries`, `activity_entries` (Fiziksel/Zihinsel/Sosyal ortak, `category` kolonuyla ayrılır), `vitals_entries` (sıcaklık/nabız/tansiyon, en az biri zorunlu — `vitals_entries_has_a_value` check constraint'i)
- Her yeni tablo `001`'deki `has_patient_access(patient_id)` + tek `for all` RLS policy deseniyle korunur; `logged_by = auth.uid()` kontrolü `with check`'te
- `<tablo>_patient_logged_at_idx` indeks deseni korunur
- Migration sonunda `grant select, insert, update, delete on all tables in schema public to authenticated;` tekrar çalıştırılır (001'deki gibi, `alter default privileges` kullanılmadığı için gerekli)
- Bu migration Supabase SQL Editor üzerinden elle çalıştırıldı (proje `supabase link` ile bağlı değil, CLI ile push edilmedi)
- **`002` gerçek Supabase projesinde başarıyla uygulandı** (kullanıcı tarafından SQL Editor'den çalıştırıldı ve doğrulandı) — 4 yeni tablo ve 3 yeni `rating` kolonu artık production'da mevcut.

`003` ile değişenler (hesap oluşturma açılmadan önceki güvenlik düzeltmesi, 23 Aralık 2026'da SQL Editor'den uygulandı):

- `handle_new_user` artık rolü kayıt metadata'sından okumaz; yeni hesap her zaman `caregiver` olur. Önceden istemci `role: admin` gönderebiliyordu.
- `authenticated` rolü `profiles` içinde yalnızca `full_name`, `phone`, `avatar_url` kolonlarını güncelleyebilir; `role` ve `is_active` değiştirilemez.
- Kontrol: `select has_column_privilege('authenticated', 'public.profiles', 'role', 'update');` → `false`
- **Dikkat:** `grant ... on all tables in schema public to authenticated` tekrar çalıştırılırsa (001/002'nin sonundaki gibi) bu kısıtlama geri alınır; sonraki migration'larda yeni tablolara tek tek izin verin veya `003`'ü yeniden çalıştırın.

`004` ile eklenenler (hesap silme, iki aşamalı):

- `profiles.deletion_requested_at`: dolu olduğunda hesap kilitlidir. `is_active_user()` bunu `is_active` ile birlikte kontrol eder; `has_patient_access`, `can_manage_patient_access` ve `patients` politikaları bu fonksiyonu kullanır. Yeni politikalar da `created_by = auth.uid()` ile yetinmemeli, `is_active_user()` kontrolünü içermelidir.
- `request_account_deletion()` / `cancel_account_deletion()`: istemcinin çağırdığı RPC'ler.
- `purge_deleted_accounts()`: 30 günü dolan hesapları, oluşturdukları hastaları ve kayıtlarını kalıcı siler. İstemciden çağrılamaz; `pg_cron` her gün 03:15 UTC'de çalıştırır.
- 30 gün hem SQL'de hem `accountDeletionPeriod` sabitinde (`account_status_gate.dart`) yazılıdır; birlikte değiştirin.
- **Hasta paylaşımı eklenirken yeniden ele alınmalı:** şu an silinen hesabın oluşturduğu hastalar, başkasıyla paylaşılmış olsa bile silinir. Başkasının hastasına kayıt girmiş bir hesap ise `on delete restrict` nedeniyle silinemez (uyarı loglanır).

`006`: `medication_logs` her dozun o anki adını, dozunu ve planlanan saatini saklar (`snapshot_medication` trigger'ı eksik olanı ilaçtan doldurur); `update_medication` RPC'si bir ilacı ve saatlerini tek transaction'da değiştirir. `007`: `medications.meal_timing` ve RPC'nin yeni hali. `008`: fonksiyon ve `anon` yetkileri. `009`: `urine_entries.amount_ml` artık boş olabilir.

Veritabanı `eu-west-1` (İrlanda) bölgesindedir.

`005`: `patients.blood_type` (isteğe bağlı, sekiz geçerli değerle sınırlı). Bu kolonu okuyan uygulama sürümü yayınlanmadan **önce** çalıştırılmalıdır.

## Tamamlanan Flutter akışı

1. Uygulama Supabase'i başlatır.
2. Kullanıcı Auth ile e-posta/şifre girişi yapar.
3. Oturum yoksa login ekranı gösterilir.
4. Oturum varsa hasta seçim ekranı açılır.
5. Yetkili hastalar `patients` tablosundan listelenir.
6. Hasta ekleme seçim ekranındaki butondan yapılır (ad, doğum tarihi, kronik durumlar, acil iletişim, bakıcı adı, notlar).
7. Hasta eklenince `patient_access` kaydı otomatik oluşturulur.
8. Hasta seçilince **"Bugünü Kaydet"** ekranı açılır (eski "dashboard"/"Ana Sayfa" ekranının yerini aldı, aynı zamanda ana ekrandır).
9. Ekranda 9 kategori kutusu (İlaç, Ateş/Nabız/Tansiyon, Beslenme, Sıvı Alımı, İdrar Çıkışı, Dışkılama, Fiziksel/Zihinsel/Sosyal Aktivite) sabit sırada gösterilir; her kutu o günün durumunu (yıldız + detay veya boş/hatırlatma) canlı olarak Supabase'ten okur.
10. Kutuya dokununca ilgili kategorinin giriş penceresi açılır; kaydedince ilgili tabloya `insert` yapılır ve grid yeniden yüklenir.
11. Üst çubuktaki geçmiş ikonu raporlara gider: **Günlük** ve **Genel Bakış** (PDF paylaşımı burada). Günlük, 9 kategoriyi de gerçek Supabase verisiyle (sayfa yenilense de kaybolmadan) listeler.
12. "PDF dışa aktar" ve "Doktorla paylaş" yer tutucu ikonları App Store hazırlığında kaldırıldı.
13. Giriş ekranından hesap oluşturulur: form → e-postadaki kod (`verifyOTP`, `OtpType.signup`) → hasta listesi. Doğrulanmamış hesapla giriş denenirse doğrudan kod adımı açılır.
14. "Şifremi unuttum": e-posta → kod + yeni şifre (`OtpType.recovery`, sonra `updateUser`) → hasta listesi; diğer oturumlar kapatılır.

## 24 Aralık 2026: App Store gönderimi

- Sürüm 1.0.0 (build 5, `8b536a8`) incelemeye gönderildi. Tüm seçimler ve metinler [APP_STORE.md](APP_STORE.md) dosyasında
- Gizlilik politikası Türkçe ve İngilizce yeniden yazıldı: hizmet sağlayıcılar (Supabase, Google, GitHub), geliştiricinin teknik erişimi ve veritabanının yeri eklendi
- Destek sayfası (`web/support.html`) eklendi
- Test hesabı için 90 günlük kurgusal veri (`supabase/demo`)
- App Store ekran görüntüleri (`docs/appstore`)

## 22-23 Aralık 2026 değişiklikleri

**Düzeltilen hatalar**

- Ateş/Nabız/Tansiyon kaydından sonra yıldızlar güncellenmiyor, hasta yeniden açılınca ekran sonsuza kadar yükleniyordu: sorguda `VitalsEntry.fromMap`'in zorunlu tuttuğu `id` kolonu yoktu.
- Bugün verilen ilaçlar hasta yeniden açılınca "Bekleyen" görünüyordu (çift doz riski): durum yalnızca bellekteydi, artık `medication_logs`'tan yükleniyor.
- Silinen ilaçlar geri geliyordu: artık `is_active = false` yazılıyor.
- İptal edilen dozlar geçmişte ve yıldızlarda verilmiş görünüyordu: `activeDoseLogs` (`lib/models/medication_logs.dart`) her yerde aynı kuralı uygular.
- İnternet yokken kaydetme sessizce başarısız oluyor, ekranlar sonsuza kadar yükleniyordu: tüm isteklerde 15 sn zaman aşımı, hata mesajı ve "Tekrar dene".
- Çift dokunma aynı kaydı iki kez ekleyebiliyordu: kaydederken düğmeler kilitlenir.
- Hatalı yazılan vital değerler sessizce atlanıyordu: `parseVitals` aralık ve tansiyon çifti kontrolü yapar.
- İlaçlar ve hastalar ters sıralanıyordu: Dart istemcisinde `.order()` varsayılan olarak **azalan** sıralar; `ascending: true` açıkça yazılmalıdır.

**Eklenenler**

- Sıvı girişi ml yerine bardak sayısıyla yapılır; kap içeceğe göre değişir (`lib/config/drinks.dart`), veritabanında yine ml saklanır
- İdrar girişinden miktar kaldırıldı; genel bakış ve PDF günlük sayıyı (kez) gösterir. Eski kayıtların miktarı günlükte görünmeye devam eder. **`009` migration'ı yayından önce çalıştırılmalıdır**
- Formlar: zorunlu alanlar kırmızı `*` ile işaretli, eksik alan yerinde kırmızı gösterilir. Yıldız, öğün, içecek, miktar, kıvam ve idrar durumu artık hazır seçili gelmez; hiç gözlemlenmemiş değerler kaydedilmesin diye. Günlük girişler ortak `showEntryDialog` ve `lib/widgets/form_fields.dart` bileşenlerini kullanır
- Tansiyon girişi: ortak "Tansiyon (mmHg)" başlığı altında "Büyük / Küçük" alanları (eski etiket telefonda kesiliyordu); ters girilen değerler reddedilir
- Genel bakış PDF olarak paylaşılabilir (`pdf`, `printing`): hasta bilgisi, güncel ilaçlar, ekrandakiyle aynı grafikler (`OverviewSection`) ve gün gün değer tablosu. Cihazda oluşturulur, sunucuya gönderilmez. Türkçe harfler için Roboto `assets/fonts/` altındadır
- Raporlar: "Günlük" görünümünün yanına "Genel Bakış" (7/30/90 gün). Kategori başına bir grafik; kayıtsız günler sıfır sayılmaz, bugün ortalamaya katılmaz, ilaç iptali yalnızca kendi gününü etkiler. API istek başına en fazla 1000 satır döndürdüğü için kayıtlar sayfa sayfa okunur
- Tek hasta varsa uygulama açılışta doğrudan o hastanın gününü açar; "Hasta değiştir" ile dönülen liste açık kalır
- İlaçlara isteğe bağlı aç/tok karnına bilgisi (`medications.meal_timing`: `ac`, `tok`, `null`); doz verirken saatin yanında görünür. **`007` migration'ı yayından önce çalıştırılmalıdır**
- İlaç düzenleme (`update_medication` RPC, tek transaction). `medication_logs` artık verildiği andaki ad, doz ve planlanan saati kendi satırında tutar; ilaç düzenlenince geçmiş değişmez. **`006` migration'ı uygulama yayınlanmadan önce çalıştırılmalıdır**
- İlaçlar sayfası pop-up'ın yerini aldı. Sabah/Öğle/Akşam/Gece seçimi kaldırıldı; `medications.time_slot` kolonu `not null` olduğu için saatten türetilerek (`timeSlotFor`) doldurulmaya devam eder, uygulama okumaz
- Tam sayfa hasta formu, Hasta Bilgileri sayfası, düzenleme ve kan grubu
- "Hasta değiştir" artık köke döner; önceden üstte kalan ikinci liste çıkış yapıldıktan sonra da görünüyordu
- Hesap oluşturma, şifre yenileme, hesap silme ve ortak `lib/widgets/auth_form.dart`
- Türkçe Auth hata mesajları (`lib/config/auth_errors.dart`)
- Telefon ekranını dolduran kategori kutuları
- Sahte Supabase sunucusuyla çalışan widget testleri; bozuk şablon testi (`widget_test.dart`) silindi
- Codemagic → TestFlight derlemesi (kurulum: README)

## Önemli uygulama notları

- `main.dart` artık yalnızca bootstrap/tema/Auth gate/login içeriyor; kod `lib/config`, `lib/models`, `lib/widgets`, `lib/screens`, `lib/screens/entries` klasörlerine bölündü (feature-based yapı).
- **Eski build'ler aynı veritabanını kullanır.** `not null` kaldırmak bile eski sürümü bozabilir: build 4, miktarsız idrar kaydı olan hastada Genel Bakış'ı açamıyordu. Migration'dan önce kullanımdaki build'lerin yeni veriyi okuyabildiğini kontrol edin.
- **Kategori formları** `showEntryDialog` üzerinden yazılır; yeni alanlar `form_fields.dart` bileşenlerini kullanmalı ve hazır seçili değerle gelmemelidir.
- **Değerler yorumlanmaz.** Uyarı, normal aralık veya öneri eklemek tıbbi cihaz beyanını değiştirir (bkz. [APP_STORE.md](APP_STORE.md)).
- **Testler:** Dart istemcisi büyük cevapları isolate'te çözer; test saati bunu beklemez (`tapAndLoad` yardımcı fonksiyonuna bakın).
- İlaç kutusu artık tek bir ilaç yerine bekleyen/verilmiş ilaçları listeleyen bir "hub" penceresi açıyor (birden fazla ilaç tek kutuda temsil edildiği için).
- Eski Ana Sayfa'daki sıvı/idrar hedef ayarı, ilerleme çubukları, "SIVI ALARMI" banner'ı bu tasarımda **kaldırıldı** (kullanıcı onayıyla, şimdilik gerekli değil).
- Bakıcı yalnızca seçilen hastanın bakım verilerini görmelidir.
- Hasta listesi ve erişim kapsamı RLS tarafından sınırlandırılmalıdır.
- Her kayıt `patient_id` ve işlemi yapan kullanıcı ID'si (`logged_by`) ile ilişkilendirilmelidir.
- Sağlık verileri nedeniyle RLS kapatılmamalıdır.
- Veritabanı sorguları başarısız olduğunda local state başarı gibi güncellenmemelidir.
- `GridView` içindeki kategori kutuları **`childAspectRatio` yerine sabit `mainAxisExtent` kullanır** (ekran yüksekliğine göre hesaplanır, 190-300 px). `childAspectRatio` kutu yüksekliğini kolon genişliğine göre ölçeklendirdiği için dar telefon ekranlarında içerik (ikon+etiket+yıldız+hatırlatma metni) üst üste biniyor, geniş masaüstü tarayıcılarında ise kutular aşırı uzayıp ekranın altından taşıyordu (kaydırma da kapalıydı). Sabit `mainAxisExtent` + kaydırmaya izin verilmesi bu sınıfın tüm ekran boyutlarında güvenli olmasını sağlar. Benzer bir grid eklenirse `childAspectRatio` yerine `mainAxisExtent` tercih edilmeli.
- Tüm `AppBar`'lar için `ThemeData.appBarTheme` (cream arka plan + kompakt başlık stili) tanımlanmalı; aksi halde Material 3'ün `colorScheme.surface` varsayılanı (beyaz) AppBar'da görünür kalır ve tasarımdaki krem arka planla uyuşmaz — bu oturumda "Hasta Seçimi" ekranında fark edilip düzeltildi.
- Tasarım sistemi (renkler, fontlar, kategori ikon/renk eşlemesi, onaylanan mockup linki) [DESIGN.md](DESIGN.md) dosyasında tutulur.

## Doğrulama

Çalıştırılmış kontroller:

```powershell
flutter analyze lib
flutter build web --dart-define="SUPABASE_URL=..." --dart-define="SUPABASE_PUBLISHABLE_KEY=..."
```

`flutter analyze lib`: yeni hata/uyarı yok, yalnızca 1 önceden var olan `unnecessary_underscores` info uyarısı (`patient_selection_screen.dart`, orijinal koddan taşınmış). `flutter build web` başarılı.

Supabase endpoint bağlantısı ve `profiles` sorgusu gerçek projede doğrulanmıştır. `1 profil bulundu` sonucu Auth oturumu ve RLS ile profil erişiminin çalıştığını göstermiştir.

9 kategorinin `insert`/okuma kodu, `002_activity_tracking.sql`'deki kolon adları ve tipleriyle birebir eşleşecek şekilde kod incelemesiyle doğrulandı (`nutrition_entries`, `bowel_entries`, `activity_entries`, `vitals_entries`). Tarayıcı üzerinden canlı tıklama testi otomasyon aracının koordinat/ölçek tutarsızlığı nedeniyle tamamlanamadı; kod incelemesi yeterli görüldü.

İlk redesign commit'i (`9acf5bc`) sonrası GitHub Pages'te canlı test edilince iki görsel hata bulundu ve ikinci bir commit'te (`d8da515`) düzeltildi: "Hasta Seçimi" ekranının arka planı beyaz kalıyordu (AppBar tema eksikliği) ve kategori kutuları geniş ekranlarda ekrana sığmıyordu (`childAspectRatio` kırılganlığı). Detaylar için "Önemli uygulama notları" bölümüne bakın.

## Sıradaki işler

- Yayından önce yapılacaklar: [APP_STORE.md](APP_STORE.md)
- Günlük girişleri silme, sonra düzeltme (bugün, dün ve daha eski günler için)
- Eski sıvı/idrar hedef ayarı ve ilerleme çubuklarının geri eklenip eklenmeyeceği
- `daily_notes` için CRUD ekranı
- doktor/bakıcı rol bazlı ekran ve izinler
- hasta erişim yönetimi
- bildirimler
- integration testleri
- Supabase CLI + Docker ile migration lint doğrulaması (proje şu an `supabase link` ile bağlı değil, migration'lar SQL Editor'den elle çalıştırılıyor)

## Güvenlik uyarısı

Bir Supabase key sohbet veya log içine yanlışlıkla gönderilirse dashboard üzerinden key yenilenmeli ve yeni key yalnızca yerel secret/CI değişkeni olarak kullanılmalıdır.
