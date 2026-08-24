class AppLanguage {
  final String code;
  final String nameKey;

  const AppLanguage({
    required this.code,
    required this.nameKey,
  });
}

// TADY JE JEDINÉ MÍSTO, KDE BUDOU PŘIBÝVAT NOVÉ JAZYKY
const List<AppLanguage> supportedLanguages = [
  AppLanguage(code: 'cs', nameKey: 'lang_cs'),
  AppLanguage(code: 'en', nameKey: 'lang_en'),
  // Až budeš chtít přidat němčinu, jen připíšeš: AppLanguage(code: 'de', nameKey: 'lang_de'),
];
