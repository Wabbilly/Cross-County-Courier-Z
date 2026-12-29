
// ---------- Put in by tools/ios/your_music.sh: is the player listening to music of his own?
// Godot cannot tell. Once a second these lines ask iOS whether another app plays something a game's soundtrack should make room for (Spotify, Apple Music, a podcast),
// and leave the answer where scripts/music.gd finds it, in the environment: CCZ_YOUR_MUSIC is "1" or "0". Asked on a thread of its own, because iOS may take its time,
// and written on the main thread, where the game reads it. Plain C++, because that is what this file of Godot's is built as.
#include <dispatch/dispatch.h>
#include <objc/message.h>
#include <objc/runtime.h>
#include <stdlib.h>

namespace {

int your_music_was = -1;

void your_music_say(void *on) { setenv("CCZ_YOUR_MUSIC", on ? "1" : "0", 1); }

void your_music_ask(void *) {
	Class sound = (Class)objc_getClass("AVAudioSession");
	SEL hint = sel_registerName("secondaryAudioShouldBeSilencedHint");      // (Apple's own word for exactly this, since iOS 8)
	id session = sound ? ((id (*)(Class, SEL))objc_msgSend)(sound, sel_registerName("sharedInstance")) : nullptr;
	bool can = session && class_respondsToSelector(object_getClass(session), hint);
	int is = can && ((BOOL (*)(id, SEL))objc_msgSend)(session, hint) ? 1 : 0;
	if (is != your_music_was) {
		your_music_was = is;
		dispatch_async_f(dispatch_get_main_queue(), is ? &your_music_was : nullptr, your_music_say);
	}
	dispatch_after_f(dispatch_time(DISPATCH_TIME_NOW, (int64_t)NSEC_PER_SEC), dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), nullptr, your_music_ask);
}

__attribute__((constructor)) void your_music_begin() {
	dispatch_after_f(dispatch_time(DISPATCH_TIME_NOW, (int64_t)NSEC_PER_SEC / 5), dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), nullptr, your_music_ask);
}

} // namespace
