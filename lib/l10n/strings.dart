import 'package:flutter/material.dart';

/// Languages the app ships with.
enum AppLang { en, ar }

/// Current language, observable so the whole app can rebuild on change.
final ValueNotifier<AppLang> appLanguage = ValueNotifier<AppLang>(AppLang.en);

/// Lightweight string table.
///
/// English is the source language: [S.t] returns its argument unchanged in
/// English and looks the phrase up in Arabic otherwise. Keeping the English
/// text inline in the widgets means a missing translation degrades to readable
/// English instead of a blank label.
class S {
  static AppLang get lang => appLanguage.value;
  static bool get isArabic => lang == AppLang.ar;
  static Locale get locale => Locale(isArabic ? 'ar' : 'en');

  static void set(AppLang value) {
    if (appLanguage.value != value) appLanguage.value = value;
  }

  static AppLang fromCode(String? code) =>
      code == 'ar' ? AppLang.ar : AppLang.en;

  static String code(AppLang value) => value == AppLang.ar ? 'ar' : 'en';

  static String t(String english) {
    if (!isArabic) return english;
    return _ar[english] ?? english;
  }

  // --- dynamic phrases -----------------------------------------------------

  static String entries(int n) => isArabic
      ? '$n ${n == 1 ? 'مدخل' : 'مدخلات'}'
      : '$n ${_plural(n, 'entry', 'entries')}';

  static String transactions(int n) => isArabic
      ? '$n ${n == 1 ? 'معاملة' : 'معاملات'}'
      : '$n ${_plural(n, 'transaction', 'transactions')}';

  static String categories(int n) => isArabic
      ? '$n ${n == 1 ? 'فئة' : 'فئات'}'
      : '$n ${_plural(n, 'category', 'categories')}';

  static String times(int n) => isArabic
      ? '$n ${n == 1 ? 'مرة' : 'مرات'}'
      : '$n ${_plural(n, 'time', 'times')}';

  static String records(int n) => isArabic
      ? '$n ${n == 1 ? 'سجل' : 'سجلات'}'
      : '$n ${_plural(n, 'record', 'records')}';

  static String deposited(String amount) =>
      isArabic ? 'تم إيداع $amount' : 'Deposited $amount';

  static String withdrew(String amount) =>
      isArabic ? 'تم سحب $amount' : 'Withdrew $amount';

  static String onlyAvailable(String amount) =>
      isArabic ? 'المتاح فقط $amount' : 'Only $amount available';

  static String deleted(String name) =>
      isArabic ? 'تم حذف $name' : '$name deleted';

  static String budgetPercent(int percent) => isArabic
      ? 'استخدمت $percent٪ من ميزانية هذا الشهر'
      : "You've used $percent% of this month's budget";

  static String retryIn(int seconds) =>
      isArabic ? 'حاول بعد $seconds ثانية' : 'Try again in $seconds s';

  /// Arabic does not tolerate letter spacing: it visually breaks the joins
  /// between letters. Returns 0 for Arabic, the requested value otherwise.
  static double tracking(double value) => isArabic ? 0 : value;

  /// Short weekday + `d/m`, e.g. `Fri, 30/10` or `الجمعة، ٣٠/١٠`.
  static String dateLabel(DateTime date) =>
      '${weekdayShort(date)}, ${date.day}/${date.month}';

  static String weekdayShort(DateTime date) =>
      (isArabic ? _arDays : _enDays)[date.weekday % 7];

  static String timeLabel(DateTime date) =>
      '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

  static const List<String> _enDays = [
    'Sun',
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
  ];

  static const List<String> _arDays = [
    'الأحد',
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
  ];

  static String _plural(int n, String one, String many) => n == 1 ? one : many;

