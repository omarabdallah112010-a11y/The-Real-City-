# Job Selection and Career System

## Status and scope
Approved gameplay specification. This document defines the player-facing job-selection and career system; it does not claim that jobs are implemented or playable yet.

## Player job board / career menu
- Provide an Arabic RTL-ready job browser reachable from suitable in-world locations and a simple career menu.
- Show each job's title, category, workplace/dispatch location, short description, duties, schedule, expected in-game pay, requirements, reputation/skill prerequisites, and current status.
- Statuses: available, locked (with a clear reason), applied, active, on-shift, off-shift, suspended/ended where supported.
- Let the player inspect a job before applying, accept one primary active job at a time initially, and resign/switch jobs through an explicit confirmation flow. Do not silently erase progress when changing jobs.
- Keep casual gigs and one-off tasks separate from a primary career where appropriate.

## Initial playable job families
Implement a small complete vertical slice first, then expand:
1. Delivery worker: accept dispatches, collect an order, navigate to the destination, deliver, and receive a recorded payout.
2. Taxi driver: accept a passenger/dispatch, pick up and drop off at valid stops, and settle fare/reputation.
3. Mechanic/workshop assistant: accept a repair/service ticket, perform supported interaction steps, and complete the ticket.
4. Shop/café worker: shift-based tasks such as serving customers, stocking or checkout, only when those interactions exist.
5. Public transport and other driving jobs can follow once the relevant vehicle and route systems are playable.

Do not list a job as available if its required gameplay loop, workplace, or core interactions are placeholders. Display future careers as clearly marked unavailable/coming later, or omit them.

## Career progression
- Track job-specific experience, skill, reputation, completed shifts/contracts, and unlocks.
- Progression should reward reliable completion, not grind or repetitive exploit loops.
- Job difficulty, pay, working hours, and requirements must be data-driven and balanced centrally.
- The player can change career without losing unrelated progress; completed work history remains in the career record.

## Time, money, world and save integration
- Use the existing in-game clock for shift windows, workplace opening hours, deadlines and day rollover.
- Pay must use the authoritative in-game economy/ledger. Record each payout with a unique transaction/contract ID and grant it exactly once.
- Persist selected job, active shift/contract, objective progress, job XP/skills/reputation, completed history and payout state through the existing save system.
- Reloading must restore or safely reconcile an active contract; never duplicate wages or reset completed objectives.
- Connect to real workplace/dispatch POIs and current player interaction APIs. Do not invent parallel economy, clock, save, inventory or interaction systems.

## UI and usability
- Mobile-first, readable Arabic RTL job list and job detail view.
- Include clear Apply/Accept, Start Shift, Pause/End Shift, and Resign/Switch actions according to the supported state.
- Show current shift, objective, destination, progress, pay basis and next action in the HUD without obscuring driving or movement controls.
- Provide clear feedback for locked requirements, closed workplaces, unavailable shifts and failed/expired contracts.

## Acceptance tests
- A player can browse, inspect and select an available job.
- Locked jobs explain their requirements and cannot be accepted.
- The selected job and career progress survive save/reload.
- Shift availability follows the world clock and workplace schedule.
- Completing a valid task pays exactly once, including after reload/repeated signals.
- Leaving or switching a job preserves completed history and does not duplicate or claw back legitimate pay.
- Each advertised job has a complete playable loop, correct POI/interaction hooks and mobile controls.
- No job is advertised as playable before its dependencies pass their tests.

## Implementation order
1. Audit current main branch for economy/ledger, save/load, world clock, POI registry, interaction framework, UI navigation, vehicle controllers and existing job code.
2. Report exact existing files, APIs, ownership and any active Instinct work before editing shared systems.
3. Implement a shared job data/registry and selection UI only after confirming current UI and save conventions.
4. Complete one job loop end-to-end (delivery is a reasonable first vertical slice if its dispatch/route interactions exist), then add other jobs incrementally.
5. Run Godot 4.3 import, focused automated tests, scene/runtime tests and Android device tests; report exact commands and exit codes.

## Asset and scope constraints
- Use original Egyptian/Alexandria-appropriate workplaces, signage, vehicles and uniforms; do not copy proprietary game assets.
- Preserve the real geographic footprint and route distances; streaming must not compress the city.
- Keep the system optional and integrated with daily life, not a mandatory linear campaign.
