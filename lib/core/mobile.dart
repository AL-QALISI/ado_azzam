/// صيغة واحدة لطلب الرمز والتحقق والطلب كضيف.
String? mobileE164(String input, String countries) {
  final value = input
      .replaceAllMapped(RegExp('[٠-٩۰-۹]'), (m) => (m[0]!.codeUnitAt(0) & 15).toString())
      .replaceAll(RegExp(r'[\s()\-]'), '');
  if (countries != 'sa' && RegExp(r'^(?:(?:\+|00)?967|0)?7[0-9]{8}$').hasMatch(value)) {
    return '+967${value.substring(value.length - 9)}';
  }
  if (countries != 'ye' && RegExp(r'^(?:(?:\+|00)?966|0)?5[0-9]{8}$').hasMatch(value)) {
    return '+966${value.substring(value.length - 9)}';
  }
  return null;
}
