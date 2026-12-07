import '../../core/network/api_exception.dart';

String taskErrorMessage(Object? error) {
  if (error is ApiException) {
    if (error.isNotFound) return 'Görev bulunamadı.';
    if (error.isServerError) {
      return 'Beklenmedik bir hata oluştu. Lütfen tekrar deneyin.';
    }
    // Laravel politika reddi kodsuz ve İngilizce gelir.
    if (error.isForbidden && error.code == null) {
      return 'Bu işlem için yetkiniz yok.';
    }
    // 422 iş kuralları backend tarafından Türkçe açıklanır.
    return error.userMessage;
  }
  if (error is NetworkException) return error.userMessage;
  return 'Beklenmedik bir hata oluştu. Lütfen tekrar deneyin.';
}

String? taskFieldError(Object? error, String field) =>
    error is ApiException && error.isValidation ? error.fieldError(field) : null;
