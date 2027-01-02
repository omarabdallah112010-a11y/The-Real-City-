# Economy, Banking and Bank Heists — Gameplay Specification

Status: approved feature direction; implementation not yet connected to the live player/economy loop.
Target: Godot 4.3, Android-first, single-player prototype unless a multiplayer architecture is later confirmed.

## Design goals

- Banking is a persistent part of the player's economy, not a decorative menu.
- Bank branches and ATMs are physical world locations with usable interaction points.
- Bank heists are optional fictional gameplay events. They must not be required for progression.
- All money changes go through one authoritative economy service and are saved atomically.
- Police consequences reuse the existing PoliceSystem wanted-level API.
- Gameplay must remain fictional and abstract; do not model real-world bank security weaknesses, procedures, or evasion tactics.

## Economy service

Create a dedicated EconomySystem (or equivalent) with:
- cash_on_hand and bank_balance as integer game-currency values;
- validated deposit, withdrawal, transfer and reward/penalty transactions;
- rejection of negative amounts, overflow, insufficient funds and duplicate transaction IDs;
- a bounded transaction history with timestamp, type, amount and resulting balances;
- save/load integration through the project's authoritative save service once its API is identified;
- signals for balances and transaction completion so UI never edits balances directly.

Do not invent an independent save format if Instinct has already established an authoritative save system. Inspect and reuse it first.

## Bank and ATM interactions

- Branch interiors: teller counter, waiting area, service desk, signage, doors and accessible interaction prompts.
- ATM props at appropriate street/commercial locations.
- UI actions: view balances, deposit, withdraw, transfer between player-owned accounts if supported, and inspect recent transactions.
- Cash and bank balance remain distinct. Purchases must declare which source they use.
- Interaction prompts should be mobile-friendly and localized Arabic-first with English fallback.

## Optional fictional bank-heist gameplay

- Triggered only through an explicit in-game activity/mission interaction.
- Use abstract timed gameplay phases and fictional challenge prompts; do not reproduce real bank layouts, security bypasses, alarm wiring, guard procedures, or other real-world actionable methods.
- A heist state machine should define: inactive, active, alarmed, resolved, failed, and cooldown.
- The game can award a configured fictional payout on success; payout is not granted twice if the event is retried or a save reloads.
- Alarm/incident state calls WorldRoot.report_police_incident with an abstract severity and witness count. PoliceSystem owns wanted-level changes.
- Consequences may include arrest, a game-time penalty, a fine, loss of a configured portion of carried cash, and a cooldown. Do not silently erase bank deposits.
- Outcomes must be deterministic and testable, including save/load during an active or resolved event.

## World integration

- Bank branches should be placed through the existing district/POI placement pipeline, not hard-coded into the protected main scene.
- Reuse the existing interior and interaction architecture after reviewing it.
- Reuse existing player/world event hooks. Do not modify scripts/main.gd or scenes/main.tscn without explicit user approval.
- Coordinate shared economy/save/player files with Instinct before editing; do not overwrite concurrent work.

## Required tests

1. Deposits and withdrawals preserve total funds and reject invalid amounts.
2. Insufficient funds and overflow are rejected without partial mutation.
3. Transfers are atomic and transaction IDs cannot be applied twice.
4. Transaction history is bounded and correctly records resulting balances.
5. Save/load restores cash, bank balance, history and event state.
6. Heist success pays once; failure pays nothing.
7. Alarm raises wanted state through WorldRoot/PoliceSystem.
8. Police consequences affect only the configured game-economy fields.
9. UI cannot mutate economy balances except through validated service methods.

## Current integration boundary

At the time this specification was added, the repository had a PoliceSystem attached to WorldRoot, but no confirmed authoritative economy/bank service was found in the inspected gameplay scripts. The player script and save API need a fresh architecture review before implementation. This document is a design/coordination contract, not a claim that the bank, ATM, heist or save features are already playable.


## Real-world building placement and city zoning (high priority)

The city must respect the real function and location of important buildings. This is a core geographic-authenticity rule, not optional decoration.

- A police station must occupy a real police-station site or a clearly verified real-world police facility location; a hospital must occupy a real hospital site; schools, universities, fire stations, railway stations, mosques, churches, government offices, banks, malls, ports and other landmarks must likewise match their real-world function and location.
- Use licensed OpenStreetMap (OSM) points/polygons and other properly licensed geographic sources as the authoritative placement input. Preserve OSM attribution and applicable ODbL obligations. Never invent coordinates or move a landmark merely to make the level layout convenient.
- Preserve the source feature's identity, name (where available), category, coordinates/footprint, entrance/access points and source provenance in the POI dataset. Distinguish a verified facility from a generic building whose function is unknown.
- If a real facility is absent from the source data or its position is uncertain, mark it as unresolved for research; do not label a guessed building as that facility.
- The exterior building model must match the facility type and local architecture. A hospital should read visually as a hospital, a police station as a police station, and a bank as a bank, while avoiding unsupported claims that an interior is an exact replica.
- Keep ordinary residential and commercial buildings in their actual blocks and street alignments. Do not scatter landmark buildings randomly, swap their functions, or use one generic building model for every category.
- Build a POI validation report that checks duplicate facilities, category conflicts, coordinate validity, distance from source geometry, and whether a landmark has been placed in the correct district. Flag suspicious cases instead of silently correcting them.
- Use neighborhood-specific building typologies and density. Historic architecture belongs in the relevant historic areas; modern facilities and residential blocks should reflect their actual districts.
- Maintain geographic scale and continuity. Do not compress distances between landmarks or reposition facilities to fit a smaller playable map. Where detailed geometry is unavailable, use a correctly located, clearly identified proxy rather than a false precise reconstruction.

### Acceptance checks for landmark placement

1. Police stations, hospitals and other named facilities have source-backed real-world coordinates and category tags.
2. No facility category is assigned solely from a visual guess.
3. Landmark locations align with the correct roads, blocks and district data.
4. Duplicate/conflicting POIs are reported for review.
5. The game map preserves real relative distances and does not relocate landmarks for convenience.
6. Every placed landmark has a provenance/source record and a verification status.
7. Tests fail when a verified landmark is moved beyond the configured geographic tolerance or assigned the wrong category.
