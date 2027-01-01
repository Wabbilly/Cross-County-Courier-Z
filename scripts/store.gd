extends Node
# Autoload "Store": ads and the remove-ads purchase, behind one switch (Game.CFG.store.mode).
#   "off"   nothing shows and nothing is for sale: on the Mac, in the trip test and in the test app.
#   "mock"  stand-in ads (a grey card with a countdown) and an instant pretend purchase, to try the flow on a Mac.
#   "live"  the real thing on a phone: AdMob (scripts/store_admob.gd) and StoreKit 2 (scripts/store_iap.gd).
# Only the App Store build of the game on an iPhone or iPad goes live, by itself (Game.CFG.store.phone_mode, mode_for() below).
# It uses Google's test ads until Game.CFG.store.ids says "real" (unit_ids() below).
# The rules, from the overview's locked decisions:
#   - a full-screen ad only at a depot after a run has ended, never during a run, and not too often
#   - no banner ads
#   - reward ads only when the player asks for one, for everyone, buyers included
#   - one purchase removes the forced ads; Restore Purchases is in Settings

signal changed                 # something the screens show has changed (offer taken, purchase made, price known)

const ADMOB := preload("res://scripts/store_admob.gd")

var mode := "off"
var note := ""                 # why live mode is not running, if it was asked for
var says := ""                 # how the last purchase or restore went, for Settings
var in_run := false
var showing := false           # a full-screen ad is up right now
var shown := {"interstitial": 0, "rewarded": 0}      # how many of each this session (the trip test reads it)
var runs_since_ad := 0
var last_ad_ms := -1000000000
var price := ""                # the store's own price text for remove-ads, once known
var busy := false              # a purchase or restore is in flight
var ads: RefCounted            # StoreAdMob, live mode only
var iap: Node                  # StoreIap, live mode only
var card: CanvasLayer          # the mock ad

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    mode = mode_for(OS.get_name(), OS.has_feature("phonetest"), OS.has_feature("editor"))
    for a in OS.get_cmdline_user_args():      # testing:  -- --store=mock
        if a.begins_with("--store="):
            mode = a.trim_prefix("--store=")
    if mode == "live":
        _go_live()

# Which mode a build runs in. The Mac build, the trip test and the test app (feature "phonetest") get CFG.store.mode and never go live by themselves.
static func mode_for(system: String, test_app: bool, editor: bool) -> String:
    if system == "iOS" and not test_app and not editor: return String(Game.CFG.store.phone_mode)
    return String(Game.CFG.store.mode)

# The ad units to ask for: Google's public test ones, unless ids is "real" and every real one is filled in.
static func unit_ids(system: String) -> Dictionary:
    var sets: Dictionary = Game.CFG.store.android if system == "Android" else Game.CFG.store.ios
    if String(Game.CFG.store.ids) == "real" and sets.real.values().all(func(v): return String(v).begins_with("ca-app-pub-")): return sets.real
    return sets.test

func _go_live() -> void:
    var admob: GDScript = ADMOB
    var storekit: GDScript = load("res://scripts/store_iap.gd")
    if not admob.installed() or not storekit.installed():
        note = "live mode needs the AdMob and godot-iap plugins in addons/ (see docs/ios-release.md)"
        push_warning("Store: " + note)
        mode = "off"
        return
    if not OS.get_name() in ["iOS", "Android"]:
        note = "live mode only runs on a phone; using mock ads on this machine"
        mode = "mock"
        return
    print("store: %s ads" % ("real" if unit_ids(OS.get_name()) != Game.CFG.store.ios.test else "test"))
    ads = admob.new()
    ads.changed.connect(func(): changed.emit())
    ads.start(unit_ids(OS.get_name()), func(): return not in_run and not showing)
    iap = storekit.new()
    add_child(iap)
    iap.owned.connect(_on_owned)
    iap.price_known.connect(func(text: String):
        price = text
        changed.emit())
    iap.start(String(Game.CFG.store.remove_ads_product))

func enabled() -> bool:
    return mode != "off"

func no_ads() -> bool:
    return bool(Game.state.settings.get("no_ads", false))

# ---------- the run tells the store where the player is ----------
func run_started() -> void:
    in_run = true

func run_ended() -> void:
    in_run = false
    runs_since_ad += 1
    Game.state.stats["runs"] = int(Game.state.stats.get("runs", 0)) + 1
    if ads != null: ads.free_now()

