# خطة التنفيذ والتقارير — Zombie Island Survival

> تاريخ البدء المعتمد: 2026-12-30 (تاريخ استئناف المشروع الوارد في المواصفات).
> جميع المراحل العشر مُنفّذة داخل مستودع واحد، وتعمل ضمن عالم مترابط واحد دون
> تحميل مراحل منفصلة. لا تُضاف أحداث أو نهايات خارج `STORY.md`.

## المرحلة 1 — البنية الأساسية

**الإنجاز:** توسيع هيكل المشروع (Autoloads: `GameState`, `SettingsManager`,
`AudioManager`, `PerformanceManager`, `SaveSystem`, `StoryDirector`)، مجلدات
الأنظمة (`core`, `combat`, `characters`, `enemies`, `story`, `performance`,
`world/*`, `ui`)، إعدادات الإدخال للوحة المفاتيح والماوس مع الحفاظ على تحكم اللمس
الحالي، وضبط المشهد الرئيسي `scenes/game/game_root.tscn` مع الإبقاء على
`scenes/main.tscn` كنموذج أولي قابل للتشغيل.

**الملفات:** `project.godot`، `scripts/core/*.gd`، `scripts/performance/performance_manager.gd`،
`scripts/core/audio_manager.gd`، `scenes/game/game_root.tscn`.

**الأنظمة العاملة:** إدارة الحالة، الحفظ/التحميل (3 خانات + حفظ تلقائي)،
الإعدادات الدائمة، الصوت الإجرائي دون إنترنت، مستويات الجودة.

**الاختبار:** `godot --headless --path . res://tests/story_combat_smoke.tscn`.

## المرحلة 2 — الجزيرة والتضاريس والطرق

**الإنجاز:** اعتماد الأبعاد الصريحة في المواصفات **3200 × 2400 م** و**10 مناطق**
مترابطة في `IslandLayout`، دالة ارتفاع تحليلية موحّدة (`IslandTerrain.height_at`)
تخدم التضاريس والمباني والطرق والذكاء الاصطناعي، بلاطات تضاريس متدفقة 200×200 م
مع تصادم قريب فقط، شبكة طرق (رئيسي 6 م، فرعي 3–4 م) وممرات وجسر بعرض 8 م
وفوق وادٍ عميق، ومستوى بحر واحد.

**الملفات:** `scripts/world/island_layout.gd`، `scripts/world/terrain/{island_terrain,terrain_tiles}.gd`،
`scripts/world/roads/road_network.gd`، `scripts/world/water/sea.gd`،
`scripts/world/structures/bridge_structure.gd`، `scenes/world/island_root.tscn`.

**الاختبار:** `godot --headless --path . res://tests/island_layout_smoke.tscn`
و `world_systems_smoke.tscn` (استمرارية الارتفاع، الوادي، قمة الجبل، انهيار الجسر).

## المرحلة 3 — المباني والبيئات والتفاصيل

**الإنجاز:** مولّد هندسة مجمّعة بلون الرأس (`MeshBatch` + `Palette`) بأسلوب قصصي
موحّد بألوان داكنة هادئة، منازل قابلة للدخول بجدران وأبواب مفصلية وحفظ داخلي،
أشجار 8–18 م وصخور وسيارات مهجورة وأعمدة إنارة وحواجز ولافتات وأسرّة طبية
وقوارب ورصيف، مع توزيع حتمي لكل منطقة من المناطق العشر.

**الملفات:** `scripts/world/{palette,mesh_batch}.gd`، `scripts/world/structures/building_builder.gd`،
`scripts/world/props/prop_factory.gd`، `scripts/world/zones/zone_builder.gd`،
`scripts/world/zones/zone_base.gd`، `scenes/world/zones/zone_08..10.tscn`.

**الاختبار:** تحقق من إنشاء المنطقة السكنية (مجسمات، عناصر تفاعل، مُحفّز قصة)
ضمن `world_systems_smoke.tscn`.

## المرحلة 4 — الشخصيات والزومبي

**الإنجاز:** الحفاظ على نموذج البطل المفصّل الحالي، ونظام مواصفات بصرية
`CharacterAppearance` وهياكل متحركة `CharacterRig` لصديق الطفولة والطفلة
(6–7 سنوات، قلادة مميزة، حقيبة، نمش) والأم والزومبي، مع أنيميشن إجرائي
(وقوف، مشي، جري، خوف، هجوم، إصابة، موت) بملامح متسقة مع الهوية الفنية.

