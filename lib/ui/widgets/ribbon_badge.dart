// شريط مائل 45° يقطع الزاوية العلوية لبطاقة المنتج في جهة البداية
// (اليمين بالعربية، اليسار بالإنجليزية)، مقصوص داخل حدود البطاقة المستديرة ومع ظل خفيف.
// الاستعمال: ابنٌ في Stack يغطي البطاقة كلها؛ الشريط لا يلتقط اللمس فتبقى البطاقة قابلة للنقر.
// ألوانه تأتي من store/config.badges (badgesProvider) — لا ألوان مثبتة هنا.
import 'dart:math' as math;

import 'package:flutter/material.dart';

class RibbonBadge extends StatelessWidget {
  const RibbonBadge({
    super.key,
    required this.text,
    required this.background,
    required this.foreground,
    this.borderRadius = const BorderRadius.all(Radius.circular(18)),
  });

  final String text;
  final Color background;
  final Color foreground;

  /// نصف قطر زوايا البطاقة (يطابق cardTheme) حتى يُقصّ الشريط داخلها
  final BorderRadius borderRadius;

  /// بُعد مركز الشريط عن الزاوية على كل محور، وطوله وسُمكه
  static const double _offset = 22;
  static const double _length = 96;
  static const double _thickness = 18;

  /// أعلى تكبير لنص الشريط مهما كبّر المستخدم خط الجوال
  static const double maxTextScale = 1.3;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // في الزاوية اليسرى يميل الشريط من أسفل اليسار إلى أعلى اليمين (-45°)، وفي اليمنى بالعكس
    final angle = (rtl ? 1 : -1) * math.pi / 4;
    return Positioned.fill(
      child: IgnorePointer(
        child: ClipRRect(
          borderRadius: borderRadius,
          child: Stack(
            children: [
              PositionedDirectional(
                key: const Key('ribbon-badge'),
                top: _offset - _thickness / 2,
                start: _offset - _length / 2,
                width: _length,
                height: _thickness,
                child: Transform.rotate(
                  angle: angle,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: background,
                      boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 3, offset: Offset(0, 1))],
                    ),
                    // الشريط بمقاس ثابت: تكبير خط الجوال (حتى 200%) لا يُخرج النص منه —
                    // التكبير محدود بـ ×1.3، وFittedBox يصغّر ما يبقى أعرض من الشريط
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      child: Center(
                        child: FittedBox(
                          key: const Key('ribbon-fit'),
                          fit: BoxFit.scaleDown,
                          child: Text(
                            text,
                            maxLines: 1,
                            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: maxTextScale),
                            style: TextStyle(color: foreground, fontSize: 10, fontWeight: FontWeight.w800, height: 1.1),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
