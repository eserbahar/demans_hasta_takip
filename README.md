# Demans Hasta Takip

Bu proje, demans hastası için günlük bakım takibini kolaylaştırmak amacıyla geliştirilmiş bir Flutter mobil uygulamasıdır. Bakıcı, hastanın günlük durumunu 9 kategoride (İlaç, Beslenme, Sıvı Alımı, İdrar Çıkışı, Dışkılama, Fiziksel/Zihinsel/Sosyal Aktivite, Ateş/Nabız/Tansiyon) 1-5 yıldız üzerinden puanlayarak ve isteğe bağlı not ekleyerek kaydeder.

## Proje Hakkında

Uygulama; hasta, bakıcı ve doktor rollerini destekleyecek şekilde geliştirilen, merkezi Supabase veritabanı kullanan bir demans bakım takip uygulamasıdır. Kullanıcı girişinden sonra yetkili hastalar listelenir; seçilen hasta için **"Bugünü Kaydet"** ekranı açılır — bu ekran aynı zamanda uygulamanın ana/karşılama ekranıdır.

Görsel tasarım kararları (renk paleti, fontlar, kategori ikon/renk eşlemesi, onaylanan mockup linki) için bkz. [DESIGN.md](DESIGN.md). Teknik geliştirme geçmişi ve devam eden bir geliştiricinin bilmesi gerekenler için bkz. [HISTORY.md](HISTORY.md). Ürün planı ve öncelik sırası için bkz. [ROADMAP.md](ROADMAP.md). App Store Connect'te yapılan seçimler ve metinler için bkz. [APP_STORE.md](APP_STORE.md).

## Yapılanlar

- Hasta profili: ad, doğum tarihi, yaş, kan grubu, kronik durumlar, acil iletişim, bakıcı adı, notlar
- **9 kategorili günlük takip**: İlaç, Beslenme, Sıvı Alımı, İdrar Çıkışı, Dışkılama, Fiziksel Aktivite, Zihinsel Aktivite, Sosyal Aktivite, Ateş/Nabız/Tansiyon
- Her kategori için 1-5 yıldız puanlama + isteğe bağlı not; İlaç/Sıvı/İdrar ayrıca kendi klinik alanlarını (doz durumu, sıvı miktarı, idrar durumu) korur
- "Bugünü Kaydet" ekranı: 3x3 kategori grid'i, her kutu o gün için kayıt yoksa boş/hatırlatma durumunda, kayıt varsa dolu yıldız + detay gösterir
- Günlük olarak sıfırlanan "bugün" durumu, tüm geçmiş kalıcı olarak saklanır (tarih bazlı sorgu, silme/üzerine yazma yok)
- **Raporlar**: "Günlük" (bir günün tüm kayıtları) ve "Genel Bakış" (son 7/30/90 günün grafikleri)
- **PDF özeti**: hasta bilgisi, güncel ilaçlar, grafikler ve günlük değerler; cihazda oluşturulur ve paylaşım menüsüyle gönderilir
- **Formlar**: zorunlu alanlar kırmızı `*` ile işaretli; hiçbir gözlem hazır seçili gelmez
- Gizlilik politikası ve destek sayfası (Türkçe ve İngilizce, `web/` altında)
- Flutter Material 3 + özel tema (Fraunces/Figtree yazı tipleri, sıcak renk paleti — `google_fonts` paketi ile)
- Supabase Auth ile e-posta/şifre girişi
- **Hesap oluşturma**: e-postayla gelen kodla doğrulama, gizlilik/sağlık verisi onayı
- **Şifre yenileme**: e-postayla gelen kod + yeni şifre; diğer cihazlardaki oturumlar kapatılır
- **Hesap silme**: Hesabım → Hesabı Sil; şifre onayı, hemen kapatma, 30 gün içinde geri alma, sonra kalıcı silme
- Bağlantı sorunlarında tüm ekranlarda hata mesajı ve tekrar deneme (sonsuz yükleme yok); formlar çift kaydı engeller
- iOS sürümü yalnızca iPhone içindir (`TARGETED_DEVICE_FAMILY = 1`); Codemagic ile derlenip TestFlight'a yüklenir
- Supabase PostgreSQL bağlantısı ve RLS tabanlı erişim
- Hasta listesi, hasta seçimi ve hasta değiştirme akışı; tek hasta varsa doğrudan o hastanın günü açılır
- Hasta ekleme ve otomatik `patient_access` kaydı
- İlaçların seçilen hastaya göre Supabase'ten yüklenmesi
- İlaç ekleme/düzenleme/silme ve ilaç veriliş/iptal loglarının merkezi kaydı; verilen dozlar hasta yeniden açıldığında da "Verildi" görünür

