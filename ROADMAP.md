# Demans Hasta Takip Projesi – Geliştirme Planı

Bu doküman, hem işlevsel hem teknik açıdan uygulamanın geliştirilmesi için yapılacak adımları, öncelik sırasını ve zorluk seviyesini açıklar. Skor sistemi:

- Importance (Öncelik): 1–5
- Complexity (Zorluk): 1–5
- 5 = en yüksek değer

## 1. Proje hedefi

Bu uygulamanın temel amacı, demans hastası için bakım takibini daha güvenli, düzenli ve kullanılabilir hale getirmektir. Sistem, hasta bilgilerini, ilaç kullanımını, sıvı alımını, idrar takibini ve bakım kayıtlarını merkezi ve güvenli bir platformda yönetmelidir.

## 2. Temel teknoloji kararı

Önerilen platform: Supabase

Neden:
- PostgreSQL tabanlı merkezi veri tabanı
- Kullanıcı doğrulama (Auth)
- Row Level Security (RLS) ile veri güvenliği
- Flutter ile kolay entegrasyon
- Hızlı geliştirme ve düşük kurulum maliyeti
- Hasta verileri için uygun güvenlik katmanı

## 3. İşlevsel plan

### 3.0 Kullanıcı profilleri ve roller

Bu uygulama üç ana kullanıcı tipine sahip olmalıdır:

- Hasta
- Bakıcı
- Doktor

Her rol farklı iş akışına ve veri erişimine sahip olmalıdır.

| Rol | Ana görev | Importance | Complexity |
|---|---|---:|---:|
| Hasta | Kendi profiline bakar, günlük durumunu görür, takip verilerini okur | 4 | 2 |
| Bakıcı | Günlük bakım, ilaç, sıvı, idrar girişleri yapar | 5 | 3 |
| Doktor | Hasta takibini izler, raporları inceler, öneri / düzenleme yapar | 5 | 3 |
| Admin | Tüm erişimi ve yetkilendirmeyi yönetir | 4 | 3 |

### 3.1 Hasta yönetimi

| Başlık | Açıklama | Importance | Complexity |
|---|---|---:|---:|
| Çoklu hasta profili | Her hasta için ayrı profil, ad, doğum tarihi, kronik durumlar, notlar | 5 | 3 |
| Hasta arama ve filtreleme | Ad, yaş, aktiflik, bakım durumu filtreleri | 4 | 2 |
| Hasta ekleme/düzenleme | Profilin güncellenmesi ve silinmesi | 5 | 2 |
| Acil iletişim bilgileri | Acil durum telefonu, bakım veren bilgileri | 5 | 2 |
| Hasta durumu etiketleri | Aktif, izlemde, riskli, tamamlandı | 3 | 2 |
| Hasta erişimi yönetimi | Her rolün hangi hastaya erişebileceği | 5 | 4 |

### 3.2 İlaç takibi

| Başlık | Açıklama | Importance | Complexity |
|---|---|---:|---:|
| İlaç listesi | İlaç adı, doz, saat, zaman dilimi | 5 | 2 |
| Günlük ilaç planı | Sabah/öğle/akşam/gece planlaması | 5 | 3 |
| İlaç verildi durumu | Verildi / verilmedi takibi | 5 | 2 |
| İlaç hatırlatıcı | Bildirim ve alarm | 5 | 4 |
| İlaç kullanım geçmişi | Geçmiş verilişler ve tarihler | 4 | 2 |
| İlaç iptali / düzeltme | Yanlış girişin düzeltilmesi | 4 | 2 |
| Bakıcı tarafından işaretleme | Bakıcı günlük ilaç girişlerini tamamlar | 5 | 2 |
| Doktor onayı / değerlendirmesi | Doktor ilaç planını inceler | 4 | 3 |

### 3.3 Sıvı ve boşaltım takibi

