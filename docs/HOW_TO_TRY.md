# كيفية تجربة المشروع والتصميم

## 1. تشغيل المشروع في Godot 4

1. ثبّت Godot 4 وافتحه.
2. اختر **Import**، وحدد ملف `project.godot` في جذر المشروع.
3. افتح المشروع ثم اضغط **F5** لتشغيل المشهد الرئيسي `scenes/main.tscn`.
4. للحركة استخدم **WASD**، وللقفز **Space**، وللكاميرا استخدم الفأرة.
   على الهاتف استخدم العصا الافتراضية وأزرار التحكم الظاهرة على الشاشة.

> **ملاحظة مهمة:** المشهد الرئيسي ما زال يشغّل النموذج الأولي
> `scenes/world/island_map.tscn`. مشاهد المناطق السبع الجديدة هياكل أولية،
> وليست خريطة كاملة قابلة للعب حتى اكتمال مراحل التنفيذ الموضحة في
> `docs/ISLAND_DESIGN.md`.

## 2. تشغيل الاختبارات من Terminal

من مجلد المشروع، شغّل اختبار بيانات الجزيرة:

```bash
godot --headless --path . --script res://tests/island_layout_smoke.gd
```

وشغّل الاختبارات الحالية للتحكم اللمسي وحركة الشخصية:

```bash
godot --headless --path . --script res://tests/touch_controls_smoke.gd
godot --headless --path . --script res://tests/player_animation_smoke.gd
```

## 3. مراجعة تصميم الجزيرة

- المخطط العلوي: [`docs/island_topdown.svg`](island_topdown.svg)
- الإحداثيات والطرق والارتفاعات وملفات التنفيذ وخطة الأداء:
  [`docs/ISLAND_DESIGN.md`](ISLAND_DESIGN.md)
- بيانات التخطيط: `scripts/world/island_layout.gd`
- هياكل المناطق: `scenes/world/zones/`

التصميم المقترح والملفات المرتبطة به موجودان في **PR #11**، ويمكن مراجعة
التغييرات قبل اتخاذ قرار الدمج:
https://github.com/tarekdhimi11-crypto/Zombie-Island-Survival/pull/11
