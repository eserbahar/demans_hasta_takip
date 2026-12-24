# App Store ve TestFlight

App Store Connect'te girilen bilgiler, verilen cevaplar ve nedenleri. Bir sonraki sürümde veya Apple soru sorduğunda buradan devam edin. Bu depo herkese açıktır: test hesabının e-postası, şifresi, telefon numarası ve anahtarlar buraya **yazılmaz**.

## Durum

| | |
|---|---|
| Sürüm | 1.0.0, build 5 (kod: `8b536a8`) |
| Gönderim | 24 Aralık 2026, 12:16 (Türkiye saati) |
| Son bilinen durum | Waiting for Review (24 Aralık 2026) |
| Yayın şekli | **Manually release**: onaydan sonra elle yayınlanır |
| Bundle ID / Apple ID / SKU | `com.eserbahar.demanstakip` / `6850680989` / `demanstakip` |

### TestFlight derlemeleri

| Build | Durum | Not |
|---|---|---|
| 1, 3, 4 | Süresi elle sonlandırıldı | 3 ve 4, miktarsız idrar kayıtlarını doğru gösteremez |
| 2 | Codemagic'te iptal edildi | TestFlight'a yüklenmedi |
| 5 | Etkin, incelemede | `internal` ve `external` grupları |

## Uygulama bilgileri

| Alan | Değer |
|---|---|
| Ad | Demans Takip |
| Alt başlık | Hasta bakımı günlüğü |
| Ana dil | Türkçe |
| Kategori | Medical (birincil), Health & Fitness (ikincil) |
| Content Rights | Üçüncü taraf içeriği yok |
| Lisans | Apple'ın standart lisans sözleşmesi |
| Copyright | 2026 Eser Bahar |
| Destek URL'si | https://eserbahar.github.io/demans_hasta_takip/support.html |
| Gizlilik politikası URL'si | https://eserbahar.github.io/demans_hasta_takip/privacy.html |
| Pazarlama URL'si, üst görsel | Boş (isteğe bağlı) |
| Fiyat | Ücretsiz |
| Ülkeler | Yalnızca Türkiye |

### Tanıtım metni (en fazla 170 karakter)

```text
İlaç, beslenme, sıvı, tansiyon ve aktiviteleri birkaç dokunuşla kaydedin. Grafiklerle zaman içindeki değişimi görün, doktor için PDF özeti hazırlayın.
```

### Açıklama

```text
Demans Takip, demans hastalarına bakan aile üyeleri ve bakıcılar için hazırlanmış bir günlük bakım defteridir.

NELERİ KAYDEDEBİLİRSİNİZ?
• İlaçlar: saatler, doz, aç/tok bilgisi ve verilen dozlar
• Ateş, nabız ve tansiyon
• Beslenme ve sıvı alımı
• İdrar ve dışkılama
• Fiziksel, zihinsel ve sosyal aktiviteler

GELİŞMELERİ TAKİP EDİN
• Günün tüm kayıtlarını tek ekranda görün
• Son 7, 30 veya 90 günü grafiklerle inceleyin
• Doktor görüşmesi için PDF özeti oluşturup paylaşın

HASTA BİLGİLERİ ELİNİZİN ALTINDA
• Rahatsızlıklar, kan grubu ve notlar
• Acil durumda aranacak kişiyi tek dokunuşla arama

GİZLİLİK
• Reklam ve izleme yok
• Hesabınızı uygulama içinden silebilirsiniz

Demans Takip yalnızca kayıt tutar. Tıbbi tavsiye, teşhis veya tedavi sağlamaz. Tedaviyle ilgili kararlardan önce doktorunuza danışın.
```

### Anahtar kelimeler

Sınır 100 **bayt**tır; Türkçe harfler iki bayt sayılır. Şu an 99 bayt:

```text
alzheimer,bakıcı,hasta,bakım,ilaç,tansiyon,nabız,yaşlı,sağlık,sıvı,beslenme,doktor,rapor
```

### Ekran görüntüleri

[docs/appstore](docs/appstore) klasöründe, 1206 × 2622 piksel ("iPhone with Dynamic Island, medium display"). Kurgusal hasta ve etken madde adları kullanılır; marka adı kullanılmaz. iPhone Duo, iPad ve Apple Watch boş bırakıldı, çünkü uygulama yalnızca iPhone içindir.

1. Günlük bakımı tek ekranda takip edin
2. Hangi ilaç verildi, hangisi bekliyor?
3. Birkaç dokunuşla kolay kayıt
4. Zaman içindeki değişimi grafiklerle görün
5. Günün tüm kayıtları bir arada
6. Doktor görüşmesi için PDF özeti

## App Privacy cevapları

Veri toplanıyor: **Evet**. Her tür için aynı cevap: yalnızca **App Functionality**, kimlikle **ilişkili**, izleme için **kullanılmıyor**.

| Grup | Tür | Neden |
|---|---|---|
| Contact Info | Name | Kullanıcı, hasta, acil kişi |
| Contact Info | Email Address | Giriş |
| Contact Info | Phone Number | Acil kişi |
| Health & Fitness | Health | İlaç, vital bulgu, beslenme, rahatsızlıklar |
| Health & Fitness | Fitness | Fiziksel aktivite süresi |
| User Content | Other User Content | Notlar |
| Identifiers | User ID | Kaydı giren hesap |

Analiz, reklam veya yeni bir veri türü eklenirse bu cevaplar **ve** [gizlilik politikası](web/privacy.html) birlikte güncellenmelidir.

