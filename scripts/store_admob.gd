extends RefCounted
# AdMob for live mode, through the Poing Studios plugin (addons/admob, written against version 5.2.0).
# The plugin is not part of this repo, so nothing here names its classes directly: they are looked up by name when the
# store goes live. That keeps the game loading with or without the plugin. Used only by scripts/store.gd.
# Flow: ask for ad consent (Google's consent form, which also carries Apple's tracking prompt), start the SDK, then keep
# one full-screen ad and one reward ad loaded. No banners are ever requested.

var cfg := {}
var consent_info            # ConsentInformation
var interstitial            # InterstitialAd
var rewarded                # RewardedAd
var started := false
var keep := []              # callback objects the plugin holds only weakly

static func _class(name: String) -> GDScript:
    for c in ProjectSettings.get_global_class_list():
        if String(c["class"]) == name:
            return load(String(c["path"]))
    return null

static func installed() -> bool:
    return _class("MobileAds") != null and _class("InterstitialAdLoader") != null and _class("RewardedAdLoader") != null

# unit_cfg: {"interstitial": ad unit id, "rewarded": ad unit id}
func start(unit_cfg: Dictionary) -> void:
    cfg = unit_cfg
    var ump: GDScript = _class("UserMessagingPlatform")
    var params = _class("ConsentRequestParameters").new()
    params.tag_for_under_age_of_consent = false
    consent_info = ump.get("consent_information") if ump else null
    if consent_info == null:
        _start_sdk()
        return
    consent_info.update(params, func():
        if consent_info.get_is_consent_form_available() and int(consent_info.get_consent_status()) == 2:      # ConsentStatus.REQUIRED
            ump.load_consent_form(func(form): form.show(func(_err): _start_sdk()), func(_err): _start_sdk())
        else:
            _start_sdk()
    , func(_err): _start_sdk())

func _start_sdk() -> void:
    if started:
        return
    started = true
    _class("MobileAds").initialize()
    _load_interstitial()
    _load_rewarded()

func _load_interstitial() -> void:
    var cb = _class("InterstitialAdLoadCallback").new()
    cb.on_ad_failed_to_load = func(err): push_warning("AdMob: no full-screen ad (%s)" % str(err.message))
    cb.on_ad_loaded = func(ad): interstitial = ad
    keep.append(cb)
    _class("InterstitialAdLoader").new().load(String(cfg.interstitial), _class("AdRequest").new(), cb)

func _load_rewarded() -> void:
    var cb = _class("RewardedAdLoadCallback").new()
    cb.on_ad_failed_to_load = func(err): push_warning("AdMob: no reward ad (%s)" % str(err.message))
    cb.on_ad_loaded = func(ad): rewarded = ad
    keep.append(cb)
    _class("RewardedAdLoader").new().load(String(cfg.rewarded), _class("AdRequest").new(), cb)

func interstitial_ready() -> bool:
    return interstitial != null

func rewarded_ready() -> bool:
    return rewarded != null

# done.call() when the ad is gone, whether it showed or failed.
func show_interstitial(done: Callable) -> void:
    if interstitial == null:
        done.call()
        return
    var ad = interstitial
    interstitial = null
    var cb = _class("FullScreenContentCallback").new()
    var finish := func():
        ad.destroy()
        _load_interstitial()
        done.call()
    cb.on_ad_dismissed_full_screen_content = finish
    cb.on_ad_failed_to_show_full_screen_content = func(_err): finish.call()
    ad.full_screen_content_callback = cb
    ad.show()

# done.call(earned): earned is true only if the player watched to the reward.
func show_rewarded(done: Callable) -> void:
    if rewarded == null:
        done.call(false)
        return
    var ad = rewarded
    rewarded = null
    var got := [false]
    var listener = _class("OnUserEarnedRewardListener").new()
    listener.on_user_earned_reward = func(_item): got[0] = true
    var cb = _class("FullScreenContentCallback").new()
    var finish := func():
        ad.destroy()
        _load_rewarded()
        done.call(got[0])
    cb.on_ad_dismissed_full_screen_content = finish
    cb.on_ad_failed_to_show_full_screen_content = func(_err): finish.call()
    ad.full_screen_content_callback = cb
    keep = [listener, cb]
    ad.show(listener)

func privacy_required() -> bool:
    return consent_info != null and int(consent_info.get_privacy_options_requirement_status()) == 2      # PrivacyOptionsRequirementStatus.REQUIRED

func show_privacy() -> void:
    var ump: GDScript = _class("UserMessagingPlatform")
    if ump:
        ump.show_privacy_options_form(func(_err): pass)
