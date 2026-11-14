// شارات بطاقة المنتج: قراءة store/config.badges (مخصصة، غائبة، لون غير صالح)،
// وشريط «جديد» المائل في زاوية البداية بالعربية (يمين) والإنجليزية (يسار)، و«pill» عند طلبه.
import 'package:abu_azzam/data/models.dart';
import 'package:abu_azzam/ui/widgets/product_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fixtures.dart';
import 'support/harness.dart';

Map<String, Object> _configWith(Object? badges) {
  final c = Map<String, Object?>.from(configJson['config']! as Map);
  if (badges == null) {
    c.remove('badges');
  } else {
    c['badges'] = badges;
  }
  return {'ok': true, 'config': c};
}

Finder get _ribbon => find.byKey(const Key('ribbon-badge'));

Rect _shoeCard(WidgetTester tester) => tester.getRect(find.ancestor(of: _ribbon, matching: find.byType(ProductGridCard)));

Color? _ribbonColor(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(find.descendant(of: _ribbon, matching: find.byType(DecoratedBox)).first);
  return (box.decoration as BoxDecoration).color;
}

void main() {
  group('StoreConfig.badges', () {
    test('قيم مخصصة من الخادم', () {
      final c = StoreConfig.fromJson({
        'badges': {
          'new': {'bg': '#1565C0', 'fg': '#FFEB3B', 'style': 'pill'},
          'discount': {'bg': '#000000', 'fg': '#ffffff'},
          'best': {'bg': '#80112233', 'fg': '#123'},
        },
      });
      expect(c.badges.newBadge.bg, const Color(0xFF1565C0));
      expect(c.badges.newBadge.fg, const Color(0xFFFFEB3B));
      expect(c.badges.newBadge.style, BadgeShape.pill);
      expect(c.badges.discount.bg, const Color(0xFF000000));
      expect(c.badges.discount.fg, const Color(0xFFFFFFFF));
      expect(c.badges.best.bg, const Color(0x80112233));
      expect(c.badges.best.fg, const Color(0xFF112233));
    });

    test('الحقل غائب ⇒ الافتراضي (جديد شريط أحمر، خصم أصفر، الأكثر مبيعاً نعناعي)', () {
      final c = StoreConfig.fromJson({'currency': 'ر.س'});
      expect(c.badges.newBadge.bg, const Color(0xFFD32F2F));
      expect(c.badges.newBadge.fg, const Color(0xFFFFFFFF));
      expect(c.badges.newBadge.style, BadgeShape.ribbon);
      expect(c.badges.discount.bg, const Color(0xFFF6C453));
      expect(c.badges.discount.fg, const Color(0xFF1F3A56));
      expect(c.badges.discount.style, BadgeShape.pill);
      expect(c.badges.best.bg, const Color(0xFFBFE3D0));
      expect(c.badges.best.fg, const Color(0xFF1F3A56));
      expect(const StoreConfig().badges.newBadge.style, BadgeShape.ribbon);
    });

    test('لون غير صالح يُتجاهل حقله وحده، والباقي كما أُرسل', () {
      final c = StoreConfig.fromJson({
        'badges': {
          'new': {'bg': 'red', 'fg': '#00FF00', 'style': 'zigzag'},
          'discount': {'bg': '#12345', 'fg': 7},
          'best': 'خطأ',
        },
      });
      expect(c.badges.newBadge.bg, const Color(0xFFD32F2F)); // «red» ليس سداسياً
      expect(c.badges.newBadge.fg, const Color(0xFF00FF00));
      expect(c.badges.newBadge.style, BadgeShape.ribbon); // شكل غير معروف ⇒ الافتراضي
      expect(c.badges.discount.bg, const Color(0xFFF6C453)); // 5 خانات
      expect(c.badges.discount.fg, const Color(0xFF1F3A56)); // ليس نصاً
      expect(c.badges.best.bg, const Color(0xFFBFE3D0)); // ليس كائناً
      expect(parseHexColor('#GGGGGG'), isNull);
      expect(parseHexColor(''), isNull);
    });
  });

  group('شريط «جديد» على بطاقة المنتج', () {
    testWidgets('بالعربية: في الزاوية العلوية اليمنى، بالأحمر الافتراضي، والخصم ينتقل لأسفل الصورة', (tester) async {
      final fake = FakeStore()..overrides['store/config'] = _configWith(null);
      await pumpStoreApp(tester, lang: 'ar', store: fake);
      expect(_ribbon, findsOneWidget); // الحذاء جديد؛ الحقيبة ليست جديدة
      expect(find.descendant(of: _ribbon, matching: find.text('جديد')), findsOneWidget);
      final card = _shoeCard(tester);
      final c = tester.getCenter(_ribbon);
      expect(card.right - c.dx, lessThan(30));
      expect(c.dy - card.top, lessThan(30));
      expect(_ribbonColor(tester), const Color(0xFFD32F2F));
      // شارة الخصم لم تعد في الزاوية العلوية
      final pill = tester.getRect(find.ancestor(of: find.text('-20%').first, matching: find.byKey(const Key('pill-badges'))).first);
      expect(pill.top - card.top, greaterThan(60));
    });

    testWidgets('بالإنجليزية: في الزاوية العلوية اليسرى وعليه New', (tester) async {
      await pumpStoreApp(tester, lang: 'en');
      expect(find.descendant(of: _ribbon, matching: find.text('New')), findsOneWidget);
      final card = _shoeCard(tester);
      final c = tester.getCenter(_ribbon);
      expect(c.dx - card.left, lessThan(30));
      expect(c.dy - card.top, lessThan(30));
    });

    testWidgets('ألوان مخصصة من الخادم تصل للشريط', (tester) async {
      final fake = FakeStore()
        ..overrides['store/config'] = _configWith({
          'new': {'bg': '#2E7D32', 'fg': '#FFFFFF', 'style': 'ribbon'},
        });
      await pumpStoreApp(tester, lang: 'ar', store: fake);
      expect(_ribbonColor(tester), const Color(0xFF2E7D32));
    });

    testWidgets('style: pill ⇒ لا شريط، و«جديد» شارة صغيرة أعلى الصورة', (tester) async {
      final fake = FakeStore()
        ..overrides['store/config'] = _configWith({
          'new': {'bg': '#D32F2F', 'fg': '#FFFFFF', 'style': 'pill'},
        });
      await pumpStoreApp(tester, lang: 'ar', store: fake);
      expect(_ribbon, findsNothing);
      final pills = find.ancestor(of: find.text('جديد'), matching: find.byKey(const Key('pill-badges')));
      expect(pills, findsOneWidget);
      final card = tester.getRect(find.ancestor(of: pills, matching: find.byType(ProductGridCard)));
      expect(tester.getRect(pills).top - card.top, lessThan(10));
    });
  });
}