**الملفات:** `scripts/characters/{character_appearance,character_rig,character_actor,npc_character}.gd`،
`scripts/enemies/zombie.gd`.

**الاختبار:** وجود كل الأنيميشنات وقلادة الطفلة في `story_combat_smoke.tscn`.

## المرحلة 5 — حركة اللاعب والكاميرا

**الإنجاز:** الإبقاء على نظام التحكم المعتمد دون تغيير، مع إضافة
`sync_camera()` و`take_damage()` وتجدد الطاقة، وكاميرا شخص ثالث فوق الكتف،
وقفز وانحناء وتصويب ومصباح يدوي وتأثيرات الحركة القائمة.

**الملفات:** `scripts/player/player_controller.gd` (توسيع غير كاسر).

**الاختبار:** `--script res://tests/player_animation_smoke.gd` و `--script res://tests/touch_controls_smoke.gd`.

## المرحلة 6 — القتال والأسلحة والتفاعل

**الإنجاز:** قتال قريب (عصا حديدية)، مسدس يُمنح في مشهد الإنقاذ، بندقية تُجمع
كمورد بيئي، ذخيرة وتلقيم وتبديل أسلحة وإطلاق نار بإشعاع فيزيائي، مؤثرات
صوتية وإشعار الضوضاء للزومبي، نظام علاج، أبواب وصناديق بحث وجمع موارد.

**الملفات:** `scripts/combat/{weapon_system,interaction_system}.gd`،
`scripts/core/{interactable,door,pickup,search_container,story_trigger}.gd`.

**الاختبار:** فتح المسدس، إطلاق نار، تلقيم، هجوم قريب في `story_combat_smoke.tscn`.

## المرحلة 7 — الذكاء الاصطناعي والتفاعلات

**الإنجاز:** آلة حالات للزومبي (تجوّل، تحقيق صوتي، مطاردة بصرية، هجوم، بحث بعد
فقدان الأثر، عودة، موت) مع محدودية الرؤية والسمع، ومدير ذكاء اصطناعي يقيد
عدد الأعداء النشطين حسب جودة الجهاز ويُخمد البعيدين، ويبث ضوضاء الطلقات
والجري.

**الملفات:** `scripts/enemies/{zombie,zombie_director}.gd`.

**الاختبار:** انتقال الزومبي إلى `INVESTIGATE` عند سماع صوت، والموت عند
الضرر القاتل في `story_combat_smoke.tscn`.

## المرحلة 8 — الحوارات والمشاهد السينمائية والقصة

**الإنجاز:** خمسة فصول متصلة تطبّق `STORY.md` حرفياً: الاستيقاظ ← الشرفة ←
لقاء الصديق ← فيديو السنتين المنفصل غير التفاعلي (`audio/opening_two_years.mp4`/`.ogv` مع ترجمة EN/AR وزر تخطٍ) ← الرحلة ← انهيار
الجسر وافتراقهما ← الحصار وإنقاذ الصديق بسيارة SUV وإعطاء السلاح ← لقاء الأم
والطفلة ووفاة الأم ← مرافقة الطفلة ← لمّ الشمل في الميناء ← المغادرة بالقارب.
حوارات إنجليزية مع ترجمة عربية متزامنة، نقاط تفاعل مع الشخصيات، لوحات
كوميك مرسومة إجرائياً، وفتحة لملفات صوت/فيديو خارجية دون تعديل الأحداث.

**الملفات:** `scripts/story/{dialogue_line,story_script,story_director,story_ui}.gd`، `audio/opening_two_years.{mp4,ogv}` (أُنشئت بأدوات مجانية مفتوحة: Pillow/numpy/ffmpeg).

**الاختبار:** اكتمال الحوارات باللغتين، الفصول الخمسة، وحفظ/تحميل الحالة.

## المرحلة 9 — واجهة الهاتف والحفظ

**الإنجاز:** HUD خفيف (صحة، طاقة، موارد، سلاح/ذخيرة، هدف، منطقة وبوصلة،
تلميح تفاعل، زر إيقاف مؤقت)، قائمة إيقاف بثلاث خانات حفظ/تحميل وإعدادات
الجودة والصوت والترجمة وFPS، والحفاظ على واجهة اللمس القابلة للتخصيص
(حجم/موضع/شفافية/حساسية الكاميرا والتصويب).

