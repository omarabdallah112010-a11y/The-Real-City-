# Bicycle Purchase and Ownership

Status: gameplay specification; this document does not claim that a bicycle shop, economy, inventory, or rideable bicycle is already implemented.

## Player experience

- Add bicycle shops as discoverable, walk-in commercial locations in suitable Alexandria districts. Use generic shop identities until a real shop's current existence and location are verified from a reliable source.
- The player can browse a catalogue, inspect a bicycle preview, compare specifications, and see the full price before purchase.
- Purchase requires an explicit confirmation. The transaction must check the current player balance and deduct money exactly once; insufficient funds must leave both balance and ownership unchanged.
- After purchase, add the bicycle to the player's persistent owned-vehicle inventory and make it available at the shop pickup point or the player's designated bicycle parking/storage location.
- The player can mount, dismount, ride, park, retrieve, and select an owned bicycle. A bicycle must not appear as owned merely because its catalogue card was opened.
- Save ownership, selected bicycle, parked location, and supported condition/customisation state through the existing save system. Never introduce a parallel save format.

## Initial catalogue

Create several original, Android-ready bicycle classes with distinct silhouettes and handling:
1. City/commuter bicycle — practical everyday riding.
2. Mountain bicycle — robust frame and wider tyres.
3. Road bicycle — lightweight frame and narrow tyres.
4. Folding bicycle — compact commuter option.

Each catalogue entry needs a stable item ID, display name, original 3D asset reference, price from one central balance table, handling profile, and availability metadata. Prices are provisional game-balance data and should be configurable; do not imply real-world market pricing.

## Interaction and riding

- Shop interaction opens a readable Arabic RTL catalogue with touch-friendly cards and a clear purchase confirmation.
- Use the existing player interaction/economy/inventory/vehicle services after inspecting their actual APIs. If one is absent, keep the bicycle catalogue and transaction service modular and record the integration blocker.
- Riding must use a dedicated bicycle controller with acceleration, braking, steering, turning stability, collision handling, mount/dismount transitions, and appropriate rider animation. Do not treat a bicycle as a reskinned car.
- Prevent unsafe or impossible states: reject purchase if the item is unavailable, reject duplicate ownership where the item is unique, and never deduct money on failed spawn/save.
- Keep bicycle collision and visual geometry separate where practical. Provide LODs and sensible collision shapes for Android.

## Persistence and transaction integrity

- Use a unique transaction ID and an idempotent purchase operation.
- Validate item ID, availability, and balance at the authoritative purchase service.
- Apply debit and ownership grant as one logical transaction; if persistence fails, roll back or avoid committing either side.
- Repeated taps, duplicate signals, reloads, or interrupted UI must not charge twice.
- Save/load tests must verify that owned bicycles remain available and parked/retrievable after reload.

## Acceptance tests

- Catalogue preview does not charge money or grant ownership.
- Successful purchase deducts the configured amount once and grants the correct bicycle.
- Insufficient balance, invalid item ID, unavailable stock, or failed persistence changes neither balance nor ownership.
- Repeated purchase requests with the same transaction ID do not double-charge.
- Purchased bicycle can be spawned/retrieved, mounted, ridden, dismounted, parked, and retrieved again.
- Ownership and balance survive save/reload.
- Mobile controls, collision, and performance are checked in Godot and on Android hardware; do not claim device verification without a real device test.

## Integration dependencies

Before implementation, inspect the current main branch for the actual economy/player money, save service, interaction/shop framework, inventory/owned-vehicle registry, player animation and vehicle controller. Coordinate with the contributor working on those files. Do not edit protected launch files without showing Omar the diff and receiving explicit approval.