| Başlık | Açıklama | Importance | Complexity |
|---|---|---:|---:|
| Günlük sıvı hedefi | Toplam ml hedefi tanımlama | 5 | 2 |
| Sıvı girişi kaydı | Su, çay, meyve suyu, süt vb. | 5 | 2 |
| İdrar takibi | Miktar, zaman, durum, yoğunluk | 5 | 3 |
| Dışkı / boşaltım takibi | Durum ve zaman kaydı | 4 | 3 |
| Uyarı sistemi | Hedefin altında kalma uyarısı | 5 | 3 |
| Rapor özeti | Günlük / haftalık sıvı ve idrar özeti | 4 | 3 |

### 3.4 Bakım günlüğü ve notlar

| Başlık | Açıklama | Importance | Complexity |
|---|---|---:|---:|
| Günlük bakım notu | Hasta için günlük kısa notlar | 5 | 2 |
| Bakım veren ekibi | Kimin kayıt yaptığı | 4 | 3 |
| Acil durum notları | Hızlı müdahale için özel durumlar | 5 | 3 |
| Görüşme / ziyaret notları | Bakım görevlileri tarafından yazılır | 3 | 2 |
| Rutin ve özel bakım akışı | Özel bakım adımları | 4 | 3 |
| Hasta özeti | Hasta kendi bakım özetini görür | 3 | 2 |
| Doktor görünümü | Doktor günlük notları ve bakım değişikliklerini inceler | 4 | 3 |

### 3.5 Raporlama ve analitik

| Başlık | Açıklama | Importance | Complexity |
|---|---|---:|---:|
| Günlük sağlık özeti | İlaç, sıvı, idrar ve notların tek sayfa özeti | 5 | 3 |
| Haftalık rapor | Son 7 gün değerlendirmesi | 4 | 3 |
| Aylık rapor | Trend analizi | 3 | 4 |
| Grafikler | Sıvı, idrar, ilaç grafikleri | 4 | 4 |
| İstisna / risk göstergeleri | Düşüş veya riskli durumlar | 5 | 4 |

### 3.6 Güvenlik ve erişim

| Başlık | Açıklama | Importance | Complexity |
|---|---|---:|---:|
| Kullanıcı girişi | Email / şifre veya OAuth | 5 | 3 |
| Rol bazlı erişim | Hasta / bakıcı / doktor / admin | 5 | 4 |
| Veri güvenliği | Kişisel sağlık verilerinin korunması | 5 | 4 |
| Erişim loglaması | Kim ne zaman erişti | 4 | 3 |
| Şifreleme | Veriler sunucuda şifrelenmeli | 5 | 3 |
| Hasta erişim izni | Her hasta için kullanıcı-atama sistemi | 5 | 4 |
| Doktor ve bakıcı ayrımı | Rollere göre farklı ekran ve yetki mantığı | 5 | 3 |

## 4. Teknik plan

### 4.1 Uygulama mimarisi

Önerilen mimari:

- Flutter mobil uygulama
- Supabase Auth
- Supabase Postgres
- Supabase Storage (gerekirse dosya ekleme)
- API / servis katmanı
- State management: Riverpod veya Provider
- Modüler yapı: feature-based architecture

### 4.2 Önerilen klasör yapısı

```text
lib/
  app/
    app.dart
  core/
    constants/
    theme/
    utils/
    validators/
  features/
    auth/
      data/
      domain/
      presentation/
    patients/
      data/
      domain/
      presentation/
    medications/
      data/
      domain/
      presentation/
    tracking/
      data/
      domain/
      presentation/
    reports/
      data/
      domain/
      presentation/
  services/
    supabase_service.dart
  shared/
    widgets/
    models/
```

### 4.3 Veri modeli önerisi

#### profiles
- id
- full_name
- role (patient / caregiver / doctor / admin)
- phone
- email
- created_at

#### patients
- id
- owner_id
- full_name
- birth_date
- medical_conditions
- emergency_contact
- caregiver_name
- notes
- created_at
- updated_at

#### patient_access
- id
- patient_id
- user_id
- role
- granted_at

#### medications
- id
- patient_id
- name
- dosage
- time_slot
- scheduled_time
- is_active
- created_at

