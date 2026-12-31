# كيفية تجربة المشروع والتصميم

## 1. تشغيل المشروع في Godot 4

1. ثبّت Godot 4 وافتحه.
2. اختر **Import**، وحدد ملف `project.godot` في جذر المشروع.
3. افتح المشروع ثم اضغط **F5** لتشغيل المشهد الرئيسي `scenes/main.tscn`.
4. للحركة استخدم **WASD**، وللقفز **Space**، وللكاميرا استخدم الفأرة.
   على الهاتف استخدم العصا الافتراضية وأزرار التحكم الظاهرة على الشاشة.

> **ملاحظة:** المشهد الرئيسي الآن هو `scenes/game/game_root.tscn` (الجزيرة
> الكاملة 3200×2400 م بعشر مناطق والقصة والأنظمة). النموذج الأولي السابق
> `scenes/main.tscn` ما زال متاحاً للتجربة المنفصلة.

## 2. تشغيل الاختبارات من Terminal
> عند أول تشغيل بعد استنساخ المستودع، نفّذ `godot --headless --path . --editor --quit`
> مرة واحدة لإنشاء `.godot/global_script_class_cache.cfg` قبل الاختبارات.


من مجلد المشروع، شغّل اختبار بيانات الجزيرة:

```bash
godot --headless --path . res://tests/island_layout_smoke.tscn
godot --headless --path . res://tests/world_systems_smoke.tscn
godot --headless --path . res://tests/story_combat_smoke.tscn
```

وشغّل الاختبارات الحالية للتحكم اللمسي وحركة الشخصية:

```bash
godot --headless --path . --script res://tests/touch_controls_smoke.gd
godot --headless --path . --script res://tests/player_animation_smoke.gd
```

## 3. فيديو افتتاحي اختياري للسنتين

يُشغّل `StoryDirector` تلقائياً `res://audio/opening_two_years.ogv` (Theora مدمج
في Godot 4.4 على كل المنصات، مع دعم `.mp4` اختياري على 4.5+) بعد حوار الشرفة، مع ترجمة إنجليزية وعربية متزامنة وزر «تخطي»، ثم يعيد
التحكم إلى اللاعب. يمكن حذف الملفين للعودة إلى بديل لوحات الكوميك المدمج.

## 4. مراجعة تصميم الجزيرة

- المخطط العلوي: [`docs/island_topdown.svg`](island_topdown.svg)
- الإحداثيات والطرق والارتفاعات وملفات التنفيذ وخطة الأداء:
  [`docs/ISLAND_DESIGN.md`](ISLAND_DESIGN.md)
- بيانات التخطيط: `scripts/world/island_layout.gd`
- هياكل المناطق: `scenes/world/zones/`

التصميم المقترح والملفات المرتبطة به موجودان في **PR #11**، ويمكن مراجعة
التغييرات قبل اتخاذ قرار الدمج:
https://github.com/tarekdhimi11-crypto/Zombie-Island-Survival/pull/11

## 5. استكشاف الأخطاء الشائعة

- `Identifier "IslandLayout" not declared`: نفّذ `godot --headless --path . --editor --quit` مرة واحدة (أو استخدم `./run_game.sh`) لإنشاء `global_script_class_cache.cfg`.
- `No loader found for resource ...mp4`:Godot 4.4 يستخدم `.ogv` (Theora) فقط؛ مُصلّح بربط `.ogv` أولاً.
- بطء على الهاتف: اختر جودة **Low** من قائمة الإيقاف ⏸ ثم فعّل عدّاد FPS.
- لبدء القصة: امشِ من السرير إلى الشرفة لتُشغّل حوار الصديق وفيديو السنتين.
