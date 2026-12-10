abstract final class ErrorMessages {
  static const network = 'اتصال به اینترنت برقرار نیست. اتصال خود را بررسی کنید و دوباره تلاش کنید.';
  static const timeout = 'پاسخ سرور طول کشید. لطفاً دوباره تلاش کنید.';
  static const cancelled = 'درخواست لغو شد.';
  static const parse = 'پاسخ نامعتبری از سرور دریافت شد.';
  static const server = 'خطایی در سرور رخ داد. لطفاً کمی بعد دوباره تلاش کنید.';
  static const unknown = 'خطایی رخ داد. لطفاً دوباره تلاش کنید.';
  static const sessionExpired = 'نشست شما به پایان رسید. لطفاً دوباره وارد شوید.';
  static const insecureConnection = 'اتصال امن به سرور برقرار نشد.';
  static const proxyDetected =
      'اتصال شما از طریق پروکسی یا ابزار شنود عبور می‌کند و امن نیست. تنظیمات پروکسی را خاموش کنید و دوباره تلاش کنید.';
  static const notConfigured = 'نشانی سرور تنظیم نشده است. برنامه را با API_BASE_URL بسازید.';

  static String forStatus(int? status) {
    if (status == null) return unknown;
    if (status == 401) return sessionExpired;
    if (status == 403) return 'اجازهٔ انجام این کار را ندارید.';
    if (status == 404) return 'موردی پیدا نشد.';
    if (status == 409) return 'این درخواست با وضعیت فعلی هم‌خوانی ندارد.';
    if (status == 413) return 'حجم فایل یا درخواست بیش از حد مجاز است.';
    if (status == 422) return 'اطلاعات ارسال‌شده معتبر نیست.';
    if (status == 429) return 'تعداد درخواست‌ها بیش از حد مجاز است. کمی بعد تلاش کنید.';
    if (status == 503) return 'سامانه موقتاً در دسترس نیست. لطفاً بعداً مراجعه کنید.';
    if (status >= 500) return server;
    return unknown;
  }
}