#### medication_logs
- id
- patient_id
- medication_id
- status (taken / missed / cancelled)
- logged_at
- notes

#### fluid_entries
- id
- patient_id
- amount_ml
- type
- logged_at

#### urine_entries
- id
- patient_id
- amount_ml
- status
- logged_at

#### daily_notes
- id
- patient_id
- note
- created_by
- created_at

### 4.4 Güvenlik gereksinimleri

| Başlık | Açıklama | Importance | Complexity |
|---|---|---:|---:|
| RLS politikaları | Kullanıcı sadece erişimi olan hastaların verisine bakar | 5 | 4 |
| JWT token güvenliği | Yetkilendirme ve session yönetimi | 5 | 3 |
| Veritabanı şifreleme | Hassas veri koruması | 5 | 3 |
| API güvenlik | HTTPS zorunlu | 5 | 2 |
| Loglama | Erişim ve değişiklik izleme | 4 | 3 |
| Yedekleme | Otomatik veri yedekleme düzeni | 4 | 3 |
| Rol ayrımı | Hasta, bakıcı ve doktor için farklı yetkiler | 5 | 3 |

### 4.5 Notification / alarm sistemi

| Başlık | Açıklama | Importance | Complexity |
|---|---|---:|---:|
| İlaç hatırlatma | Planlanan ilaç saatinde bildirim | 5 | 4 |
| Sıvı uyarısı | Belirli süre boyunca sıvı giriş yoksa uyarı | 4 | 3 |
| Push notification | Mobil cihaz bildirimleri | 4 | 4 |
| Lokal alarm | Uygulama içinde anlık alarm | 3 | 2 |

### 4.6 Test stratejisi

| Başlık | Açıklama | Importance | Complexity |
|---|---|---:|---:|
| Unit test | Veri modeli ve servis katmanı | 4 | 3 |
| Widget test | UI akışı ve form doğrulamaları | 4 | 3 |
| Integration test | Kayıt, takip, rapor akışı | 5 | 4 |
| E2E test | Uygulama akışının son kullanıcı görünümü | 3 | 4 |

## 5. 3 ay roadmap

### Uygulama durumu

Tamamlanan temel işler:

- Supabase projesi oluşturuldu ve Flutter bağlantısı doğrulandı.
- `supabase_flutter` bağımlılığı eklendi.
- Supabase Auth ile giriş ekranı ve oturum kontrolü eklendi.
- `profiles` sorgusu ile bağlantı ve profil erişimi doğrulandı.
- Giriş sonrası hasta listesi ekranı oluşturuldu.
- Hasta seçme ve hasta değiştirme akışı oluşturuldu.
- Hasta ekleme formu `patients` tablosuna bağlandı.
- Hasta oluşturana otomatik `patient_access` kaydı ekleniyor.
- İlaçlar seçilen hastaya göre yükleniyor ve Supabase'e kaydediliyor.
- İlaç veriliş ve iptal işlemleri `medication_logs` tablosuna yazılıyor.
- Sıvı ve idrar girişleri merkezi veritabanına kaydediliyor.
- Günlük sıvı, idrar ve ilaç logları dashboard açılışında yükleniyor.
- **Uygulama 9 kategorili günlük takip modeline göre yeniden tasarlandı**: İlaç, Beslenme, Sıvı Alımı, İdrar Çıkışı, Dışkılama, Fiziksel/Zihinsel/Sosyal Aktivite, Ateş/Nabız/Tansiyon — hepsi 1-5 yıldız + not ile kaydediliyor (detay için bkz. Bölüm 9).
- "Bugünü Kaydet" ekranı ana/karşılama ekranı oldu; ayrı bir "Ana Sayfa" sekmesi ve alt gezinme çubuğu kaldırıldı.
- `lib/main.dart` feature-bazlı klasörlere ayrıldı (`lib/config`, `lib/models`, `lib/widgets`, `lib/screens`, `lib/screens/entries`).
- `supabase/migrations/002_activity_tracking.sql` ile 4 yeni tablo (`nutrition_entries`, `bowel_entries`, `activity_entries`, `vitals_entries`) ve mevcut 3 tabloya (`medication_logs`, `fluid_entries`, `urine_entries`) `rating` kolonu eklendi.

