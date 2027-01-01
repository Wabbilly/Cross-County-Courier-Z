extends RefCounted
# AdMob for live mode, through the Poing Studios plugin (addons/admob, read against 5.1.0, the one tools/ios/store_prepare.sh puts in).
# The plugin is not part of this repo, so nothing here names its classes directly: they are looked up by name when the
# store goes live. That keeps the game loading with or without the plugin. Used only by scripts/store.gd.
# Flow: ask for ad consent (Google's consent form, which also carries Apple's tracking prompt), start the SDK, then keep
# one full-screen ad and one reward ad loaded. No banners are ever requested.
# No ad is asked for until consent is settled: given, or not needed where the player is. If that cannot be found out (no internet), it is
# tried again later. A form never comes up during a run: it waits for the depot. An ad that did not load is tried again, with longer and longer
# waits, and one that has been lying around too long (Google throws them out after an hour) is swapped for a fresh one.

signal changed                 # a reward ad has become ready, or is gone

const REQUIRED := 2            # ConsentStatus and PrivacyOptionsRequirementStatus both have REQUIRED here
const SETTLED := [1, 3]        # ConsentStatus NOT_REQUIRED, OBTAINED

var cfg := {}
var free: Callable             # says whether the player is outside a run, so that a form may come up
var consent_info               # ConsentInformation
var ads := {"interstitial": null, "rewarded": null}      # the loaded ad of each kind
var since := {"interstitial": 0, "rewarded": 0}          # when it was loaded, ms
var tries := {"interstitial": 0, "rewarded": 0, "consent": 0}
var loading := {"interstitial": false, "rewarded": false}
var up := []                   # the ad on the screen with its callbacks, held until it is gone
var form                       # a consent form waiting for the run to end
var started := false

static var stand_ins := {}     # the trip test's own versions of the plugin's classes, by name (scripts/trip_test_store.gd)

static func _class(name: String) -> GDScript:
    if stand_ins.has(name): return stand_ins[name]
    for c in ProjectSettings.get_global_class_list():
        if String(c["class"]) == name:
            return load(String(c["path"]))
    return null

static func installed() -> bool:
    return _class("MobileAds") != null and _class("InterstitialAdLoader") != null and _class("RewardedAdLoader") != null

# unit_cfg: {"interstitial": ad unit id, "rewarded": ad unit id}. may_ask: see `free`.
func start(unit_cfg: Dictionary, may_ask: Callable) -> void:
    cfg = unit_cfg
    free = may_ask
    var ump: GDScript = _class("UserMessagingPlatform")
    consent_info = ump.get("consent_information") if ump else null
    if consent_info == null:
        push_warning("AdMob: no consent form in this plugin, so no ads")
        return
    _ask_consent()

# ---------- consent
func _ask_consent() -> void:
    var params = _class("ConsentRequestParameters").new()
    params.tag_for_under_age_of_consent = false
    consent_info.update(params, _consent_known, func(err):
        push_warning("AdMob: consent could not be looked up (%s)" % _why(err))
        _settle()      # an answer from an earlier day still counts
        if not started: _later("consent", _ask_consent))

func _consent_known() -> void:
    print("store: consent %d, form %s, privacy choices %d" % [consent_info.get_consent_status(), consent_info.get_is_consent_form_available(), consent_info.get_privacy_options_requirement_status()])
    if int(consent_info.get_consent_status()) != REQUIRED or not consent_info.get_is_consent_form_available():
        _settle()
        return
    _class("UserMessagingPlatform").load_consent_form(func(f):
        form = f
        free_now(),
    func(err):
        push_warning("AdMob: the consent form did not load (%s)" % _why(err))
        _settle()
        if not started: _later("consent", _ask_consent))

# The store calls this when a run is over, too: a form that came in the middle of one shows now.
func free_now() -> void:
    if form == null or not free.call(): return
    var f = form
    form = null
    up = [f]
    print("store: the consent form is up")
    f.show(func(err):
        up = []
        print("store: the consent form is gone (%s), consent %d" % [_why(err), consent_info.get_consent_status()])
        _settle())

