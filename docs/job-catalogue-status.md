# Career catalogue implementation status

Snapshot: 2027-01-02, branch `main`.

## Implemented foundation

- `scripts/jobs/job_catalogue.gd` defines a small data-driven catalogue for delivery worker, taxi driver and mechanic assistant.
- Each entry has a stable ID, Arabic title, category, workplace type, availability status, required systems and an Arabic explanation when unavailable.
- The catalogue returns defensive copies and rejects unknown IDs.
- `scripts/jobs/job_catalogue_test.gd` checks metadata validity, defensive copies and acceptance gating.
- `.github/workflows/godot-regression.yml` runs this focused regression.

## Availability is intentionally conservative

All three careers remain `coming_soon`. No job is currently advertised as playable because the complete workplace/dispatch loop, objective interactions, exactly-once payout and career save/reload integration have not been verified end to end.

The catalogue is data only. It is not yet connected to a player-facing career menu, a workplace POI, a job contract runtime, or the session save coordinator.

## Next implementation gates

1. Confirm a verified workplace/dispatch POI and its stable ID.
2. Build one complete delivery loop with pickup, route destination, delivery validation and a single payout.
3. Add a versioned career-progress component and include it in the existing player/session save contract with rollback-safe restore.
4. Add mobile-first Arabic RTL selection/objective UI only after the loop is genuinely playable.
5. Test repeated completion signals and save/reload to prove a contract cannot pay twice.
6. Mark a career available only after all of the above pass.

Do not infer a real shop/workplace name or location from a generic building. Keep the existing authoritative wallet, inventory, world clock and save store; do not create parallel economy or persistence systems.
