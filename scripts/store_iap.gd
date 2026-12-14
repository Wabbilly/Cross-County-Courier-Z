extends Node
# The remove-ads purchase for live mode, through godot-iap (addons/godot-iap, written against version 4.6.2), which uses
# StoreKit 2 on iOS. The plugin is not part of this repo, so it is loaded by path when the store goes live.
# Used only by scripts/store.gd.
# There is no server: StoreKit verifies each transaction on the phone (the plugin's confirm_on_device_ios), and the
# plugin's purchase flow reports what the player owns: after a purchase, at launch, and for Restore Purchases.

signal owned(product: String)          # the player owns this product (bought now, found at launch, or restored)
signal price_known(text: String)       # the store's own price text, e.g. "$2.99"

const WRAPPER := "res://addons/godot-iap/godot_iap.gd"
const TYPES := "res://addons/godot-iap/types.gd"

var store: Node             # GodotIapWrapper
var types: GDScript
var flow                    # the plugin's PurchaseFlow
var product := ""
var waiting := Callable()   # the buy button's callback

static func installed() -> bool:
    return ResourceLoader.exists(WRAPPER) and ResourceLoader.exists(TYPES)

func start(product_id: String) -> void:
    product = product_id
    types = load(TYPES)
    store = get_node_or_null("/root/GodotIapPlugin")      # enabling the plugin adds this autoload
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
    if not await store.init_connection():
        push_warning("StoreKit: could not connect to the App Store")
        return
    await flow.recover_purchases()      # anything bought earlier, or left unfinished by a crash
    var request = types.ProductRequest.new()
    var skus: Array[String] = [product]
    request.skus = skus
    request.type = types.ProductQueryType.IN_APP
    for p in await store.fetch_products(request):
        if String(p.id) == product:
            price_known.emit(String(p.display_price))

# The plugin calls this once StoreKit has verified a purchase. Returning true means "the player has been given it".
func _grant(purchase: Dictionary, _is_consumable: bool) -> bool:
    owned.emit(String(purchase.get("productId", "")))
    return true

func _on_processed(_purchase: Dictionary, status) -> void:
    if waiting.is_valid() and String(status.status) != "store_pending":
        var done := waiting
        waiting = Callable()
        done.call(String(status.status) in ["entitled", "verified", "linked"])

func _on_error(_error: Dictionary) -> void:      # cancelled, or the store said no
    if waiting.is_valid():
        var done := waiting
        waiting = Callable()
        done.call(false)

# done.call(ok). The App Store's own sheet takes it from here.
func buy(product_id: String, done: Callable) -> void:
    waiting = done
    var props = types.RequestPurchaseProps.new()
    props.request = types.RequestPurchasePropsByPlatforms.new()
    props.request.apple = types.RequestPurchaseIosProps.new()
    props.request.apple.sku = product_id
    props.type = types.ProductQueryType.IN_APP
    store.request_purchase(props)

# done.call(how many purchases came back). Each one also arrives through `owned`.
func restore(done: Callable) -> void:
    var outcomes = await flow.recover_purchases(true)
    done.call(outcomes.size() if outcomes is Array else 0)
