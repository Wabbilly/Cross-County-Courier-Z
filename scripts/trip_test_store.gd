extends RefCounted
# The trip test's check of the live store without a phone: which build goes live, which ad units it asks for, and the wiring in scripts/store_admob.gd and
# scripts/store_iap.gd against stand-ins for the two plugins that answer the way the plugins' own source says they do. It shows that our side is right,
# not that Google or Apple answer like this: that takes a phone. Run by scripts/trip_test.gd;  --only=store_live  runs just this.

var t: Node

func _init(test: Node) -> void:
    t = test

func run() -> String:
    var C: Dictionary = Game.CFG.store
    var kept: Dictionary = C.duplicate(true)
    var had: Dictionary = Game.state.settings.duplicate()
    Game.state.settings["no_ads"] = false      # (a check before this one may have bought Remove ads in its mock store)
    var error := _which_build()
    if error == "": error = _units()
    C.merge({"retry_first": 0.05, "retry_most": 0.1}, true)
    if error == "": error = await _consent()
    if error == "": error = await _ads()
    if error == "": error = await _purchase()
    C.merge(kept, true)
    Game.state.settings = had
    Store.ADMOB.stand_ins = {}
    if error == "": print("TRIP live store: only the App Store build on a phone goes live, on test ads; no ad before consent, no form in a run, ads that fail come again, rewards only for a whole ad; purchase, approval, refund, restore and no internet (with stand-ins for the plugins)")
    return error

func _which_build() -> String:
    for system in ["macOS", "Linux", "Windows"]:
        for editor in [true, false]:
            if Store.mode_for(system, false, editor) != "off": return "the %s build would open the store" % system
    if Store.mode_for("iOS", true, false) != "off": return "the test app would open the store"
    if Store.mode_for("iOS", false, false) != "live": return "the App Store build would not open the store"
    if OS.get_name() != "iOS" and (Store.ads != null or Store.iap != null): return "the live store is running on this computer"
    return ""

func _units() -> String:
    var C: Dictionary = Game.CFG.store
    if C.ids != "test": print("TRIP note: this build asks for the REAL ad units (CFG.store.ids). Only right in a release build.")
    var ids: String = C.ids
    var real: Dictionary = C.ios.real
    C.ids = "test"
    var error := ""
    for v in Store.unit_ids("iOS").values():
        if not String(v).begins_with("ca-app-pub-3940256099942544"): error = "a test build asks for an ad unit that is not Google's test one"
    C.ids = "real"
    C.ios.real = {"app_id": "ca-app-pub-1~1", "interstitial": "ca-app-pub-1/2", "rewarded": ""}
    if error == "" and Store.unit_ids("iOS") != C.ios.test: error = "a real ad unit is missing, and the test ones did not take over"
    C.ios.real.rewarded = "ca-app-pub-1/3"
    if error == "" and Store.unit_ids("iOS") != C.ios.real: error = "the real ad units are not used when they are asked for"
    C.ios.real = real
    C.ids = ids
    return error

func _wait(secs: float) -> void: await t.get_tree().create_timer(secs, true, false, true).timeout

# ---------- ads
func _fresh(status := 1) -> RefCounted:
    Fake.reset(status)
    Store.ADMOB.stand_ins = {"MobileAds": Kit, "InterstitialAdLoader": Loader, "RewardedAdLoader": Loader, "InterstitialAdLoadCallback": LoadCallback, "RewardedAdLoadCallback": LoadCallback,
        "AdRequest": Bare, "RequestConfiguration": Rules, "FullScreenContentCallback": ScreenCallback, "OnUserEarnedRewardListener": Listener, "ConsentRequestParameters": Params, "UserMessagingPlatform": Ump}
    return Store.ADMOB.new()