## Özellikler

### Hasta Profili
- Hasta adı, doğum tarihi, yaşı, kan grubu, acil iletişim, bakıcı adı, notlar
- **Hasta Bilgileri** sayfası tüm bilgileri gösterir, acil kişiyi tek dokunuşla arar ve düzenlemeyi açar (ⓘ ikonu)
- Hasta ekleme ve düzenleme tam sayfa bir formdur: GG.AA.YYYY doğum tarihi (yaş otomatik gösterilir), seçilebilir yaygın rahatsızlıklar, ayrı acil kişi adı/telefonu, kaydetmeden çıkışta uyarı

### Bugünü Kaydet (Ana Ekran)
- 9 kategori kutusu (tile), sabit sırada: İlaç, Ateş/Nabız/Tansiyon, Beslenme / Sıvı Alımı, İdrar Çıkışı, Dışkılama / Fiziksel, Zihinsel, Sosyal Aktivite
- Her kutuya dokununca ilgili kategorinin giriş penceresi açılır (kategoriye özel alanlar, yıldız ve isteğe bağlı not)
- Kutular telefon ekranını dolduracak şekilde büyür; küçük ekranlarda en az 190 px kalır ve ekran kaydırılır
- Üst çubukta hasta adı, tarih, Günlük (geçmiş) ve hasta değiştirme ikonları
- Alt gezinme çubuğu yoktur; gezinme üst çubuktaki ikonlar üzerinden yapılır

### İlaç Takibi
- İlaçlar sayfası: ilaç başına bir kart, günün tüm saatleriyle; ekleme, düzenleme, tek saati veya ilacı silme (onaylı)
- İlaç adı, doz, aç/tok karnına (isteğe bağlı) ve bir veya daha fazla kesin saat; her saat ayrı verilir ve kaydedilir
- Verildi / verilmedi durumu, iptal onay mekanizması; iptal edilen doz geçmişte verilmiş görünmez
- Pencere her açıldığında güncel durum yüklenir; yüklenemezse çift doz riskine karşı pencere açılmaz
- Silinen ilaç pasifleştirilir (`is_active = false`), geçmişi korunur
- Yıldız puanı + not ile birlikte kaydedilir

### Sıvı, İdrar, Beslenme, Dışkılama, Aktivite, Vital Bulgular
- Sıvı bardak olarak girilir (su bardağı 200, çay bardağı 100, kase 250 ml; `lib/config/drinks.dart`) ve ml olarak saklanır; idrarda miktar sorulmaz, yalnızca durum seçilir
- Beslenme: öğün tipi + porsiyon yüzdesi + yıldız + not
- Dışkılama: kıvam + yıldız + not
- Fiziksel/Zihinsel/Sosyal Aktivite: süre + yıldız + not (tek ortak tablo, kategoriye göre ayrılır)
- Ateş/Nabız/Tansiyon: sıcaklık/nabız/tansiyon (en az biri zorunlu) + yıldız + not; aralık dışı değer, tek girilen tansiyon ve yer değiştirmiş büyük/küçük tansiyon kabul edilmez

### Raporlar
- **Günlük**: seçilen günün kayıtları, kategori sırasıyla
- **Genel Bakış**: kategori başına bir grafik; kayıtsız günler sıfır sayılmaz, bugün günlük ortalamaya katılmaz, bir güne dokununca değeri görünür ve o gün açılabilir
- **PDF olarak paylaş**: seçilen dönemin A4 özeti. Hasta notları da PDF'e girer
- Değerler yorumlanmaz: uyarı, normal aralık veya öneri yoktur (nedeni: [APP_STORE.md](APP_STORE.md))

> Not: Eski "Ana Sayfa" ekranındaki sıvı/idrar hedef ayarı, ilerleme çubukları ve "SIVI ALARMI" uyarı banner'ı bu tasarımda henüz karşılığı olmadığı için kaldırılmıştır; istenirse ayrı bir ekran olarak geri eklenebilir.

## Teknoloji Stack

- Flutter
- Dart
- Material 3 + `google_fonts` (Fraunces/Figtree)
- Supabase Auth
- Supabase PostgreSQL
- Supabase Row Level Security (RLS)

## Çalıştırma

Proje klasöründe aşağıdaki komutları çalıştırın:

```bash
flutter pub get
flutter run --dart-define="SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co" --dart-define="SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY"
```

`SUPABASE_PUBLISHABLE_KEY` mobil/web istemcide kullanılabilir anahtardır. `service_role` anahtarını uygulamaya eklemeyin. Gerçek anahtarları README, Git veya sohbet kayıtlarına yazmayın.

