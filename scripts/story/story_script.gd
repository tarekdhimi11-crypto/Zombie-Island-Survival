class_name StoryScript
extends RefCounted
## Approved story beats and dialogue (STORY.md, OPENING.md, CHARACTERS.md).
## No new plot events, causes, or alternate endings are introduced.

const CHAPTER_TITLES := {
	&"ch01_awakening": "Awakening",
	&"ch02_the_journey": "The Bridge",
	&"ch03_alone": "Alone in the World",
	&"ch04_the_child": "The Child",
	&"ch05_harbor": "The Harbor",
}

static func title_for(chapter: StringName) -> String:
	return String(CHAPTER_TITLES.get(chapter, ""))


static func line(
	speaker: String,
	speaker_id: StringName,
	english: String,
	arabic: String,
	duration: float = 4.0,
	voice_file_id: String = "",
	emotion: String = "neutral",
	choices: Array[Dictionary] = []
) -> DialogueLine:
	var entry := DialogueLine.new()
	entry.speaker = speaker
	entry.speaker_id = speaker_id
	entry.english = english
	entry.arabic = arabic
	entry.duration = duration
	entry.voice_file_id = voice_file_id
	entry.emotion = emotion
	entry.choices = choices
	return entry


## Opening: friend explains the two years on the balcony.
static func balcony_dialogue() -> Array[DialogueLine]:
	return [
		line("Friend", &"friend", "Thank God you're safe.",
			"حمداً لله على سلامتك.", 3.4, "", "relieved"),
		line("Friend", &"friend", "You're awake. I never stopped believing you would be.",
			"لقد استيقظت. لم أتوقف يوماً عن الإيمان بأنك ستفيق.", 4.5, "friend_awakening", "relieved"),
		line("Hero", &"hero", "What happened... how long was I out?",
			"ماذا جرى... وكم مضى عليّ وأنا فاقد للوعي؟", 2.8, "hero_how_long", "weak"),
		line("Friend", &"friend", "Two years. The fever took the whole island with it.",
			"سنتان. لقد اجتاحت الحمّى الجزيرة كلها.", 4.8, "friend_two_years", "grave"),
		line("Friend", &"friend", "I kept you alive. Now we have to leave this house.",
			"أبقيتك حياً. والآن علينا أن نغادر هذا المنزل.", 4.0, "friend_leave_house", "determined"),
	]


## Separate non-interactive cinematic recounting the two years (OPENING.md).
static func two_years_cinematic() -> Array[Dictionary]:
	return [
		{
			"caption_en": "Two years ago, the fever spread across the island.",
			"caption_ar": "قبل سنتين، انتشرت الحمّى في أنحاء الجزيرة.",
			"voice_file_id": "friend_two_years",
			"duration": 5.0,
			"tint": Color(0.44, 0.48, 0.45),
			"panel": "hospital",
		},
		{
			"caption_en": "The streets emptied. The hospitals filled. Then the silence came.",
			"caption_ar": "أخلت الشوارع، وامتلأت المستشفيات، ثم حلّ الصمت.",
			"voice_file_id": "",
			"duration": 5.0,
			"tint": Color(0.30, 0.34, 0.34),
			"panel": "town",
		},
		{
			"caption_en": "Your friend carried you through it, day after day, waiting for you to wake.",
			"caption_ar": "حملك صديقك عبر كل ذلك، يوماً بعد يوم، بانتظار أن تستيقظ.",
			"voice_file_id": "",
			"duration": 5.5,
			"tint": Color(0.36, 0.33, 0.28),
			"panel": "care",
		},
		{
			"caption_en": "Now the bridge is the only road to the other side... and to the boat.",
			"caption_ar": "والآن الجسر هو الطريق الوحيد إلى الجهة الأخرى... وإلى القارب.",
			"voice_file_id": "",
			"duration": 5.0,
			"tint": Color(0.28, 0.30, 0.32),
			"panel": "bridge",
		},
	]


static func bridge_dialogue() -> Array[DialogueLine]:
	return [
		line("Friend", &"friend", "Stay close. This bridge has been groaning for months.",
			"ابقَ قريباً. هذا الجسر يئنّ منذ أشهر.", 4.2, "friend_bridge", "tense"),
		line("Hero", &"hero", "Almost across. Keep moving!",
			"كنا على وشك العبور. واصل التقدّم!", 3.0, "hero_bridge", "urgent"),
	]


static func rescue_dialogue() -> Array[DialogueLine]:
	return [
		line("Friend", &"friend", "Get in! I knew I'd find you on this road.",
			"اركب! كنت أعرف أنني سأجدك على هذا الطريق.", 4.2, "friend_rescue", "urgent"),
		line("Friend", &"friend", "Take this. You're going to need it more than I do.",
			"خذ هذا. ستحتاج إليه أكثر مني.", 4.0, "friend_give_weapon", "determined"),
		line("Hero", &"hero", "You saved my life. Again.",
			"أنقذت حياتي مرة أخرى.", 3.0, "hero_thanks", "grateful", [
				{"text_en": "I won't leave you behind this time.", "text_ar": "لن أتركك خلفي هذه المرة.", "character": "friend", "points": 2},
				{"text_en": "We finish this together.", "text_ar": "سننهي هذا معاً.", "character": "friend", "points": 1},
			]),
	]


static func meet_mother_child() -> Array[DialogueLine]:
	return [
		line("Mother", &"mother", "Please... keep her back from the road.",
			"من فضلك... أبعدها عن الطريق.", 3.8, "mother_please", "afraid"),
		line("Child", &"child", "My necklace is still here. Mom said it keeps me safe.",
			"قلادتي ما زالت معي. قالت أمي إنها تحميني.", 4.5, "child_pendant", "quiet"),
		line("Hero", &"hero", "Stay with me. Both of you.",
			"ابقَ معي. أنتما الاثنان.", 3.2, "hero_stay", "gentle"),
	]


static func after_mother_loss() -> Array[DialogueLine]:
	return [
		line("Child", &"child", "Mom isn't coming back, is she?",
			"أمي لن تعود، أليس كذلك؟", 3.8, "child_mom_gone", "sad"),
		line("Hero", &"hero", "I don't know what comes next, but I won't leave you.",
			"لا أعرف ما سيحدث بعد، لكنني لن أتركك.", 4.4, "hero_promise", "gentle", [
				{"text_en": "Hold my hand. We'll walk together.", "text_ar": "امسك بيدي. سنمشي معاً.", "character": "child", "points": 2},
				{"text_en": "Stay close, and stay quiet.", "text_ar": "ابقَ قريباً وابقَ هادئة.", "character": "child", "points": 1},
			]),
	]


static func reunion_dialogue() -> Array[DialogueLine]:
	return [
		line("Friend", &"friend", "You made it. And you brought someone with you.",
			"لقد نجوت. وأحضرت معك أحداً.", 4.0, "friend_reunion", "relieved"),
		line("Child", &"child", "Is he a friend of yours?",
			"هل هو صديقك؟", 2.8, "child_friend", "curious"),
		line("Hero", &"hero", "He's the reason I'm still here. The boat is waiting.",
			"إنه السبب في أنني ما زلت هنا. القارب ينتظرنا.", 4.2, "hero_boat", "resolved"),
		line("Friend", &"friend", "Then let's leave this island behind. All three of us.",
			"إذن لنترك هذه الجزيرة خلفنا. نحن الثلاثة.", 4.5, "ending_boat", "hopeful"),
	]