- Hesap oluşturma, şifre yenileme (e-posta koduyla) ve hesap silme (30 gün geri alma süresiyle) eklendi; kullanıcı rolleri veritabanında kilitlendi (`003_lock_user_roles.sql`).
- İlaç durumu, bağlantı hataları ve çift kayıt sorunları düzeltildi; widget testleri eklendi.
- iOS sürümü Codemagic ile TestFlight'a yükleniyor.
- Hasta bilgileri sayfası, hasta düzenleme, kan grubu ve acil arama eklendi.
- İlaçlar sayfası: kesin saatler, düzenleme, aç/tok bilgisi; geçmiş dozlar verildikleri andaki bilgiyi korur.
- Raporlar: günlük liste, 7/30/90 günlük grafikler ve doktor için PDF.
- Giriş formları kesinleşti: zorunlu alanlar işaretli, hazır seçili değer yok, sıvı bardakla girilir, idrarda miktar sorulmaz.
- Gizlilik politikası ve destek sayfası (Türkçe ve İngilizce).
- **Sürüm 1.0.0, 24 Aralık 2026'da App Store incelemesine gönderildi** ([APP_STORE.md](APP_STORE.md)).

Importance: 5 / 5
Complexity: 4 / 5

### Ay 1 – Temel veri ve kullanıcı akışı
- Supabase kurulumu ve bağlantı
- Auth kurulumu ve giriş ekranı
- profiles ve rol yapısı
- patients + patient_access modeli
- Hasta listesi, seçim ve hasta ekleme ekranları
- İlaç, sıvı ve idrar verilerinin Supabase'e bağlanması
- Bakıcı ve doktor erişim akışı
- Temel veri servisleri
- İlk testler

Durum: Temel veri ve kullanıcı akışının büyük bölümü tamamlandı.

Importance toplam: 5 / 5
Complexity: 4 / 5

### Ay 2 – Takip akışı ve bakım ekranı
- İlaç takibi ve log sistemi
- Sıvı ve idrar giriş ekranları
- Günlük bakım notları
- Hedef ayarları
- Uyarı sistemi
- Bakıcı ve doktor için farklı ekran akışları
- UI ve state yönetimi iyileştirme

Importance toplam: 5 / 5
Complexity: 4 / 5

### Ay 3 – Raporlama, güvenlik ve release hazırlığı
- Haftalık / aylık raporlar
- Grafikler ve istatistikler
- Hasta, bakıcı ve doktor rolleri için izin doğrulama
- Güvenlik ve loglama
- Bildirimler
- App store / play store hazırlığı
- Final testler

Importance toplam: 5 / 5
Complexity: 4 / 5

## 6. Öncelik sırası

1. Kullanıcı güvenliği ve veri koruma
2. Kullanıcı rolleri ve hasta erişim yönetimi
3. Hasta profili ve veri modeli
4. İlaç ve bakım takibi
5. Sıvı / idrar takibi
6. Raporlama ve grafikler
7. Bildirimler ve alarm sistemi
8. Release ve production hazırlığı

## 7. Son karar

En doğru yaklaşım şu şekildedir:
- merkezi veri tabanı kullanılmalı
- SQLite opsiyonel olarak kullanılabilir ama ana veri kayna değil
- Supabase önerilen platform
- güvenlik ve erişim kontrolü ilk aşamada öncelikli olmalı
- kullanıcı profilleri ayrı modellenmeli: hasta, bakıcı ve doktor

Bu plan, uygulanabilir ve güvenli bir hasta bakım takip sistemi kurmak için gerekli temel yapıyı verir.

## 8. Bir Sonraki Teknik Adımlar

**App Store yayınından önce:** KVKK/GDPR değerlendirmesi, Supabase Pro, iki adımlı giriş, kendi alan adıyla e-posta. Tam liste: [APP_STORE.md](APP_STORE.md).

