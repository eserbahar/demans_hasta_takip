import 'package:supabase_flutter/supabase_flutter.dart';

/// User-facing Turkish message for a failed account request.
String authErrorMessage(Object error) {
  if (error is PostgrestException) {
    return 'İşlem tamamlanamadı. Lütfen daha sonra tekrar deneyin.';
  }
  if (error is! AuthException || error is AuthRetryableFetchException) {
    return 'Bağlantı kurulamadı. İnternetinizi kontrol edip tekrar deneyin.';
  }
  return switch (error.code) {
    'invalid_credentials' => 'E-posta veya şifre hatalı.',
    'email_not_confirmed' => 'E-posta adresiniz henüz doğrulanmadı.',
    'user_already_exists' || 'email_exists' => alreadyRegisteredMessage,
    'weak_password' => 'Bu şifre çok zayıf. Daha uzun ve tahmin edilmesi zor bir şifre seçin.',
    'same_password' => 'Yeni şifre eskisinden farklı olmalı.',
    'email_address_invalid' || 'validation_failed' => 'Geçerli bir e-posta adresi girin.',
    'email_address_not_authorized' => 'Bu adrese şu anda doğrulama e-postası gönderilemiyor.',
    'over_email_send_rate_limit' ||
    'over_request_rate_limit' => 'Çok fazla deneme yapıldı. Lütfen biraz bekleyip tekrar deneyin.',
    'otp_expired' => 'Kod hatalı veya süresi dolmuş.',
    'signup_disabled' => 'Yeni hesap oluşturma şu anda kapalı.',
    _ => 'İşlem tamamlanamadı: ${error.message}',
  };
}

const alreadyRegisteredMessage = 'Bu e-posta ile zaten bir hesap var. Giriş yapmayı deneyin.';