func _consent() -> String:
    if not (_fresh().get_script() as GDScript).installed(): return "the ad plugin's classes are not found by name"
    # not needed here: straight to one ad of each kind, with the rules set first
    var ads := _fresh(1)
    ads.start({"interstitial": "I", "rewarded": "R"}, func(): return true)
    await _wait(0.05)
    if Fake.log.slice(0, 2) != ["rules T", "initialize"] or not ads.interstitial_ready() or not ads.rewarded_ready() or Fake.asked != ["I", "R"]: return "without a form to show, the ads did not start: %s, asked %s" % [Fake.log, Fake.asked]
    # needed: nothing before the answer, and the form waits for the end of a run
    ads = _fresh(2)
    var outside := [false]
    ads.start({"interstitial": "I", "rewarded": "R"}, func(): return outside[0])
    await _wait(0.05)
    if "form" in Fake.log: return "the consent form came up during a run"
    if not Fake.asked.is_empty(): return "an ad was asked for before the consent form was answered"
    outside[0] = true
    ads.free_now()
    await _wait(0.05)
    if not "form" in Fake.log or not ads.interstitial_ready(): return "after the run the consent form or the ads did not come"
    # no internet at the first launch: no ads, then the question again, then ads
    ads = _fresh(0)
    Fake.offline = 2
    ads.start({"interstitial": "I", "rewarded": "R"}, func(): return true)
    await _wait(0.03)
    if not Fake.asked.is_empty(): return "an ad was asked for without knowing about consent"
    await _wait(0.4)
    if not ads.interstitial_ready(): return "consent was not looked up again once there was internet"
    # no internet, but settled on an earlier day
    ads = _fresh(3)
    Fake.offline = 1
    ads.start({"interstitial": "I", "rewarded": "R"}, func(): return true)
    await _wait(0.05)
    if not ads.interstitial_ready(): return "an earlier answer to the consent form did not count"
    return ""

func _ads() -> String:
    Game.state.settings["no_ads"] = true      # whoever bought Remove ads: no full-screen ad is even asked for, the reward ads are
    var bought = _fresh(1)
    bought.start({"interstitial": "I", "rewarded": "R"}, func(): return true)
    await _wait(0.05)
    Game.state.settings["no_ads"] = false
    if Fake.asked != ["R"]: return "after Remove ads the game asked for these ads: %s" % [Fake.asked]
    var ads := _fresh(1)
    Fake.no_ad = 3      # Google has no ad three times running
    ads.start({"interstitial": "I", "rewarded": "R"}, func(): return true)
    await _wait(0.6)
    if not ads.interstitial_ready() or not ads.rewarded_ready(): return "an ad that did not load was not asked for again"
    # watched to the end, closed early, failed to show
    for case in [["whole", true], ["early", false], ["fail", false]]:
        Fake.play = case[0]
        var got := []
        ads.show_rewarded(func(earned): got.append(earned))
        await _wait(0.1)
        if got != [case[1]]: return "a reward ad (%s) answered %s" % [case[0], got]
        if not ads.rewarded_ready(): return "no new reward ad was loaded after one (%s)" % case[0]
    var gone := []
    Fake.play = "whole"
    ads.show_interstitial(func(): gone.append(1))
    await _wait(0.1)
    if gone.size() != 1 or not ads.interstitial_ready(): return "a full-screen ad did not report back once, or no new one was loaded"
    # one that has been lying around too long
    var old = ads.ads.interstitial
    ads.since.interstitial = Time.get_ticks_msec() - int(float(Game.CFG.store.ad_keeps) * 1000.0) - 1000
    if ads.interstitial_ready(): return "an ad past its hour would still be shown"
    await _wait(0.05)
    if not ads.interstitial_ready() or ads.ads.interstitial == old: return "an ad past its hour was not replaced"
    return ""

# ---------- the purchase
func _shop() -> Array:
    var shop := Shop.new()
    var iap: Node = load("res://scripts/store_iap.gd").new()
    t.add_child(iap)
    iap.add_child(shop)
    var owned := []
    iap.owned.connect(func(p): owned.append(p))
    return [iap, shop, owned]

func _purchase() -> String:
    var said := []
    var hear := func(what): said.append(what)
    for case in [["entitled", "bought", 1], ["store_pending", "pending", 0], ["failed", "failed", 0], ["user-cancelled", "cancelled", 0]]:
        var s := _shop()
        await s[0].start("remove_ads", s[1], Types)
        s[1].answer = case[0]
        said.clear()
        await s[0].buy("remove_ads", hear)
        await _wait(0.05)
        var ok: bool = said == [case[1]] and s[2].size() == case[2]
        s[0].queue_free()
        if not ok: return "buying (%s) answered %s and gave %d" % [case[0], said, s[2].size()]
    # opened without internet: Buy says so and does not hang, and works once there is some
    var s := _shop()
    s[1].online = false
    await s[0].start("remove_ads", s[1], Types)
    said.clear()
    await s[0].buy("remove_ads", hear)
    await s[0].restore(hear)
    s[1].online = true
    await s[0].buy("remove_ads", hear)
    await _wait(0.05)
    s[0].queue_free()
    if said != ["offline", -1, "bought"]: return "without internet and then with it, the store answered %s" % str(said)
    # Restore: bought, refunded, never bought, and only known to the App Store itself
    for case in [[["entitled"], [], 1], [["invalid"], [], 0], [[], [], 0], [[], ["entitled"], 1]]:
        s = _shop()
        await s[0].start("remove_ads", s[1], Types)
        s[1].history = case[0]
        s[1].after_sync = case[1]
        said.clear()
        await s[0].restore(hear)
        s[0].queue_free()
        if said != [case[2]]: return "Restore with %s on the phone and %s at the App Store found %s" % [case[0], case[1], said]
    return ""