**Sürüm 1.0.1:** günlük girişleri silme ve düzeltme, küçük adımlarla:

1. **Silme:** Günlük ekranında bir kayda dokununca, onay sorarak. Bugün, dün ve daha eski günlerin kayıtları için geçerlidir.
2. **Düzeltme:** aynı kayıt, kendi giriş penceresinde mevcut değerleriyle açılır.
3. İlaç dozlarında ayrıca düşünülmeli: silinen veya düzeltilen doz "Bekleyen" listesini ve çift doz riskini etkiler.

**Sonrasında, bu sırayla:**

1. **Telefondaki hatırlatıcılar** (bkz. 8.2). SQL gerektirmez.
2. **Hasta paylaşımı ve roller** (bkz. 8.1). SQL gerektirir; App Store incelemesi bitmeden başlanmaz.
3. **Kişiler arası bildirimler** (bkz. 8.2). Paylaşım tamamlanınca.
4. **Doktor web paneli** (bkz. 8.3). Paylaşım ve doktor rolü tamamlanınca.

**Diğer:** isteğe bağlı Face ID kilidi, günlük notlar ekranı (`daily_notes`), Android sürümü, integration testleri.

Eski sıvı hedefi, ilerleme çubukları ve "SIVI ALARMI" gibi uyarılar, tıbbi cihaz beyanını etkileyebileceği için eklenmeden önce değerlendirilmelidir.

### 8.1 Hasta paylaşımı ve roller

Amaç: aynı hastaya bakan kişilerin ortak hesap kullanmak yerine kendi hesaplarıyla girmesi.

**Mevcut durum**

| Parça | Durum |
|---|---|
| Bir hastaya birden fazla hesap bağlama (`patient_access`) | Veritabanında hazır |
| Hastayı yalnızca bağlı hesapların görmesi (RLS) | Hazır, kullanımda |
| Kaydı kimin girdiği (`logged_by`) | Saklanıyor, uygulamada gösterilmiyor |
| Roller (`patient`, `caregiver`, `doctor`, `admin`) | Veritabanında var; **yakın** rolü yok |
| Role göre yetki | Yok: hastaya bağlı herkes, doktor dahil, her şeyi okuyup değiştirebilir |
| Davet etme ve erişimi kaldırma ekranı | Yok |

**Önerilen roller** (henüz kesinleşmedi)

| Rol | Okuma, grafikler, PDF | Kayıt girme ve ilaç yönetimi | Kişi davet etme ve çıkarma |
|---|:---:|:---:|:---:|
| Hasta sahibi (hastayı ekleyen) | Evet | Evet | Evet |
| Bakıcı | Evet | Evet | Hayır |
| Yakın | Evet | Hayır | Hayır |
| Doktor | Evet | Hayır | Hayır |

**Yapılacaklar**

1. Yetkileri RLS politikalarında role göre ayırmak; yalnızca ekranda gizlemek yeterli değildir. Rol hesaba değil, hasta erişimine (`patient_access.role`) bağlı olmalı: aynı kişi bir hastanın bakıcısı, diğerinin yakını olabilir.
2. Kısa süreli ve tek kullanımlık davet kodu; katılan kişiyi görme, rolünü değiştirme ve çıkarma ekranı.
3. Kayıtlarda giren kişinin adını göstermek. Kullanıcılar şu an yalnızca kendi profilini okuyabilir (`profiles_select_self`).
4. Hesap silmeyi değiştirmek: şu an sahibin hesabı silinince hasta herkes için silinir. Önce sahiplik devri gerekir (bkz. HISTORY, `004`).
5. Başkasının kaydını düzeltme kuralını belirlemek: mevcut politikalar `logged_by = auth.uid()` ister.
6. Gizlilik politikasını ve App Privacy cevaplarını gözden geçirmek; paylaşımı KVKK/GDPR değerlendirmesine eklemek.
7. Eski build'lerin yeni kurallarla çalışmaya devam ettiğini test etmek.

### 8.2 Hatırlatıcılar ve bildirimler

