// شريط «جديد» مع خط الجوال 200% (textScaleFactor = 2): النص لا يخرج من الشريط.
import 'package:abu_azzam/ui/widgets/ribbon_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

Finder get _ribbon => find.byKey(const Key('ribbon-badge'));

/// يتحقق أن نص الشريط بتكبير ≤ 1.3، وأن حجمه المرسوم بعد FittedBox داخل الشريط (96×18) بلا قص
void _expectInside(WidgetTester tester) {
  final para = tester.renderObject<RenderParagraph>(find.descendant(of: _ribbon, matching: find.byType(RichText)));
  expect(para.textScaler.scale(10), lessThanOrEqualTo(10 * RibbonBadge.maxTextScale + 0.001));
  expect(para.didExceedMaxLines, isFalse);
  final fit = tester.renderObject<RenderBox>(find.byKey(const Key('ribbon-fit')));
  final strip = tester.renderObject<RenderBox>(_ribbon);
  // FittedBox بمقاس النص المصغّر: لا يتجاوز عرض الشريط ولا سُمكه
  expect(fit.size.width, lessThanOrEqualTo(strip.size.width));
  expect(fit.size.height, lessThanOrEqualTo(strip.size.height));
  // والنص نفسه لم يُقصّ: FittedBox يعطيه عرضه الطبيعي كاملاً ثم يصغّره
  expect(para.size.width, closeTo(para.getMaxIntrinsicWidth(double.infinity), 0.5));
}

Widget _alone(String text, TextDirection dir) => MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.linear(2)),
      child: Directionality(
        textDirection: dir,
        child: Center(
          child: SizedBox(
            width: 170,
            height: 240,
            child: Stack(children: [RibbonBadge(text: text, background: const Color(0xFFD32F2F), foreground: Colors.white)]),
          ),
        ),
      ),
    );

void main() {
  testWidgets('textScaleFactor 2 بالعربية: «جديد» داخل الشريط', (tester) async {
    await tester.pumpWidget(_alone('جديد', TextDirection.rtl));
    _expectInside(tester);
  });

  testWidgets('textScaleFactor 2 بالإنجليزية ونص أطول: يصغر ليبقى داخل الشريط', (tester) async {
    await tester.pumpWidget(_alone('Best seller', TextDirection.ltr));
    _expectInside(tester);
    final fit = tester.renderObject<RenderBox>(find.byKey(const Key('ribbon-fit')));
    final para = tester.renderObject<RenderParagraph>(find.descendant(of: _ribbon, matching: find.byType(RichText)));
    expect(fit.size.width, lessThan(para.size.width)); // صُغّر فعلاً
  });
}