**الملفات:** `scripts/ui/{hud,pause_menu}.gd`، `scripts/ui/mobile_controls.gd` (قائم).

**الاختبار:** --script res://tests/touch_controls_smoke.gd + اختبار الحفظ/التحميل.

## المرحلة 10 — الأداء والاختبار النهائي

**الإنجاز:** بلاطات تضاريس متدفقة، دمج الهندسة في `MeshBatch` لتقليل استدعاءات
الرسم، تصادم للبلاطات القريبة فقط، حدّ للزومبي النشطين (8/14/24 حسب الجودة)،
تحميل المناطق بالمسافة، ضباب خفيف، ظل اتجاهي واحد 1024، MSAA معطّل،
ETC2/ASTC وخامات مضغوطة، واختبارات دخان آلية لكل نظام.

**المتبقي للقياس على الجهاز:** لا يُدّعى تحديد 30 FPS قبل تشغيل اللعبة فعلياً
على جهاز Android مستهدف (Vivo Y19s أو ما شابه)؛ تُفعّل عدّاد FPS من الإعدادات
للتحقق الميداني.

## أوامر الاختبار الكاملة
> عند أول تشغيل بعد استنساخ المستودع، نفّذ `godot --headless --path . --editor --quit`
> مرة واحدة لإنشاء `.godot/global_script_class_cache.cfg` قبل الاختبارات.


```bash
godot --headless --path . res://tests/island_layout_smoke.tscn
godot --headless --path . res://tests/world_systems_smoke.tscn
godot --headless --path . res://tests/story_combat_smoke.tscn
godot --headless --path . res://tests/story_flow_smoke.tscn
godot --headless --path . --script res://tests/player_animation_smoke.gd
godot --headless --path . --script res://tests/touch_controls_smoke.gd
godot --headless --path . --quit-after 240   # تحميل المشهد الرئيسي الكامل
```

## نتائج الاختبار الفعلي (Godot 4.4.1.stable.custom_build، 2026-12-31 UTC)

| الاختبار | الخروج | أخطاء السكربت | النتيجة |
| --- | --- | --- | --- |
| `island_layout_smoke.tscn` | 0 | 0 | `Island layout tests passed (3200x2400 m, 10 zones, 16 roads).` |
| `world_systems_smoke.tscn` | 0 | 0 | `World systems smoke tests passed.` |
| `story_combat_smoke.tscn` | 0 | 0 | `Story, save, combat, and AI smoke tests passed.` |
| `story_flow_smoke.tscn` | 0 | 0 | `Full story flow smoke test passed (awakening -> boat ending).` |
| `player_animation_smoke.gd` (`--script`) | 0 | 0 | `Player prototype rig and animation tests passed.` |
| `touch_controls_smoke.gd` (`--script`) | 0 | 0 | `Touch controls and eight-direction facing tests passed.` |
| المشهد الرئيسي `game_root.tscn` (`--quit-after 240`) | 0 | 0 | لا أخطاء تحميل أو تشغيل |

> ملاحظة: اختبارات `.tscn` الأربعة تشغّل الأوتولودات فعلياً (عكس `--script` الذي يتجاوزها
> في Godot 4.4.1)، بينما اختبارا النموذج الأولي القديم `player_animation_smoke.gd` و
> `touch_controls_smoke.gd` يرثان `SceneTree` ويُشغّلان بـ `--script`.

## ملخص تقارير المراحل (الإنجاز / الأنظمة العاملة / الأخطاء المعالجة / التحسينات / الخطوة التالية)

1. **البنية الأساسية:** Autoloads ستة، إدخالات موحّدة، `game_root.tscn`. عُولجت أخطاء
   `AudioManager.apply_settings` عند غياب `SettingsManager` وتضارب `BridgeStructure.collapsed`.
   التحسين المطلوب: ربط إعدادات الصوت بمسارات `AudioManager` عند تبديل الجودة. الخطوة: قياس
   استهلاك الذاكرة على جهاز Android.