# ---------- stand-ins for the AdMob plugin
class Fake:
    static var log := []
    static var asked := []
    static var status := 1
    static var offline := 0
    static var no_ad := 0
    static var play := "whole"
    static func reset(s: int) -> void:
        log = []
        asked = []
        status = s
        offline = 0
        no_ad = 0
        play = "whole"

class Bare:
    pass

class Why:
    var message := "stand-in"

class Rules:
    var max_ad_content_rating := ""
    var test_device_ids: Array[String]

class Params:
    var tag_for_under_age_of_consent := false

class Kit:
    static func set_request_configuration(r) -> void: Fake.log.append("rules " + r.max_ad_content_rating)
    static func initialize() -> void: Fake.log.append("initialize")
    static func set_app_muted(_m: bool) -> void: pass

class LoadCallback:
    var on_ad_loaded: Callable
    var on_ad_failed_to_load: Callable

class ScreenCallback:
    var on_ad_dismissed_full_screen_content: Callable
    var on_ad_failed_to_show_full_screen_content: Callable

class Listener:
    var on_user_earned_reward: Callable

class Loader:
    func load(unit: String, _request, cb) -> void:
        Fake.asked.append(unit)
        if Fake.no_ad > 0:
            Fake.no_ad -= 1
            cb.on_ad_failed_to_load.call_deferred(Why.new())
        else: cb.on_ad_loaded.call_deferred(Ad.new())

class Ad:
    var full_screen_content_callback
    func destroy() -> void: pass
    func show(listener = null) -> void:
        if Fake.play == "fail":
            full_screen_content_callback.on_ad_failed_to_show_full_screen_content.call_deferred(Why.new())
            return
        if listener and Fake.play == "whole": listener.on_user_earned_reward.call_deferred(null)
        full_screen_content_callback.on_ad_dismissed_full_screen_content.call_deferred()

class Info:
    func get_consent_status() -> int: return Fake.status
    func get_is_consent_form_available() -> bool: return Fake.status == 2
    func get_privacy_options_requirement_status() -> int: return 1
    func update(_p, good: Callable, bad: Callable) -> void:
        if Fake.offline > 0:
            Fake.offline -= 1
            bad.call_deferred(Why.new())
        else:
            if Fake.status == 0: Fake.status = 1
            good.call_deferred()

class Form:
    func show(done: Callable) -> void:
        Fake.log.append("form")
        Fake.status = 3
        done.call_deferred(null)

class Ump:
    static var consent_information := Info.new()
    static func load_consent_form(good: Callable, _bad: Callable) -> void: good.call_deferred(Form.new())

# ---------- stand-ins for godot-iap
class Types:
    enum ProductQueryType { IN_APP }
    class ProductRequest:
        var skus: Array[String]
        var type := 0
    class RequestPurchaseIosProps:
        var sku := ""
    class RequestPurchasePropsByPlatforms:
        var apple
    class RequestPurchaseProps:
        var request
        var type := 0

class Status:
    var status := ""
    func _init(s: String) -> void: status = s

class Flow:
    signal purchase_processed(purchase: Dictionary, status)
    var shop
    func recover_purchases(finished_too := false) -> Variant:
        var out := []
        if finished_too:
            for s in shop.history:
                if s == "entitled": await shop.confirm.call({"productId": "remove_ads"}, false)
                out.append({"purchase": {"productId": "remove_ads"}, "status": Status.new(s)})
        return out

class Shop extends Node:
    signal purchase_error(error: Dictionary)
    var online := true
    var answer := "entitled"
    var history := []
    var after_sync := []
    var confirm: Callable
    var flow := Flow.new()
    func confirm_on_device_ios(options: Dictionary) -> Callable: return options.grant
    func create_purchase_flow(options: Dictionary) -> Flow:
        confirm = options.confirm_with_backend
        flow.shop = self
        return flow
    func init_connection() -> bool: return online
    func fetch_products(_r) -> Array: return [{"id": "remove_ads", "display_price": "$4.99"}]
    func sync_ios() -> bool:
        history = after_sync
        return true
    func request_purchase(props) -> void:
        var p := {"productId": props.request.apple.sku}
        if answer == "user-cancelled":
            purchase_error.emit({"code": answer})
            return
        if answer == "entitled": confirm.call(p, false)
        flow.purchase_processed.emit(p, Status.new(answer))
