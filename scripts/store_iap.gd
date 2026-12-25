extends Node
# The remove-ads purchase for live mode, through godot-iap (addons/godot-iap, read against version 4.7.0), which uses
# StoreKit 2 on iOS. The plugin is not part of this repo, so it is loaded by path when the store goes live.
# Used only by scripts/store.gd.
# There is no server: StoreKit verifies each transaction on the phone (the plugin's confirm_on_device_ios), and the
# plugin's purchase flow reports what the player owns: after a purchase, at launch for one left unfinished, and for Restore Purchases.
# Opened without internet, the game connects when Buy or Restore is pressed.

signal owned(product: String)          # the player owns this product (bought now, left unfinished earlier, or restored)
signal price_known(text: String)       # the store's own price text, e.g. "$2.99"

const WRAPPER := "res://addons/godot-iap/godot_iap.gd"
const TYPES := "res://addons/godot-iap/types.gd"

var store: Node             # GodotIapWrapper
var types: GDScript
var flow                    # the plugin's PurchaseFlow
var product := ""
var linked := false         # connected to the App Store
var waiting := Callable()   # the buy button's callback

static func installed() -> bool:
    return ResourceLoader.exists(WRAPPER) and ResourceLoader.exists(TYPES)

func start(product_id: String, stand_in: Node = null, stand_types: GDScript = null) -> void:      # (stand-ins: the trip test's, scripts/trip_test_store.gd)
    product = product_id
    types = stand_types if stand_types else load(TYPES)
    store = stand_in if stand_in else get_node_or_null("/root/GodotIapPlugin")      # enabling the plugin adds this autoload
    if store == null:
        store = load(WRAPPER).new()
        store.name = "GodotIapWrapper"
        add_child(store)
    flow = store.create_purchase_flow({
        "confirm_with_backend": store.confirm_on_device_ios({"grant": _grant}),
        "is_consumable": func(_id): return false,      # remove-ads is bought once and kept
    })
    flow.purchase_processed.connect(_on_processed)
    store.purchase_error.connect(_on_error)
    await _link()

func _link() -> bool:
    if linked: return true
    linked = await store.init_connection()
    if not linked:
        push_warning("StoreKit: could not connect to the App Store")
        return false
    await flow.recover_purchases()      # one left unfinished by a crash, or approved by a parent since
    await _ask_price()
    return true

func _ask_price() -> bool:      # StoreKit can only sell what it has looked up
    var request = types.ProductRequest.new()
    var skus: Array[String] = [product]
    request.skus = skus
    request.type = types.ProductQueryType.IN_APP
    for p in await store.fetch_products(request):
        if String(p.id) == product:
            print("store: %s costs %s" % [product, p.display_price])
            price_known.emit(String(p.display_price))
            return true
    push_warning("StoreKit: the App Store does not know the product %s" % product)
    return false

# The plugin calls this once StoreKit has verified a purchase. Returning true means "the player has been given it".
func _grant(purchase: Dictionary, _is_consumable: bool) -> bool:
    print("store: owned %s" % purchase.get("productId", ""))
    owned.emit(String(purchase.get("productId", "")))
    return true

func _answer(what: String) -> void:
    if not waiting.is_valid(): return
    var done := waiting
    waiting = Callable()
    done.call(what)

func _on_processed(_purchase: Dictionary, status) -> void:
    var s := String(status.status)
    _answer("bought" if s == "entitled" else "pending" if s == "store_pending" else "failed")

func _on_error(error: Dictionary) -> void:      # cancelled, waiting for a parent, or the store said no
    var code := String(error.get("code", ""))
    print("store: purchase answer %s (%s)" % [code, error.get("message", "")])
    _answer("cancelled" if "cancel" in code else "pending" if "deferred" in code or "pending" in code else "failed")

# done.call(how it went): "bought", "pending" (a parent has to agree first), "cancelled", "offline" or "failed". The App Store's own sheet takes it from here.
func buy(product_id: String, done: Callable) -> void:
    if not await _link() or not await _ask_price():
        done.call("offline")
        return
    waiting = done
    var props = types.RequestPurchaseProps.new()
    props.request = types.RequestPurchasePropsByPlatforms.new()
    props.request.apple = types.RequestPurchaseIosProps.new()
    props.request.apple.sku = product_id
    props.type = types.ProductQueryType.IN_APP
    store.request_purchase(props)

# done.call(how many purchases came back, or -1 if the App Store did not answer). Each one also arrives through `owned`.
func restore(done: Callable) -> void:
    if not await _link():
        done.call(-1)
        return
    var found := _owned_in(await flow.recover_purchases(true))
    if found <= 0 and await store.sync_ios():      # asks the App Store itself, which can bring up its sign-in
        found = _owned_in(await flow.recover_purchases(true))
    print("store: restore found %d" % found)
    done.call(found)

# A refunded purchase is in the list too, so only what the player still owns counts.
func _owned_in(outcomes) -> int:
    if not outcomes is Array: return -1
    return outcomes.filter(func(o): return String(o.status.status) == "entitled" and String(o.purchase.get("productId", "")) == product).size()