Mevcut durum: başlanmadı.

**Aşama 1: Telefondaki hatırlatıcılar** (sunucu ve SQL gerekmez)

- İlaç saati geldiğinde hatırlatma; saatler İlaçlar sayfasındaki kayıtlardan alınır.
- "Bugün henüz kayıt girilmedi" hatırlatması, kullanıcının seçtiği saatte.
- Her tür ayrı açılıp kapatılabilir; bildirim izni ilk açılışta değil, kullanıcı özelliği açarken istenir.
- Doz bu telefonda verildi olarak kaydedildiyse o günkü hatırlatma iptal edilir.
- İlaç eklenince, düzenlenince, silinince ve çıkış yapılınca planlanan hatırlatmalar yenilenir.
- Sınır: telefon, dozun başka bir telefondan verildiğini bilemez. Bildirim metni bu yüzden "verilmedi" demez, yalnızca kontrol etmeyi hatırlatır.

**Aşama 2: Kişiler arası bildirimler** (8.1 tamamlanınca, sunucu gerekir)

- "08:00 dozu verildi" veya "Akşam dozu henüz kaydedilmedi".
- Apple Push Notification altyapısı, cihaz kayıtları ve zamanlanmış sunucu işi gerekir; yeni hizmet sağlayıcı eklenirse gizlilik politikası güncellenir.

**Her iki aşama için kurallar**

- Kilit ekranında hasta adı, ilaç adı veya ölçüm değeri gösterilmez; bunlar sağlık verisidir.
- Hatırlatıcılar kullanıcının girdiği saatlere dayanır. Ölçüm değerine veya "3 saattir sıvı girilmedi" gibi bir değerlendirmeye bağlı uyarılar bu kapsamda değildir (bkz. [APP_STORE.md](APP_STORE.md), tıbbi cihaz kuralı).

### 8.3 Doktor web paneli

Amaç: doktorun, kendisiyle paylaşılan tüm hastaları bilgisayardan, telefona uygulama kurmadan izleyebilmesi.

Mevcut durum: başlanmadı. Web sürümü var, ama bakıcı uygulamasının aynısıdır ve telefon ekranına göre tasarlanmıştır. Doktora şimdilik PDF özeti gönderilebilir.

**İlk sürüm**

- Hasta listesi: arama, son kayıt tarihi, yeni davetler
- Hasta sayfası: bilgiler, güncel ilaçlar, geniş ekrana uygun grafikler (7/30/90 gün ve seçilen tarih aralığı), günlük kayıtlar
- PDF indirme
- Bakıcının da görebildiği doktor notu (yeni tablo gerekir)

**Sonra değerlendirilecek:** ilaç planı için öneri (bakıcı onaylamadan değişmez), klinikteki birden fazla doktor, kayıtların dışa aktarılması.

**Erişim ve güvenlik**

- Doktor yalnızca hasta sahibinin davet ettiği hastaları görür; sahip erişimi istediği an kaldırabilir.
- Buradaki "panel" yönetici yetkisi anlamına gelmez: veritabanındaki `admin` rolü doktorlara verilmez. Mevcut `can_manage_patient_access` fonksiyonu doktora erişim yönetme yetkisi verir; panelden önce kaldırılmalıdır.
- İki adımlı giriş zorunlu, oturum süresi sınırlı olmalı; kimin hangi hastaya ne zaman baktığı kaydedilmeli.
- Doktorun kimliğinin doğrulanıp doğrulanmayacağı kararlaştırılmalı. İlk sürümde güven, sahibin kendi doktorunu davet etmesine dayanır.

**Başlamadan önce**