## GitHub Pages

`main` dalına yapılan her push, [deploy-pages.yml](.github/workflows/deploy-pages.yml) workflow'u ile Flutter Web sürümünü GitHub Pages'e deploy eder.

GitHub repository settings içinde **Settings → Secrets and variables → Actions → Variables** bölümüne şu iki repository variable'ı ekleyin:

- `SUPABASE_URL`
- `SUPABASE_PUBLISHABLE_KEY`

İlk deployment'tan önce **Settings → Pages → Source** değerini **GitHub Actions** olarak seçin. Proje URL'si:

```text
https://eserbahar.github.io/demans_hasta_takip/
```

Aynı adreste App Store'un kullandığı iki sayfa da yayınlanır: `privacy.html` ve `support.html`. Site kapanırsa (ör. depo ücretsiz planda gizli yapılırsa) bu sayfalar da kapanır.

Supabase Auth kullanıldığı için bu domaini Supabase Authentication URL Configuration bölümündeki redirect allow list'e ekleyin.

## Supabase Auth Kurulumu

1. **Authentication → Sign In / Providers**: "Allow new users to sign up" ve "Confirm email" açık olmalı.
2. **Authentication → Emails → SMTP Settings**: özel SMTP gerekli. Supabase'in kendi servisi yalnızca proje ekibine, saatte 2 e-posta gönderir ve şablonlar düzenlenemez. SMTP şifresi Git'e yazılmaz.
3. **Şablonlar** (uygulama bağlantı değil kod beklediği için `{{ .Token }}` içermelidir):

| Supabase şablonu | Konu | İçerik |
|---|---|---|
| Confirm sign up | `Demans Takip doğrulama kodunuz` | [confirm_signup.html](supabase/templates/confirm_signup.html) |
| Reset password | `Demans Takip şifre yenileme kodunuz` | [reset_password.html](supabase/templates/reset_password.html) |

## iOS ve TestFlight

iOS sürümü Codemagic Workflow Editor ile `main` dalından elle başlatılarak derlenir (Mac gerekmez):