## Yaş sınırı

- Özellikler, yetişkin temaları, cinsellik, şiddet ve kumar sorularının tümü **No / None**.
- **Medical or Treatment Information: None** ve **Health or Wellness Topics: No.** Apple'ın tanımı teşhis, yönlendirme veya öneri *sunan* içeriktir; uygulama yalnızca girileni saklar.
- Hesaplanan sınır 4+, elle **18+** yapıldı: gizlilik politikası uygulamanın 18 yaş altına yönelik olmadığını söyler. Biri değişirse diğeri de değişmelidir.

## App Compliance

| Başlık | Cevap | Not |
|---|---|---|
| Regulated Medical Device | **No** | Aşağıdaki kurala bakın |
| Digital Services Act | **No**: tacir değil veya AB'de dağıtım yok | AB ülkesi eklenir, uygulamadan gelir elde edilir veya şirket üzerinden yayınlanırsa yeniden değerlendirin |
| Çin (iki satır) | Dolduruldu | Uygulama Çin'de sunulmuyor |

**"No" cevabını geçerli tutan kural:** uygulama kaydeder, ortalama alır ve gösterir; **değerlendirmez**. Aşağıdakiler eklenmeden önce tıbbi cihaz beyanı, yaş sınırı soruları ve App Store metinleri yeniden değerlendirilmelidir:

- yüksek/düşük değer uyarıları
- normal aralıklar veya "iyi/kötü" anlamına gelen renkler
- doz veya tedavi önerileri

## İnceleme bilgileri

- **Sign-in required:** paylaşılan test hesabı. Şifresi yalnızca App Store Connect'te durur; inceleme sürerken değiştirilmez.
- **Encryption:** yalnızca standart şifreleme (HTTPS).
- **Notes:**

```text
This app helps caregivers of people with dementia log daily care: medication, meals, fluids, toilet visits, vital signs and activities. The interface is in Turkish.

How to test: sign in with the account provided. If the account has one patient, their day opens directly; otherwise select a patient from the list. Tap any of the nine tiles, fill in the fields marked with a red * and save the entry ("Kaydet" or "Ekle").

Medication: tap "İlaç", then "İlaçları Yönet" to add, edit or remove medicines and their times.

Reports: the clock icon at the top right shows the entries of a day ("Günlük") and charts for the last 7, 30 or 90 days ("Genel Bakış"). "PDF olarak paylaş" creates a PDF on the device and opens the share sheet.

Account: new users can sign up in the app with an email code. To see the account page or delete an account, tap the people icon at the top right, then the account icon ("Hesabım"). Please do not delete the provided test account; create a new one to test deletion.

The app only records information. It does not give medical advice or a diagnosis. All data in the test account is fictional.
```

### Beta App Description (TestFlight)

```text
Demans Takip helps people who care for someone with dementia record daily care: medication, meals, fluids, blood pressure and activities. It also shows charts over time and can create a PDF summary for the doctor.

The app is currently available in Turkish only.

Please do not enter real patient information. Use test data only.
```

### Test hesabının verileri

[supabase/demo/demo_data.sql](supabase/demo/demo_data.sql) test hesabına iki kurgusal hasta (Fatma Yılmaz, Mehmet Kaya) ve 90 günlük kayıt ekler. Her gönderimden hemen önce yeniden çalıştırın: tarihler bugüne gelir ve yalnızca bu iki hasta yenilenir. Çalıştırmadan önce dosyadaki `TEST_HESABI_E_POSTASI` yerine gerçek adresi yazın, ama commit etmeyin.

[remove_other_test_patients.sql](supabase/demo/remove_other_test_patients.sql) test hesabındaki diğer hastaları **kalıcı olarak** siler.

## İnceleme sürerken

- Build 5, web sürümü ve incelemeyi yapan kişi **aynı veritabanını** kullanır. Yeni bir build yüklemek incelemeyi etkilemez, ama build 5'i bozabilecek bir SQL çalıştırılmamalıdır.
- Apple'ın soruları **App Review** sayfasında cevaplanır.
- Reddedilirse: sorunu düzeltin, yeni build'i seçip yeniden gönderin.

## Onaydan sonra, yayından önce

- [ ] KVKK/GDPR hukuki değerlendirmesi. Özellikle: veritabanı İrlanda'da olduğu için yurt dışına aktarım ve standart sözleşme, VERBİS, başkası adına girilen sağlık verisinde onay, Supabase ile veri işleme sözleşmesi
- [ ] Supabase Pro (günlük yedek; ücretsiz planda proje duraklatılabilir). Sonra "Leaked password protection" açılabilir
- [ ] Supabase, GitHub, Gmail, Apple ve Codemagic için iki adımlı giriş
- [ ] Kendi alan adı, e-posta servisi ve iletişim adresi (şu an Gmail)

## Sonraki sürüm

1. `pubspec.yaml` içindeki `version` değerini artırın (ör. `1.0.1+1`). 1.0.0 onaylandıktan sonra aynı sürüm numarasıyla güncelleme gönderilemez. Build numarasını Codemagic verir.
2. Gerekiyorsa önce SQL migration'ı çalıştırın; eski build'in çalışmaya devam ettiğini kontrol edin.
3. `main` dalından Codemagic derlemesini başlatın ve doğru commit'i kontrol edin.
4. TestFlight'ta deneyin, App Store Connect'te yeni sürüm açın ve build'i seçin.
5. Ekranlar değiştiyse ekran görüntülerini ve bu dosyayı güncelleyin.