func _settle() -> void:
    if started or not int(consent_info.get_consent_status()) in SETTLED: return
    started = true
    var kit: GDScript = _class("MobileAds")
    var rules = _class("RequestConfiguration").new()
    rules.max_ad_content_rating = String(Game.CFG.store.ad_rating)
    var devices: Array[String] = []
    devices.assign(Game.CFG.store.test_devices)
    rules.test_device_ids = devices
    kit.set_request_configuration(rules)
    kit.initialize()
    _load("interstitial")
    _load("rewarded")

# ---------- loading
func _load(kind: String) -> void:
    if not started or loading[kind] or ads[kind] != null: return
    if kind == "interstitial" and Store.no_ads(): return      # he bought Remove ads, so none is asked for
    loading[kind] = true
    var name: String = {"interstitial": "Interstitial", "rewarded": "Rewarded"}[kind]
    var cb = _class(name + "AdLoadCallback").new()
    cb.on_ad_loaded = func(ad):
        loading[kind] = false
        tries[kind] = 0
        ads[kind] = ad
        since[kind] = Time.get_ticks_msec()
        print("store: %s ad ready" % kind)
        changed.emit()
    cb.on_ad_failed_to_load = func(err):
        loading[kind] = false
        push_warning("AdMob: no %s ad (%s)" % [kind, _why(err)])
        _later(kind, _load.bind(kind))
    _class(name + "AdLoader").new().load(String(cfg[kind]), _class("AdRequest").new(), cb)

func _later(what: String, again: Callable) -> void:      # 15 s, 30 s, a minute ... up to retry_most
    var c: Dictionary = Game.CFG.store
    var wait: float = minf(float(c.retry_first) * pow(2.0, float(tries[what])), float(c.retry_most))
    tries[what] += 1
    (Engine.get_main_loop() as SceneTree).create_timer(wait, true, false, true).timeout.connect(again)

func ready(kind: String) -> bool:
    if ads[kind] != null and Time.get_ticks_msec() - int(since[kind]) > int(float(Game.CFG.store.ad_keeps) * 1000.0):
        ads[kind].destroy()
        ads[kind] = null
        _load(kind)
    return ads[kind] != null

func interstitial_ready() -> bool: return ready("interstitial")
func rewarded_ready() -> bool: return ready("rewarded")

# ---------- showing
# done.call() when the ad is gone, whether it showed or failed.
func show_interstitial(done: Callable) -> void:
    _show("interstitial", func(_earned): done.call())

# done.call(earned): earned is true only if the player watched to the reward.
func show_rewarded(done: Callable) -> void:
    _show("rewarded", done)

func _show(kind: String, done: Callable) -> void:
    if not ready(kind):
        done.call(false)
        return
    var ad = ads[kind]
    ads[kind] = null
    var got := [false, false]      # the reward was earned; the ad is gone
    var cb = _class("FullScreenContentCallback").new()
    var finish := func():
        if got[1]: return
        got[1] = true
        ad.destroy()
        up = []
        print("store: %s ad gone, reward earned %s" % [kind, got[0]])
        _load(kind)
        done.call(got[0])
    cb.on_ad_dismissed_full_screen_content = finish
    cb.on_ad_failed_to_show_full_screen_content = func(err):
        push_warning("AdMob: the %s ad did not show (%s)" % [kind, _why(err)])
        got[0] = false
        finish.call()
    ad.full_screen_content_callback = cb
    up = [ad, cb]
    print("store: %s ad up" % kind)
    _class("MobileAds").set_app_muted(not Sfx.on())
    if kind == "rewarded":
        var listener = _class("OnUserEarnedRewardListener").new()
        listener.on_user_earned_reward = func(_item): got[0] = true
        up.append(listener)
        ad.show(listener)
    else:
        ad.show()

static func _why(err) -> String:
    return String(err.message) if err is Object and "message" in err else str(err)

func privacy_required() -> bool:
    return consent_info != null and int(consent_info.get_privacy_options_requirement_status()) == REQUIRED

func show_privacy() -> void:
    var ump: GDScript = _class("UserMessagingPlatform")
    if ump:
        ump.show_privacy_options_form(func(_err): _settle())
