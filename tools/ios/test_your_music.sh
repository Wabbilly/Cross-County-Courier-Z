#!/bin/bash
# Plays your_music.cpp and your_music.sh on Linux: the lines that look for the player's own music, with stand-ins for the parts of iOS they ask and a clock of its own.
# With Apple's open headers at hand (they come with the Zig compiler: pip install ziglang) it is also built for a real iPhone's chip.
# What it cannot show: what iOS answers while Spotify plays. Usage: tools/ios/test_your_music.sh   (needs clang++)
#   test_your_music.sh --builds <dummy.cpp of an Xcode project>: only whether that whole file can be built. The other two tests ask this about their exports.
HERE="$(cd "$(dirname "$0")" && pwd)"
Z="$(python3 -c 'import os, ziglang; print(os.path.dirname(ziglang.__file__))' 2>/dev/null)/lib/libc/include/any-darwin-any"
real() { clang++ -target arm64-apple-ios17.0 -std=gnu++11 -nostdlibinc -isystem "$Z" -Wall -Wextra "$@"; }
none="--    not built for a real iPhone: Apple's open headers are not here (pip install ziglang)"
if [ "$1" = --builds ]; then [ -f "$Z/objc/message.h" ] || { echo "$none"; exit 0; }; real -fsyntax-only "$2"; exit; fi
W="$(mktemp -d)"; bad=0
ok() { if [ "$1" = 0 ]; then echo "ok    $2"; else bad=1; echo "WRONG $2"; fi; }
mkdir -p "$W/dispatch" "$W/objc"
cat > "$W/dispatch/dispatch.h" <<'H'
#pragma once
#include <stdint.h>
typedef void (*dispatch_function_t)(void *); typedef const char *dispatch_queue_t; typedef uint64_t dispatch_time_t;
#define DISPATCH_TIME_NOW 0ull
#define NSEC_PER_SEC 1000000000ull
#define QOS_CLASS_UTILITY 17
extern "C" { void dispatch_after_f(dispatch_time_t, dispatch_queue_t, void *, dispatch_function_t); void dispatch_async_f(dispatch_queue_t, void *, dispatch_function_t);
dispatch_time_t dispatch_time(dispatch_time_t, int64_t); dispatch_queue_t dispatch_get_main_queue(void); dispatch_queue_t dispatch_get_global_queue(long, unsigned long); }
H
cat > "$W/objc/runtime.h" <<'H'
#pragma once
typedef struct objc_class *Class; typedef struct objc_object *id; typedef struct objc_selector *SEL; typedef bool BOOL;
extern "C" { Class objc_getClass(const char *); SEL sel_registerName(const char *); BOOL class_respondsToSelector(Class, SEL); Class object_getClass(id); }
H
printf '#pragma once\n#include "runtime.h"\nextern "C" void objc_msgSend(void);\n' > "$W/objc/message.h"
cat > "$W/play.cpp" <<'H'
#include <stdio.h>
#include <string>
#include <vector>
#include "your_music.cpp"
struct Job { double at; std::string queue; void *what; dispatch_function_t fn; };
static std::vector<Job> &jobs() { static std::vector<Job> j; return j; }      // (asked for before main() runs)
static double now = 0.0; static std::string on = "main"; static bool playing = false, has_class = true, has_hint = true; static int asked = 0, wrong = 0;
extern "C" {
void dispatch_after_f(dispatch_time_t t, dispatch_queue_t q, void *w, dispatch_function_t f) { jobs().push_back({t / 1e9, q, w, f}); }
void dispatch_async_f(dispatch_queue_t q, void *w, dispatch_function_t f) { jobs().push_back({now, q, w, f}); }
dispatch_time_t dispatch_time(dispatch_time_t, int64_t d) { return (dispatch_time_t)(now * 1e9) + d; }
dispatch_queue_t dispatch_get_main_queue(void) { return "main"; }
dispatch_queue_t dispatch_get_global_queue(long, unsigned long) { return "beside"; }
Class objc_getClass(const char *n) { return has_class && std::string(n) == "AVAudioSession" ? (Class)1 : nullptr; }
SEL sel_registerName(const char *n) { return (SEL)n; }
Class object_getClass(id) { return (Class)1; }
BOOL class_respondsToSelector(Class, SEL s) { return has_hint && std::string((const char *)s) == "secondaryAudioShouldBeSilencedHint"; }
void *talk(void *who, const char *what) {
	if (std::string(what) == "sharedInstance") return (void *)2;
	if (on != "beside" || who != (void *)2) wrong++;
	asked++;
	return (void *)(long)playing;
}
__attribute__((naked)) void objc_msgSend(void) { __asm__("jmp talk"); }
}
static void until(double t) { for (;;) { int k = -1; for (size_t i = 0; i < jobs().size(); i++) if (jobs()[i].at <= t && (k < 0 || jobs()[i].at < jobs()[k].at)) k = (int)i; if (k < 0) break; Job j = jobs()[k]; jobs().erase(jobs().begin() + k); now = j.at > now ? j.at : now; on = j.queue; if (j.fn == your_music_say && on != "main") wrong++; if (j.fn == your_music_ask && on != "beside") wrong++; j.fn(j.what); on = "main"; } now = t; }
static std::string says() { const char *v = getenv("CCZ_YOUR_MUSIC"); return v ? v : "nothing"; }
static void want(const char *what, bool good) { printf("%s %s (it says %s)\n", good ? "ok   " : "WRONG", what, says().c_str()); if (!good) wrong++; }
int main() {
	unsetenv("CCZ_YOUR_MUSIC");
	want("nothing before the app is up", says() == "nothing");
	until(0.5); want("an answer within half a second", says() == "0");
	playing = true; until(1.6); want("his music starts", says() == "1");
	setenv("CCZ_YOUR_MUSIC", "untouched", 1); until(20.0); want("it writes only when something has changed", says() == "untouched");
	playing = false; until(21.1); want("his music stops", says() == "0");
	playing = true; until(22.2); want("and starts again", says() == "1");
	int before = asked; until(82.2); want("it asks once a second", asked - before >= 59 && asked - before <= 61);
	has_hint = false; until(83.3); want("an iOS that does not know the question", says() == "0");
	has_hint = true; until(84.4); has_class = false; until(85.5); want("no sound at all", says() == "0");
	want("asked beside the game, written on its main thread", wrong == 0);
	return wrong ? 1 : 0;
}
H
clang++ -std=gnu++11 -Wall -Wno-unused-function -I "$W" -I "$HERE" "$W/play.cpp" -o "$W/play" 2> "$W/log" || { cat "$W/log"; ok 1 "it builds with stand-ins"; }
"$W/play"; ok $? "the lines do what they should"
printf '// Godot\nvoid a() {}\n' > "$W/dummy.cpp"; cp "$W/dummy.cpp" "$W/was.cpp"
PATH="$W/none:/usr/bin:/bin" "$HERE/your_music.sh" "$W/dummy.cpp" > "$W/said"; grep -q "Built in" "$W/said" && grep -q "void a()" "$W/dummy.cpp" && [ "$(grep -c 'void your_music_begin' "$W/dummy.cpp")" = 1 ]; ok $? "put in once"
cp "$W/dummy.cpp" "$W/once.cpp"; "$HERE/your_music.sh" "$W/dummy.cpp" > /dev/null; cmp -s "$W/once.cpp" "$W/dummy.cpp"; ok $? "and not a second time"
mkdir -p "$W/fake"; printf '#!/bin/bash\necho "dummy.cpp:3: error: something Apple changed"\nexit 1\n' > "$W/fake/xcrun"; chmod +x "$W/fake/xcrun"; cp "$W/was.cpp" "$W/dummy.cpp"
PATH="$W/fake:$PATH" "$HERE/your_music.sh" "$W/dummy.cpp" > "$W/said"; [ $? = 0 ] && grep -q "Left out" "$W/said" && grep -q "something Apple changed" "$W/said" && cmp -s "$W/was.cpp" "$W/dummy.cpp"; ok $? "Apple's compiler says no: the app is built without it"
"$HERE/your_music.sh" "$W/not_there.cpp" > "$W/said"; [ $? = 0 ] && grep -q "Left out" "$W/said"; ok $? "no such file: nothing stops"
if [ -f "$Z/objc/message.h" ]; then
  real -Werror -c "$HERE/your_music.cpp" -o "$W/real.o" 2> "$W/log"; r=$?; [ $r = 0 ] || head -5 "$W/log"; ok $r "built for a real iPhone's chip with Apple's own headers"
else echo "$none"; fi
rm -rf "$W"
[ $bad = 0 ] && echo "YOUR MUSIC PASS" || echo "YOUR MUSIC FAIL"
exit $bad
