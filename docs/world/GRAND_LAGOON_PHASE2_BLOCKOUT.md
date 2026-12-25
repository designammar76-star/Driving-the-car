# GRAND LAGOON — المرحلة الثانية: معاينتا A/B

## الهدف

عرض تصميمين قابلين للقيادة داخل اللعبة الفعلية، لهما نفس الماء والطرق والجسر والجزيرة والنافورة، مع اختلاف واضح في توزيع الأبراج والحدائق.

## ملفات التنفيذ

- src/world/grand_lagoon_preview.gd — متحكم معاينة مستقل.
- scenes/world/previews/grand_lagoon_preview_a.tscn — A / Dubai Boulevard.
- scenes/world/previews/grand_lagoon_preview_b.tscn — B / Lagoon Boulevard.
- tests/grand_lagoon_preview_check.gd وملف المشهد المقابل — فحص Runtime.
- tools/qa/verify_grand_lagoon_preview.py — فحص Static.
- .github/workflows/qa.yml — يشغّل فحص Static وRuntime.
- .github/workflows/android.yml — تصدير يدوي بخيار production أو A أو B.

## نطاق التغييرات في Runtime

المتحكم لا يحرر ملفات مشاهد الإنتاج ولا ملف regions.json. يبدل فقط نسخ GroundBody في MetroCenter وMetroNorth ضمن مشهد المعاينة، ويبني أرضاً وتصادماً مؤقتين خارج الحوض، ويضيف الماء والطرق ومعالم المقارنة. إذا أعاد WorldStreamer إنشاء Chunk، يعاد تطبيق التعديل المؤقت.

العناصر المنقولة تُنسخ إلى جذر المعاينة كي لا تختفي مع تفريغ الـChunk؛ وتزال النسخة الأصلية من نسخة المعاينة فقط. جسر V5 يبقى في مكانه دون تعديل ملفات الإنتاج. لأن نسخة المشهد المحمّلة في فحص Headless لم تُظهر إزاحة الجذر المسجلة في ملف المشهد، يفرض متحكم المعاينة القيم المعتمدة `(0,0,-92) / rotation 0 / scale 0.85` على نسخة V5 داخل المعاينة فقط. لا يكتب هذا التغيير إلى `metro_center.tscn` أو ملفات الجسر.

## إصلاحات ضُمّنت قبل الإدماج

1. ربط مجسم modern_fountain.glb صراحةً تحت مشهد modern_fountain.tscn؛ المشهد وحده كان يحتوي المتحكم والمؤثرات ولا يضم المجسم.
2. تكييف فاحص V5 مع بنية الفرع الحالية: wrapper scene مع position/rotation_degrees/scale منفصلة.
3. حفظ نسخ الأبراج المنقولة خارج عمر الـChunk حتى لا تختفي عند Streaming.
4. فحص Transform الجسر كاملاً، بما في ذلك الدوران.
5. إضافة Runtime gate يختبر الماء والأرض والتصادمات والطرق والنافورة وأصل A/B.

## تصدير نسخة للمراجعة

من GitHub:
1. افتح Actions.
2. اختر Build SPEED STORM Android APK.
3. اختر Run workflow على فرع feature/v12-complete-integration.
4. اختر preview_variant = A أو B.
5. نزّل Artifact الموافق وثبته على الهاتف.

الاختيار production يبني APK العادي. تعديل main scene للمعاينة يحدث داخل بيئة البناء المؤقتة فقط، ولا يغيّر project.godot في المستودع. جميع خيارات APK يدوية؛ لا يوجد push-trigger للبناء.

## حدود المرحلة

- شبكة الأرض تستخدم 5m grid؛ Blockout للمقارنة وليس تضاريس نهائية.
- الطرق في المعاينة تستخدم خامة بسيطة؛ لا تمثل بعد خامة الأسفلت PBR أو علامات الطريق النهائية.
- لا يوجد اعتماد للسباحة أو القوارب أو الطفو.
- Godot 4.3 Headless Runtime اجتاز فحص A وB على run `51796094468`.
- نجاح Headless لا يثبت الجودة البصرية أو FPS أو صلاحية القيادة الفعلية؛ يلزم اختبار الهاتف.

## نتيجة التحقق

- GitHub Actions run `51796094468`: Success.
- Static preflight: 19/19.
- Godot 4.3 import + unit tests + world/UI smoke + A/B Runtime: Success.
- APKs and physical-device validation: not yet completed.

## الحالة

- [x] إنشاء مشهدي A وB.
- [x] إنشاء المتحكم المشترك.
- [x] ربط النموذج الحقيقي للنافورة.
- [x] إضافة فحص Static وRuntime إلى CI.
- [x] إضافة خيار تصدير Android يدوي للنسختين.
- [x] نجاح Godot Runtime للنسختين A وB في Actions.
- [ ] بناء A وB عبر التشغيل اليدوي.
- [ ] اختبار القيادة ومراجعة المستخدم واختيار التصميم.