  static const Map<String, String> _ar = {
    // Common ------------------------------------------------------------------
    'Overview': 'نظرة عامة',
    'Transactions': 'المعاملات',
    'Insights': 'التحليلات',
    'Settings': 'الإعدادات',
    'Back': 'رجوع',
    'Cancel': 'إلغاء',
    'Close': 'إغلاق',
    'Add': 'إضافة',
    'Save changes': 'حفظ التغييرات',
    'Delete': 'حذف',
    'Clear': 'مسح',
    'Required': 'مطلوب',
    'Invalid number': 'رقم غير صالح',
    'Must be greater than 0': 'يجب أن يكون أكبر من صفر',
    'No profile data': 'لا توجد بيانات',
    'stored on device': 'محفوظ على الجهاز',
    'LOCAL': 'محلي',
    'recurring': 'متكرر',
    'One-time': 'لمرة واحدة',
    'Recurring': 'متكرر',
    'Month': 'هذا الشهر',

    // Home --------------------------------------------------------------------
    'AVAILABLE BALANCE': 'الرصيد المتاح',
    'BUDGET USED': 'الميزانية المستخدمة',
    'SALARY': 'الراتب',
    'SPENT': 'المصروف',
    'SAVED': 'المدخر',
    'Recent': 'الأخيرة',
    'View all': 'عرض الكل',
    'No expenses yet': 'لا توجد مصروفات بعد',
    'QUICK ADD': 'إضافة سريعة',
    'Add expense': 'إضافة مصروف',
    'One-time purchase': 'عملية لمرة واحدة',
    'Monthly expense': 'مصروف شهري',
    'Daily amount × days': 'مبلغ يومي × أيام',
    'Manage savings': 'إدارة المدخرات',
    'Deposit or withdraw': 'إيداع أو سحب',
    'Reason': 'السبب',
    'Amount': 'المبلغ',
    'Daily amount': 'المبلغ اليومي',
    'Number of days': 'عدد الأيام',
    'Total': 'الإجمالي',
    'Savings': 'المدخرات',
    'Current savings': 'المدخرات الحالية',
    'Deposit': 'إيداع',
    'Withdraw': 'سحب',
    'Amount exceeds available balance': 'المبلغ يتجاوز الرصيد المتاح',
    'Total exceeds available balance': 'الإجمالي يتجاوز الرصيد المتاح',
    'Insufficient savings': 'المدخرات غير كافية',

    // Budget alert ------------------------------------------------------------
    'BUDGET': 'الميزانية',
    'This month': 'هذا الشهر',
    'Left this month': 'المتبقي هذا الشهر',
    "This month's budget is fully used": 'تم استهلاك ميزانية هذا الشهر بالكامل',
    'You are close to your monthly budget': 'أنت قريب من ميزانية الشهر',
    'On track': 'على المسار',

    // Transactions ------------------------------------------------------------
    'TOTAL SPENT': 'إجمالي المصروف',
    'History': 'السجل',
    'Swipe left to delete': 'اسحب لليسار للحذف',
    'No expenses recorded yet': 'لا توجد مصروفات مسجلة بعد',
    'Add one from the overview screen': 'أضف واحداً من الشاشة الرئيسية',
    'Clear all transactions': 'مسح كل المعاملات',
    'This deletes every expense record stored on this device. It cannot be undone.':
        'سيحذف هذا كل سجلات المصروفات على هذا الجهاز ولا يمكن التراجع.',
    'All transactions cleared': 'تم مسح كل المعاملات',
    'Clear all': 'مسح الكل',

    // Insights ----------------------------------------------------------------
    'Top category': 'أعلى فئة',
    'Average': 'المتوسط',
    'By category': 'حسب الفئة',
    'Most frequent': 'الأكثر تكراراً',
    'TOP': 'الأعلى',
    'No expenses recorded yet.': 'لا توجد مصروفات مسجلة بعد.',
    'Insights appear once you add an expense': 'تظهر التحليلات بعد إضافة مصروف',

    // Settings ----------------------------------------------------------------
    'PROFILE': 'الملف الشخصي',
    'Username': 'اسم المستخدم',
    'Monthly salary': 'الراتب الشهري',
    'Tap to change photo': 'اضغط لتغيير الصورة',
    'At least 3 characters': '٣ أحرف على الأقل',
    'Enter a valid number': 'أدخل رقماً صالحاً',
    'PREFERENCES': 'التفضيلات',
    'Currency': 'العملة',
    'Symbol': 'الرمز',
    'Before amount': 'قبل المبلغ',
    'After amount': 'بعد المبلغ',
    'Language': 'اللغة',
    'English': 'الإنجليزية',
    'Arabic': 'العربية',
    'Monthly budget': 'الميزانية الشهرية',
    'Leave 0 to use your salary': 'اتركها ٠ لاستخدام الراتب',
    'SECURITY': 'الأمان',
    'PIN lock': 'قفل PIN',
    'Set a PIN': 'تعيين رمز',
    'Change PIN': 'تغيير الرمز',
    'Remove PIN': 'إزالة الرمز',
    'Enter a PIN of 4 to 8 digits': 'أدخل رمزاً من ٤ إلى ٨ أرقام',
    'PINs do not match': 'الرمزان غير متطابقين',
    'PIN': 'الرمز',
    'Confirm PIN': 'تأكيد الرمز',
    'PIN updated': 'تم تحديث الرمز',
    'PIN removed': 'تمت إزالة الرمز',
    'Save': 'حفظ',
    'You will no longer be asked for a PIN when opening the app.':
        'لن يُطلب منك رمز عند فتح التطبيق.',
    'This will replace the data on this device. Continue?':
        'سيستبدل هذا بيانات هذا الجهاز. هل تريد المتابعة؟',
    'PIN lock requires a PIN of 4 to 8 digits':
        'قفل PIN يحتاج رمزاً من ٤ إلى ٨ أرقام',
    'BACKUP': 'النسخ الاحتياطي',
    'Export backup': 'تصدير نسخة احتياطية',
    'Import backup': 'استيراد نسخة احتياطية',
    'Saves profile, expenses and savings as a JSON file.':
        'يحفظ الملف الشخصي والمصروفات والمدخرات في ملف JSON.',
    'Restores a backup file and replaces the data on this device.':
        'يستعيد ملف نسخة احتياطية ويستبدل البيانات على هذا الجهاز.',
    'Backup imported': 'تم استيراد النسخة الاحتياطية',
    'That file is not a valid backup': 'هذا الملف ليس نسخة احتياطية صالحة',
    'Ready to share': 'جاهز للمشاركة',
    'DATA': 'البيانات',
    'Clear all data': 'مسح كل البيانات',
    'This permanently deletes your salary, expenses and savings from this device.':
        'سيحذف هذا نهائياً راتبك ومصروفاتك ومدخراتك من هذا الجهاز.',
    'Your PIN and language stay as they are.': 'يبقى رمزك ولغتك كما هما.',
    'Everything stays on this device. No account needed.':
        'كل شيء يبقى على هذا الجهاز. لا حاجة لحساب.',
    'Version': 'الإصدار',

    // Lock --------------------------------------------------------------------
    'Enter your PIN': 'أدخل رمزك',
    'Unlock': 'فتح',
    'Wrong PIN': 'رمز خاطئ',
    'Too many attempts': 'محاولات كثيرة جداً',
    'Money Savers': 'مدخر المال',
  };
}