# The garage calls this when it opens. A forced ad may show here, and only here.
func at_depot() -> void:
    if not _interstitial_due():
        return
    showing = true
    shown.interstitial += 1
    runs_since_ad = 0
    if mode == "mock":
        _mock_card("Full-screen ad", "A full-screen ad would play here.\nOnly at a depot, after a run.", func(_earned): _ad_closed())
    else:
        ads.show_interstitial(_ad_closed)

func _interstitial_due() -> bool:
    var c: Dictionary = Game.CFG.store
    if not enabled() or no_ads() or in_run or showing:
        return false
    if int(Game.state.stats.get("runs", 0)) < int(c.grace_runs) or runs_since_ad < int(c.interstitial_every_runs):
        return false
    if Time.get_ticks_msec() - last_ad_ms < int(float(c.interstitial_min_seconds) * 1000.0):
        return false
    return mode == "mock" or ads.interstitial_ready()

func _ad_closed() -> void:
    showing = false
    last_ad_ms = Time.get_ticks_msec()
    changed.emit()

# ---------- reward ads: only ever from a button the player pressed, for everyone, also those who bought Remove ads. Three things give one:
# the boosted take on the board after a run (Depot.boost), a free fill on Service (Depot.free_left) and the load back after a wreck (SaveLoad).
func can_reward() -> bool:
    return enabled() and not in_run and not showing and (mode == "mock" or ads.rewarded_ready())

func reward(text: String, give: Callable) -> void:      # give is called once, when the ad was watched to the end
    if not can_reward():
        return
    showing = true
    shown.rewarded += 1
    var done := func(earned: bool):
        showing = false
        last_ad_ms = Time.get_ticks_msec()      # no forced ad on the heels of one you chose to watch
        if earned:
            give.call()
            Sfx.play("cash")
        changed.emit()
    if mode == "mock":
        _mock_card("Reward ad", "A reward ad would play here.\n" + text, done)
    else:
        ads.show_rewarded(done)

# ---------- remove ads ----------
func buy_remove_ads() -> void:
    if not enabled() or no_ads() or busy:
        return
    if mode == "mock":
        _on_owned(String(Game.CFG.store.remove_ads_product))
        return
    busy = true
    says = ""
    changed.emit()
    iap.buy(String(Game.CFG.store.remove_ads_product), func(how: String):
        busy = false
        says = {"offline": NO_STORE, "failed": "The purchase did not go through. Please try again.",
            "pending": "Waiting for approval. The ads go away as soon as it is given."}.get(how, "")
        changed.emit())

const NO_STORE := "The App Store did not answer. Check the internet connection and try again."

# done.call(number of purchases found, or -1 if the App Store did not answer). Mock mode restores whatever a mock purchase set earlier in this save.
func restore(done: Callable) -> void:
    if not enabled() or busy:
        done.call(0)
        return
    if mode == "mock":
        done.call(1 if no_ads() else 0)
        return
    busy = true
    says = ""
    changed.emit()
    iap.restore(func(found: int):
        busy = false
        changed.emit()
        done.call(found))

func _on_owned(product: String) -> void:
    if product != String(Game.CFG.store.remove_ads_product):
        return
    if not no_ads():
        Game.state.settings["no_ads"] = true
        Game.save_game()
    changed.emit()

func price_text() -> String:
    return price if price != "" else String(Game.CFG.store.remove_ads_price_hint)

# Privacy choices (the ad consent form), where the law asks for a way back into it. Live mode only.
func privacy_available() -> bool:
    return mode == "live" and ads != null and ads.privacy_required()

func show_privacy() -> void:
    if privacy_available():
        ads.show_privacy()

# ---------- the stand-in ad ----------
func _mock_card(title: String, text: String, done: Callable) -> void:
    card = CanvasLayer.new()
    card.layer = 100
    add_child(card)
    var shade := ColorRect.new()
    shade.color = Color("3a3d42")
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    card.add_child(shade)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.add_child(center)
    var v := UI.vbox(12)
    v.custom_minimum_size = Vector2(300, 0)
    center.add_child(v)
    v.add_child(UI.label(title.to_upper(), 13, UI.MUT))
    v.add_child(UI.label(text, 18))
    var close := UI.button("", true, 17)
    close.custom_minimum_size = Vector2(0, 54)
    close.disabled = true
    v.add_child(close)
    var left: float = Game.CFG.store.mock_seconds
    var finish := func():
        if is_instance_valid(card):
            card.queue_free()
        card = null
        done.call(true)
    close.pressed.connect(finish)
    while left > 0.0 and is_instance_valid(close):
        close.text = "Close in %d" % int(ceil(left))
        await get_tree().create_timer(0.25, true, false, true).timeout
        left -= 0.25
    if is_instance_valid(close):
        close.text = "Close"
        close.disabled = false
