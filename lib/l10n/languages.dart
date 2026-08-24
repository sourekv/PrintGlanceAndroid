class AppLanguage {
  final String code;
  final String nativeName; // Rodný název jazyka

  const AppLanguage({
    required this.code,
    required this.nativeName,
  });
}

const List<AppLanguage> supportedLanguages = [
  AppLanguage(code: 'cs', nativeName: 'Čeština'),
  AppLanguage(code: 'en', nativeName: 'English'),
];
