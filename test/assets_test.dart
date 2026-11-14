// يفشل إن لم تُعلن ملفات الترجمة والخط في pubspec.yaml (بدونها ينهار التطبيق عند الفتح لأن main.dart يقرأها).
import 'package:abu_azzam/i18n/strings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ملفات الترجمة محزومة مع التطبيق ويقرؤها StringsBundle.load', () async {
    final b = await StringsBundle.load();
    expect(b.ar['nav.home'], 'الرئيسية');
    expect(b.en['nav.home'], 'Home');
  });

  test('خط Cairo محزوم مع التطبيق', () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    expect(manifest.listAssets(), containsAll(['assets/lang/ar.json', 'assets/lang/en.json', 'assets/fonts/Cairo-Regular.ttf']));
  });
}
