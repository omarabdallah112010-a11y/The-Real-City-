# Vehicle Dealerships, Purchases and Ownership

Status: implementation contract. This document does not claim that dealerships, the economy, vehicle inventory, or all vehicle controllers are already playable.

## Scope

Build one coherent vehicle ownership and purchasing system for:
- Bicycles: city/commuter, mountain, road and folding.
- Motorcycles: scooter, commuter motorcycle and sport motorcycle; add locally appropriate variants where supported by the vehicle catalogue.
- Cars: compact/economy, sedan, hatchback, SUV, pickup/utility, sports and taxi/service variants where the game supports their use.

The catalogue should use original game-ready assets and fictional in-game model names unless a real brand/model is intentionally included with appropriate trademark/licensing review. Do not copy GTA assets or unlicensed vehicle models.

## Dealerships and showrooms

- Provide distinct bicycle shops, motorcycle showrooms and car dealerships, with suitable storefronts and interiors.
- Place dealerships in plausible Alexandria commercial areas. Use generic fictional dealership names until real business existence and location are verified.
- Each showroom has a category-filtered catalogue, vehicle display/3D preview, readable specifications, in-game price, availability and purchase interaction.
- Different vehicle classes should have meaningful differences in dimensions, acceleration, top speed, braking, handling, passenger capacity, storage and fuel/energy use where those systems exist.
- The player can inspect the vehicle before paying. Previewing never changes money or ownership.

## Purchase flow

1. Player enters a showroom and interacts with the sales desk or vehicle display.
2. Catalogue displays the selected vehicle, specs and full in-game price.
3. Player confirms purchase explicitly.
4. Transaction service validates stable item ID, stock/availability and current player balance.
5. Debit and ownership grant are committed as one logical idempotent transaction.
6. Player receives a delivery/pickup notification and the vehicle is made available at a designated showroom exit, garage or bicycle pickup/parking point.

Insufficient funds, unavailable stock, invalid item IDs, failed save or failed spawn must not silently charge the player. Repeated taps, duplicate signals, reloads and retries must never double-charge. Use unique transaction IDs and an authoritative purchase service.

## Ownership, garages and use

- Persist owned vehicle IDs, selected vehicle, storage/parking location, condition, supported customisation and purchase history using the existing save system.
- Provide suitable storage: bicycle parking, motorcycle parking and garages/parking spaces for cars.
- The player can retrieve, spawn, mount/enter, ride/drive, dismount/exit, park and store owned vehicles.
- Owned vehicles must not be spawned as free duplicates. Define recovery rules for vehicles left far away, while preserving the player's ownership.
- Support multiple owned vehicles and switching between them through an ownership/garage interface.
- Vehicle damage, repair and maintenance can integrate with the existing/future workshop system; do not expose repair options until implemented.
- Keep vehicle classes mechanically distinct: bicycle controller, motorcycle controller and car controller, with separate handling and animation states rather than one generic controller.
- Include passenger capacity and entry/exit points for cars where supported. Motorcycles and bicycles need suitable rider mounting/dismounting animations.

## Vehicle visual quality and Android performance

- Use detailed original models with realistic proportions, tyres/wheels, frames, body panels, windows, lights, mirrors, seats, dashboards and material variation appropriate to each class.
- Keep high-detail source meshes separate from runtime meshes. Provide LODs, efficient materials, collision proxies and shadow/visibility controls. Optimise without visibly stripping important silhouette or surface detail.
- Include vehicle-specific sounds and animations when available; do not represent missing features as complete.
- All assets must have documented provenance and a licence compatible with project use. Prefer original procedural/authored assets or clearly licensed assets.

## Economy and save integration

- Centralise all in-game prices and balance data in a configurable catalogue; do not hardcode prices into UI.
- Prices are fictional game-balance values, not real-world price claims. Initial values can be tuned later.
- Integrate with the project's existing money, save, interaction, inventory/owned-vehicle and vehicle spawning services. Inspect their actual APIs first; never invent parallel incompatible services.
- If any dependency is missing, implement isolated, testable modules and document the exact integration blocker.

## Acceptance tests

- Browsing/previewing never deducts money or grants ownership.
- A successful purchase deducts the correct configured amount once and grants exactly one matching vehicle.
- Insufficient balance, invalid item, unavailable stock, failed persistence or failed spawn does not charge the player or create phantom ownership.
- Duplicate requests with the same transaction ID cannot double-charge or duplicate the vehicle.
- Ownership, money, selected vehicle and stored location survive save/reload.
- Each vehicle class can be retrieved, mounted/entered, controlled, exited/dismounted, parked and retrieved again.
- Collision and controller behaviour are checked in Godot; Android controls and performance are tested on actual hardware before claiming device readiness.

## Integration and coordination

Before implementation, inspect the latest main branch and identify actual economy/player money, save, shop/interaction, owned-vehicle registry, vehicle controller, garage and animation APIs. Coordinate with contributors actively editing these systems. Keep bicycle, motorcycle and car assets/controllers modular where possible. Do not edit protected launch files without showing Omar the diff and receiving explicit approval.


## 2027-01-01 implementation checkpoint

A first isolated, data-only catalogue now exists:
- `scripts/vehicles/vehicle_catalogue.gd` — eight fictional entries across bicycles, motorcycles and cars, stable IDs, Arabic/English display names, placeholder game prices and class-specific baseline specifications.
- `scripts/vehicles/vehicle_catalogue_test.gd` — regression checks for catalogue validity, class/category filtering, lookup behaviour and defensive-copy isolation.

This is not yet a playable dealership or ownership system. No money is charged, no vehicle is spawned, and no ownership is saved. The repository did not expose an authoritative economy/save/vehicle-ownership API during this inspection, so the module intentionally avoids inventing parallel persistence or transaction systems.

Godot test command:
`godot --headless --path . --script res://scripts/vehicles/vehicle_catalogue_test.gd`

Integration gate: Instinct should inspect current player/economy/save/vehicle work on latest main, run the test command, and report the exact existing service APIs or confirm which are still absent. Then propose the smallest integration path before adding purchase/ownership writes. Prices are placeholders for later balancing, not real-world prices.