- 8.1 tamamlanmış ve rol yetkileri veritabanında test edilmiş olmalı.
- Hukuki değerlendirme: doktorun profesyonel kullanımı KVKK/GDPR sorumluluklarını ve tıbbi cihaz değerlendirmesini değiştirebilir. Risk puanı, uyarı veya değer yorumu bu değerlendirme olmadan eklenmez (bkz. [APP_STORE.md](APP_STORE.md)).
- Kendi alan adı (ör. ayrı bir panel adresi) ve Supabase Pro.
- Teknik karar: aynı Flutter projesinde geniş ekran görünümü veya ayrı bir web uygulaması. Öneri: hesaplamalar ve grafikler ortak kaldığı için önce Flutter ile başlamak.
- En az bir doktorla görüşüp hangi bilgilere gerçekten baktığını öğrenmek.

## 9. 9 Kategorili Günlük Takip Yeniden Tasarımı

Bakıcıların günlük bakımı tek bir tutarlı akışla kaydetmesi için uygulama yeniden tasarlandı:

- **Kategoriler**: İlaç, Beslenme, Sıvı Alımı, İdrar Çıkışı, Dışkılama, Fiziksel Aktivite, Zihinsel Aktivite, Sosyal Aktivite, Ateş/Nabız/Tansiyon.
- **Puanlama**: Her kategori 1-5 yıldız ile "ne kadar iyi geçti" şeklinde puanlanır (5 = çok iyi, 1 = reddetti/çok kötü). Vital bulgular da dahil tüm kategoriler yıldız alır; İlaç/Sıvı/İdrar ayrıca kendi klinik alanlarını (doz durumu, ml, idrar durumu) korur (idrarda miktar artık sorulmaz) — yıldız ve not bunlara ek olarak eklenmiştir, mevcut veriler kaybolmamıştır.
- **"Bugünü Kaydet" ekranı**: Hasta seçildikten sonra açılan tek ana ekran. 3x3'lük kategori grid'i (sabit sıra: İlaç, Ateş/Nabız/Tansiyon, Beslenme / Sıvı Alımı, İdrar Çıkışı, Dışkılama / Fiziksel, Zihinsel, Sosyal Aktivite), her kutu o gün kayıt yoksa boş+hatırlatma metni, kayıt varsa dolu yıldız+detay gösterir. Kutuya dokununca ilgili kategori giriş penceresi açılır.
- **Zaman damgası/sıfırlama**: Her kayıt gerçek `logged_at` zaman damgası taşır, hiçbir kayıt silinmez/üzerine yazılmaz. "Bugün" durumu salt okunur bir tarih filtresidir — gece yarısı otomatik olarak sıfırlanmış görünür, ayrı bir sıfırlama mantığı yoktur.
- **Alt gezinme çubuğu kaldırıldı**: Eski "Ana Sayfa / Günlük / Ekle / Raporlar" sekmeleri yerine üst çubukta geçmiş ve hasta değiştirme ikonları var; yer tutucu PDF ve "Doktorla paylaş" ikonları App Store hazırlığında kaldırıldı.
- **Görsel tasarım**: Sıcak krem arka plan (`#F6F2EA`), koyu ada yeşili vurgu rengi (`#2F6F5E`), Fraunces (başlık) + Figtree (gövde) yazı tipleri, her kategori için ayrı bir vurgu rengi. Tasarım önce bir HTML mockup (Artifact) üzerinde kullanıcıyla birlikte defalarca yinelenip onaylandı, sonra gerçek Flutter koduna geçirildi. Tam renk paleti, kategori/ikon eşlemesi ve mockup linki için bkz. [DESIGN.md](DESIGN.md).
- **Bilinçli kapsam dışı bırakmalar**: Eski Ana Sayfa'daki sıvı/idrar hedef ayarı, ilerleme çubukları, "SIVI ALARMI" banner'ının bu tasarımda karşılığı yok. Hasta düzenleme ve raporlar sonradan eklendi.
- **Yayına alma sonrası düzeltmeler**: İlk redesign push'undan sonra GitHub Pages'te canlı test edilince iki hata bulundu ve ayrı bir commit'te düzeltildi — AppBar'ların beyaz kalması (tema eksikliği) ve kategori grid'inin bazı ekran boyutlarında sığmaması (`childAspectRatio` yerine sabit `mainAxisExtent`'e geçildi). Detaylar [HISTORY.md](HISTORY.md)'de.