2. **الجزيرة والتضاريس والطرق:** 3200×2400 م، 10 مناطق، 16 طريقاً، وادٍ وجسر 8 م، بلاطات
   200×200 م. عُولج خطأ `global_position` لغياب اللاعب أثناء أول إطار، واستنتاج النوع في
   `road_network.gd`. التحسين: تقليل رؤوس التضاريس على الجودة المنخفضة. الخطوة: معاينة بصرية
   على جهاز حقيقي.
3. **المباني والبيئات:** `MeshBatch` + `Palette`، منازل بأبواب وحفظ، أشجار 8–18 م، وتفاصيل حتمية. عُولجت أخطاء استنتاج النوع في `building_builder.gd` و`bridge_structure.gd`
   و`zone_builder.gd` وصيغة `String(...)`. التحسين: إضافة LOD للأشجار. الخطوة: فحص زمن الرسم
   لكل منطقة.
4. **الشخصيات والزومبي:** `CharacterAppearance` و`CharacterRig` بـ 7 أنيميشنات إجرائية
   وقلادة الطفلة. عُولج خطأ `AnimationPlayer.add_animation` (يلزم `AnimationLibrary`) ومسارات
   الذراعين، وحماية `rig` عند غيابه. التحسين: استيراد نماذج بشرية منخفضة المضلعات لاحقاً.
   الخطوة: اختبار بصري لملامح الشخصيات.
5. **حركة اللاعب والكاميرا:** النظام الحالي موسّع بـ `sync_camera`/`take_damage` وتجدد الطاقة،
   مع تجميد الحركة أثناء المشاهد السينمائية. عُولجت أخطاء حقل `enabled` و`MOUSE_FILTER`
   وتضارب `Animation.track_set_path`. التحسين: ضبط حساسية اللمس ميدانياً. الخطوة: تجربة مشي
   وصعود على الهاتف.
6. **القتال والأسلحة والتفاعل:** عصا، مسدس، بندقية، ذخيرة، تلقيم، تبديل، ضوضاء، علاج، أبواب،
   صناديق، موارد. عُولجت أخطاء `&"pistol"` الصوتية، تحميل الذخيرة في المخزن، ومرجع
   `get_world_3d`. التحسين: إضافة أثر رصاصات وارتداد كاميرا خفيف. الخطوة: موازنة ضرر الأسلحة
   أثناء اللعب.
7. **الذكاء الاصطناعي والتفاعلات:** آلة حالات كاملة، إدراك سمع/بصر، تحديد عدد الأعداء
   النشطين، بث الضوضاء، تفاعل مع الأبواب. عُولج خطأ `get_setting` و`monitoring` داخل إشارة Area3D. التحسين: مسارات دوران حول العوائق. الخطوة: اختبار مطاردة في منطقة كثيفة.
8. **الحوارات والمشاهد والقصة:** 5 فصول مطابقة لـ `STORY.md`، حوارات EN مع ترجمة AR، نقاط
   علاقة، مشهد السنتين المنفصل (فيديو H.264/Theora جاهز + لوحات كوميك بديلة)، 10 مقاطع صوت EN مسجلة.
   عُولجت أخطاء وسيطات `line()`، تكرار استدعاء `start_dialogue`، تمديد القصة بعد انتهاء
   الحوار أثناء الكوميك، وتحديث ظهور الشخصيات عند تغيّر الأعلام. الخطوة: تسجيل باقي المقاطع
   الصوتية أو استخدام بديل نصي مقبول.
9. **واجهة الهاتف والحفظ:** HUD، قائمة إيقاف، 3 خانات + حفظ تلقائي، تخصيص أزرار اللمس
   (حجم/موضع/شفافية/حساسية) محفوظ في `user://touch_controls.cfg`. عُولج خطأ مفتاح
   `"visible"` في إعدادات الأزرار. التحسين: اختبار تخطيطات الشاشات المختلفة. الخطوة: تجربة
   التخصيص على هاتف فعلي.
10. **الأداء والاختبار النهائي:** دمج الهندسة، تصادم قريب، تحميل مناطق بالمسافة، حدود
    الزومبي 8/14/24، ضباب وظل واحد، ETC2/ASTC، و6 اختبارات دخان + تحميل المشهد الرئيسي
    بصفر أخطاء. أُزيل نموذج الـ graybox القديم (`island_map.tscn`/`island_map.gd`) وربط `scenes/main.tscn` بالعالم الحقيقي. **المتبقي:** قياس 30 FPS فعلياً على Android (لا يُدّعى قبل القياس).