- Bundle ID: `com.eserbahar.demanstakip`; imzalama ve App Store Connect'e yükleme Codemagic'te otomatik
- Environment variables: `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`
- Post-clone script (`Runner.xcworkspace` Git'te olmadığı için gerekli, ikonu da üretir):

```bash
flutter create --platforms=ios --project-name demans_1 .
flutter pub get
dart run flutter_launcher_icons
```

- iOS build arguments:

```text
--build-number=$PROJECT_BUILD_NUMBER --dart-define=SUPABASE_URL=$SUPABASE_URL --dart-define=SUPABASE_PUBLISHABLE_KEY=$SUPABASE_PUBLISHABLE_KEY
```

Sürüm numarası `pubspec.yaml` içindeki `version` değerinden, build numarası Codemagic'ten gelir. App Store seçimleri, metinleri ve yayın adımları [APP_STORE.md](APP_STORE.md) dosyasındadır.

## Geliştirme Ortamı

Projeyi yerel olarak çalıştırmak için aşağıdakiler gereklidir:

- Flutter SDK
- Dart SDK
- Android Studio veya VS Code
- Bir Android/iOS emülatörü veya cihaz

## Proje Yapısı

```text
lib/
  main.dart                          # bootstrap, tema, Auth gate, giriş ekranı
  config/
    activity_categories.dart         # 9 kategorinin tek kaynak listesi (id, ikon, renk, tablo adı)
    app_colors.dart                  # onaylanan renk paleti
    drinks.dart                      # içecek başına kap ve ml karşılığı
    birth_date.dart                  # GG.AA.YYYY girişi, doğrulama ve yaş
    auth_errors.dart                 # Auth hatalarının Türkçe karşılıkları
    request_helpers.dart             # zaman aşımı ve kayıt hatası mesajları
  models/
    patient.dart, medication.dart, entries.dart, journal_entry.dart
    medication_logs.dart             # iptal edilen dozları eleyen ortak kural
    overview.dart                    # genel bakış hesapları (gün gün toplam, ortalama)
  services/
    overview_pdf.dart                # genel bakışın PDF hali (doktor için)
  widgets/
    form_fields.dart                 # zorunlu alan etiketi, seçim, yıldız ve hata bileşenleri
    overview_sections.dart           # ekran ve PDF'in ortak grafik tanımları
    trend_chart.dart                 # çubuk ve çizgi grafik
    star_rating.dart                 # StarRatingInput / StarRatingDisplay
    medical_notice.dart              # "doktorunuza danışın" uyarısı
    auth_form.dart                   # hesap ekranlarının ortak alanları ve durumu
  screens/
    sign_up_screen.dart              # hesap oluşturma + e-posta kodu
    password_reset_screen.dart       # şifre yenileme
    account_status_gate.dart         # silinmeyi bekleyen hesap için geri alma ekranı
    account_screen.dart              # Hesabım ve hesap silme
    patient_selection_screen.dart
    medication_manager_screen.dart   # ilaç listesi
    medication_form_screen.dart      # ilaç ekleme ve düzenleme (birden fazla saat)
    overview_tab.dart                # raporlar: 7/30/90 günlük genel bakış
    patient_detail_screen.dart       # hasta bilgileri, acil arama
    patient_form_screen.dart         # hasta ekleme ve düzenleme formu
    log_today_screen.dart            # "Bugünü Kaydet" — ana ekran
    journal_screen.dart              # raporlar: "Günlük" ve "Genel Bakış" sekmeleri
    entries/                         # kategori başına bir giriş penceresi dosyası
      entry_dialog.dart              # tümünün ortak penceresi (doğrulama, yıldız, not, kayıt)
      medication_entry_dialog.dart
      nutrition_entry_dialog.dart
      fluid_entry_dialog.dart
      urine_entry_dialog.dart
      bowel_entry_dialog.dart
      activity_entry_dialog.dart     # Fiziksel/Zihinsel/Sosyal ortak
      vitals_entry_dialog.dart

supabase/
  migrations/
    001_initial_schema.sql
    002_activity_tracking.sql        # 9 kategori için yıldız + yeni tablolar (ek/additive)
    003_lock_user_roles.sql          # kullanıcı kendi rolünü seçemez/değiştiremez
    004_account_deletion.sql         # hesap kapatma, geri alma ve 30 gün sonra kalıcı silme
    005_patient_blood_type.sql       # hasta kan grubu
    006_medication_log_snapshot.sql  # verilen dozun o anki ad/doz/saati, ilaç düzenleme
    007_medication_meal_timing.sql   # aç/tok karnına bilgisi
    008_function_permissions.sql     # fonksiyon ve anon yetkilerini daraltır
    009_optional_urine_amount.sql    # idrar miktarı artık zorunlu değil
  demo/                              # test hesabı için kurgusal hastalar (App Store incelemesi)
  templates/                         # Auth e-posta şablonları (dashboard'a elle yapıştırılır)

web/
  privacy.html, support.html         # App Store'un kullandığı sayfalar (TR + EN)

docs/appstore/                       # App Store ekran görüntüleri

test/
  daily_entries_test.dart            # günlük kayıt ekranları (sahte Supabase ile)
  account_test.dart                  # giriş, hesap oluşturma, şifre yenileme, hesap silme
```

## Testler

```bash
flutter test
```

Testler gerçek ekranları bellek içi sahte bir Supabase sunucusuyla çalıştırır; ağ veya anahtar gerekmez.

## Mevcut Durum

Sürüm 1.0.0 (build 5) 24 Aralık 2026'da App Store incelemesine gönderildi; TestFlight'ta test ediliyor. Güncel durum ve yayından önce yapılacaklar: [APP_STORE.md](APP_STORE.md).

Supabase entegrasyonu ve 9 kategorili günlük takip tasarımı uçtan uca çalışır durumdadır. Auth, profil sorgusu, yetkili hasta listesi, hasta ekleme, ilaç/sıvı/idrar/beslenme/dışkılama/aktivite/vital kayıtları merkezi veritabanına bağlanmıştır. SQL şeması ve RLS politikaları [supabase/migrations](supabase/migrations) klasöründedir; dosyalar SQL Editor'de sırayla elle çalıştırılır.

Henüz tamamlanmamış başlıca konular:

- Kaydedilmiş günlük girişleri düzeltme/silme (bugün, dün ve daha eski günler için)
- Doktorun uygulamadan doğrudan rapor görmesi ("Yakında" ikonları App Store hazırlığında kaldırıldı)
- Yayın öncesi kendi alan adıyla e-posta servisi (şu an Gmail SMTP)
- Eski sıvı/idrar hedef ayarı, ilerleme çubukları, "SIVI ALARMI" banner'ı bu tasarımda henüz yok
- Doktor/bakıcı rolüne göre ayrı yetki ve ekranlar
- Hasta erişimi yönetim ekranı
- Bildirimler ve üretim güvenliği kontrolleri

## Lisans

Bu proje için lisans bilgisi eklenmemiştir. İstendiğinde uygun lisans dosyası eklenebilir.
