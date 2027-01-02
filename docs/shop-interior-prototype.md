# Grocery interior prototype

Status: reusable prototype scene committed; not yet integrated into the default streamed world or persistent economy.

## Files
- `scripts/interiors/shop_interior.gd` — fixed-layout neighbourhood grocery interior, proximity-based HUD, four sample products, stock counts, cash checks, and `purchase_completed(product_id, price, remaining_cash)` signal.
- `scenes/shop_interior_prototype.tscn` — standalone prototype scene using the current player controller.

## Current interaction
Enter the checkout interaction area. The shop panel appears and each product has a touch-friendly **شراء** button. Purchases use the nearby player's authoritative wallet when the player exposes the wallet API; standalone preview mode retains its local prototype cash. Successful purchases decrement stock, append a debit to the player's transaction ledger, emit the purchase_completed signal, and refresh the HUD. The starting balance and shop title remain exported properties.

## Geometry
The scene builds a compact fixed grocery layout: tiled floor, plaster walls, three stocked shelving runs, checkout counter/register, sign panel and interior light. Structural surfaces have box collision. This is a reusable layout prototype, not a finished production interior asset.

## Integration required
1. Add a shop entrance/door interaction to a streamed building without changing geographic footprints or blocking the pavement.
2. Load this scene on entry and return the player to the exact exterior doorway position on exit.
3. The player inventory is now connected: a successful purchase adds one item, and inventory-capacity rejection occurs before payment or stock decrement. Inventory is included in the atomic player session save.
4. Shop stock itself is still prototype-local and resets when the interior is recreated; it needs a stable shop ID and persistent per-shop stock storage.
5. Add a streamed-building entrance/door interaction, exact exterior return position, and a clear exit interaction; test mobile touch controls.
6. Replace sample product names/prices with a location-appropriate catalogue; these values are placeholders, not real-world price claims.

## Validation status
Source-level integration and a dedicated headless regression have been added: affordable purchase, insufficient funds, exact-balance purchase, unknown product, out-of-stock, stock decrement, HUD refresh, signal amount, wallet-ledger debit, inventory insertion, and full-stack rejection. CI execution is pending; this is not yet a runtime-verified or world-integrated production shop. No Android device test has been performed. Do not mark the shop system production-ready until those checks pass.
