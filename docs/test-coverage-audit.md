# The Real City — Test Coverage Audit

**Audit date:** 2027-01-02  
**Scope:** Current `main` source tree and the available GitHub Actions evidence.  
**Important:** This audit distinguishes tests that actually ran from tests merely listed in CI. It does not claim that the current HEAD has passed runtime tests.

## 1. Confirmed historical CI evidence

The most recent available runtime run found during this audit was against commit `df330db63eb84ad8abe89f625f00fdb6de218215`:

- Godot 4.3 project resource import: **passed**.
- The regression job reached the world-streaming test and completed its 17 checks, but the job **failed** on the assertion `crossing one tile loads the new edge column`.
- The log shows the loaded chunk count increased from 25 to 30 after the one-tile move, while `loads_total` stayed at 4 because district sections are built incrementally. The test compared the completion counter rather than the resident loaded-chunk count.
- Other earlier tests in that job reported PASS, including Alexandria walk-up, coastal-villa, facade selection, vehicle catalogue, metric projection, police system, and OSM facade-detail checks.
- Android debug export on the same commit: **passed**. Godot export, APK archive verification, signature verification, SHA-256 generation, package metadata inspection, and artifact upload all succeeded. This is a CI debug APK build, not a physical-device gameplay test.

## 2. Changes made during this audit

- Corrected the world-streaming regression assertion to compare resident loaded chunks (`loaded`) rather than `loads_total`, which also waits for incremental district-section completion.
- Expanded `.github/workflows/godot-regression.yml` to invoke every existing `*_test.tscn` scene (28 scenes total), add the standalone activity-progression and verified-shop-sign tests, and run renderer-dependent district/collision tests under Xvfb with the OpenGL compatibility driver.
- The workflow now contains 28 scene test invocations and 9 direct GDScript test invocations. Many scene tests run their paired test scripts, so the 37 existing `*_test.gd` files are represented across these two paths.

## 3. Follow-up CI run and second regression-test defect

A follow-up GitHub Actions run was available:

- Run: [Godot headless regressions #53256450444](https://github.com/omarabdallah112010-a11y/The-Real-City-/actions/runs/53256450444)
- Tested commit: `8d41ddc87908b2626337b8f89e59237ef04a1852`.
- Project resource import: **passed**.
- The deterministic test step reached the player-human visual test. Prior tests in the same step reported PASS, including activity progression (swimming skill improves, running skill improves, and the two skill tracks remain independent), world clock, weather, bus stop, kiosk, traffic signal, road surface, and district rebuild checks.
- The player-human test itself reported **18 checks, 0 assertion failures**, but printed `RESULT: FAIL` and exited with code 1. Inspection found a test bookkeeping defect: the test had 18 assertions but compared the count against 19 for its printed result and 16 for its process exit code.
- Fixed `scripts/characters/player_human_visual_test.gd` on current `main` to define `EXPECTED_CHECKS := 18` and use the same value for both the printed result and process exit code.
- Because the test process exited at this point, later scene tests and the renderer-dependent Xvfb/OpenGL step in that run were not reached.

## 4. Current execution status

Current audit HEAD at the time of this update: `703dce0992c7f7cb84852c8bbfb40ddd0885f6ca`.

The player-human test-count fix is committed on main. New Actions executions have been created:

- [Godot headless regressions #53256679164](https://github.com/omarabdallah112010-a11y/The-Real-City-/actions/runs/53256679164) on the test-fix commit `874cbb89c2dec8a283cd82358447789599620132`: in progress at last check.
- [Android APK debug export #53256679193](https://github.com/omarabdallah112010-a11y/The-Real-City-/actions/runs/53256679193) on the same test-fix commit: in progress at last check.
- [Godot headless regressions #53256725534](https://github.com/omarabdallah112010-a11y/The-Real-City-/actions/runs/53256725534) on current HEAD `703dce0992c7f7cb84852c8bbfb40ddd0885f6ca`, which also raises the test job timeout from 20 to 30 minutes: in progress at last check.

Until those runs complete, the corrected player-human test, world-streaming assertion correction, full 28-scene suite, renderer-dependent batch, and current-source APK export remain **unverified**. The previous Android debug APK success on older commits is not a physical-device test.

Godot also emitted repeated `Parameter "m" is null` rendering-server diagnostics during some scene teardown paths. These did not correspond to failed assertions in the captured run, but they remain warnings/errors to isolate and review rather than silently ignore.


## 4. Areas still lacking meaningful end-to-end coverage

Existing component tests do not establish that the full game works. The following still need integration/runtime tests:

- Player land movement, swimming-area entry/exit, sprint input, jump, camera-relative movement, touch controls, and phone UI in a real running scene.
- Activity progression through actual player movement, save/load persistence through the eventual save manager, and fatigue integration when a fatigue service exists.
- NPC spawning, schedules, navigation, interaction, and population scaling.
- Shop interior entry/exit and usable shop interactions.
- Police incident dispatch and patrol behavior; current tests validate wanted-state logic and a render-only patrol-car model, not a complete dispatch simulation.
- Actual main-scene boot, play loop, pause/resume, scene transitions, and error-free shutdown.
- Android physical-device input, thermal/performance behavior, memory pressure, and sustained frame-time profiling.
- Online accounts, multiplayer, server-authoritative economy, anti-cheat, telemetry, owner dashboard, and per-player cumulative playtime. These are specifications/handoffs, not implemented-and-tested features.
- Visual quality and geographic fidelity of Alexandria districts, facades, roads, sea, and landmarks require rendered visual review; headless assertions cannot prove visual realism.

## 5. Required next validation

1. Run the updated Godot regression workflow against the current `main` HEAD and preserve the complete logs.
2. Fix each genuine runtime failure; do not weaken assertions merely to obtain a green build.
3. Confirm all 28 scene tests and 9 direct test invocations complete successfully.
4. Run the Android debug export workflow against that same source commit.
5. Perform a physical Android install/play test before claiming device readiness.
6. Keep unimplemented systems labelled as pending rather than tested or complete.


## 5. Renderer regression findings and corrections — 2027-01-02

- Godot run [#53256725534](https://github.com/omarabdallah112010-a11y/The-Real-City-/actions/runs/53256725534) completed with failure on commit `703dce0992c7f7cb84852c8bbfb40ddd0885f6ca`. The deterministic batch passed, but the renderer-dependent district test failed five assertions.
- Root cause 1: `scripts/district/district_test.gd` selected the first key in the full-country district registry rather than the tile whose district ID is `alexandria_corniche`. The test consequently loaded `zagazig_t73_-416`, saw zero Corniche buildings/landmarks/signs, and measured the wrong district. The test now explicitly selects the authored Alexandria Corniche home tile and fails clearly if it is absent.
- Root cause 2: the feet test subtracted 0.9 m from the visual root, treating the root as a capsule centre even though the procedural visual's lowest shoe sole is 0.115 m below that root. The test now measures the actual shoe-sole bottom and compares it with the Corniche road top (0.145 m), placing the test character on the road section.
- The player visual stand offset in `scripts/player.gd` was raised from 0.12 m to 0.26 m so the shoe sole aligns with the authored road surface while the character collision body remains on the shared ground plane.
- Screenshot output now uses a created `user://district_test_artifacts` directory rather than the non-existent absolute `/downloads` path.
- Changes committed on `main`: district test `9664235847bd1418b0e4a5426215ea549767c03b`; player visual offset `e5a3c6adefc6b41292dcfe9f33df9cc6867baf17`.
- Android debug export run `53256679193` completed successfully on the earlier player-human test-fix commit. It is not an export of the two renderer-fix commits and is not a physical-device test.
- The renderer fixes are source-reviewed but not yet confirmed by a new Godot run. Do not mark the suite passed until a fresh run against the current main HEAD completes.


## 6. Fresh validation after renderer fixes

- Current source-validation commit: `e5a3c6adefc6b41292dcfe9f33df9cc6867baf17`.
- Godot full regression run: [#53257139756](https://github.com/omarabdallah112010-a11y/The-Real-City-/actions/runs/53257139756).
- Android debug export: [#53257139742](https://github.com/omarabdallah112010-a11y/The-Real-City-/actions/runs/53257139742).
- At the latest status query, both runs were still in progress and their jobs had not moved past the checkout step. No Godot import, test, renderer, or APK export result is available yet for this commit.
- Additional duplicate runs were also queued for the preceding test-only commit `9664235847bd1418b0e4a5426215ea549767c03b`; the authoritative combined-fix validation is the pair above.
- The documentation-only current main HEAD is `9c22340ed1ca4a267169016b185a228d681a1aef`; it contains the same tested source as `e5a3c6a`.


## 7. Correction: renderer test target was not a registered runtime district

- The failure in run `53257139756` was `Alexandria Corniche district is registered (no authored Corniche home tile found)`.
- The earlier diagnosis that the Corniche should be raised above OSM was incorrect. The registry regression explicitly expects `alexandria_corniche` to yield its tile to the real city. Its priority is 10, while the overlapping OSM tile priority is 20; the prototype blockout is intentionally not part of the runtime registry. Do not raise its priority or weaken the registry assertion.
- The renderer test was therefore targeting a district that the runtime is designed to exclude. It has been retargeted to the indexed OSM tile `alexandria_t-85_-481`, which is present in the Alexandria area index and contains 342 source-backed building footprints and 133 mapped road segments.
- The renderer assertions now validate the actual OSM building/road geometry, confirm that no unverified landmark or business labels are fabricated, bound the builder draw-call count, and compare the player's visual sole to the OSM road surface height (builder ground offset plus the road mesh's 0.02 m lift).
- The test also focuses the player/camera on a mapped road segment in that tile rather than on the excluded prototype blockout.
- Source test update: `13257bb45c5b753a1330c48a068592fbe064bfdb` (the preceding retarget commit `6b9c0d9e9be98f2caf4ac236ffde77c63c60d119` was superseded by this follow-up).
- Fresh Godot renderer and Android debug workflows have been triggered by the source update. Their results must be checked before declaring this correction validated.


## 8. Additional startup and mobile UI fixes — 2027-01-02

- Fixed the in-game smartphone's clock lookup. The phone is nested under Player, while WorldClock is a sibling of Player under the main scene; the old relative path stopped one parent too early. The phone now resolves the actual sibling clock.
- Made the phone panel adapt to the available viewport width and height, and switch to a single-column app grid on narrow screens instead of forcing two 175 px columns.
- Added `scripts/phone/smartphone_ui_test.gd` to verify the phone resolves the live clock and displays its time.
- Added `scripts/main_scene_smoke_test.gd` to load the actual main scene and check the WorldRoot, Player, WorldClock, boundary, smartphone, and camera are created. These are new tests and remain unverified until the current CI run completes.
- Connected `NPCPopulation` to `WorldRoot` and passed the spawned player to it through `attach_player`. Before this change, the pedestrian director and NPC scene existed as standalone code but were not instantiated by the game world. Extended the world-root regression to verify this integration.
- Source commits: phone UI `568e34d`; phone test `d98df1e`; main-scene smoke test `a46fff6` / corrected camera node `f1c924b`; NPC integration `ba75e75`; world-root regression `767a9ca`.
- CI executions were triggered for the phone and startup changes. At the time of this note, the newest Godot runs had not completed the checkout/setup sequence; no pass is claimed for the new tests or NPC integration.

## 9. Product-readiness boundary

A green import/export is not equivalent to a finished game. The repository still describes itself as a technical foundation, and the following product-level gaps remain visible in source:

- The main scene has no end-to-end pause/resume, save/load, onboarding, or complete playable mission loop.
- The smartphone's messages, contacts, wallet, calendar tasks, and settings pages explicitly report missing connected services; they are UI placeholders rather than working game services.
- The vehicle catalogue is data only; ownership, dealership interaction, spawning, driving, traffic, and persistence are not yet a complete playable vehicle system.
- Police wanted-state logic exists, but incident sources and a full dispatch/patrol/consequence loop are not connected.
- NPC population now has a world integration point, but population placement, navigation quality, crowd behaviour, performance and Android stability still require runtime validation.
- Swimming and running progression code exists, but full in-world activity areas, save persistence, fatigue, and complete progression integration remain unverified.
- The Android CI artifact is a debug APK. It does not establish a signed public release or physical-device readiness.
- Visual quality, Alexandria geographic coverage, real business/landmark accuracy, interiors, traffic, and sustained Android performance need rendered and device testing.

These are product scope gaps, not all code defects. They must not be hidden by weakening tests or by labelling the project finished.


## 10. Latest confirmed CI results — 2027-01-02

- Main source commit tested: `118e07234159d7ad650ffd0ac7cd00fd7e65fdd2`.
- Android debug export run [#53258326881](https://github.com/omarabdallah112010-a11y/The-Real-City-/actions/runs/53258326881) completed successfully. This confirms CI debug APK export only; it is not a signed public release or a physical-device test.
- Godot headless regression run [#53258326854](https://github.com/omarabdallah112010-a11y/The-Real-City-/actions/runs/53258326854) completed with failure. Project import and deterministic gameplay/data regressions passed; renderer-dependent district and collision regressions reached the collision budget check and failed two assertions.
- The collision scan covered 30,346 indexed sections, 342,405 buildings, 76,309,119 estimated collision triangles and 525,629 collision shapes. No tile exceeded the 4,000-shape ceiling, but 429 tiles exceeded the 42,000-triangle ceiling. The densest tile was `al_qobabat_t46_-293`: 2,326 buildings, 3,215 shapes and 432,181 estimated collision triangles.
- The log also emitted repeated `Convex decomposing failed!` diagnostics. These need investigation alongside the high per-tile triangle estimate; do not simply raise the ceiling or weaken the assertion. Inspect footprint vertex counts, polygon validity, convex decomposition output and a collision-only simplification strategy that preserves walkable outlines and shop recesses. Keep render geometry unchanged where possible.
- The other collision checks passed, including shape count, body ownership/freeing, and shape/building correspondence. The two failures are specifically the per-tile triangle ceiling and densest-tile triangle ceiling.
- This run does not prove the latest documentation-only HEAD differs in source; it contains the same game source as the tested commit. Re-run after any collision source fix.
- No GitHub Release exists yet. The available artifact is a debug APK; physical Android play/performance, release signing, save/load, full mission loop, real business inventory and full Alexandria visual coverage remain outstanding.


## 11. Collision-budget test metric correction — 2027-01-02

- Re-inspected the failing renderer run `53258326854` and traced the two budget failures to a test-accounting defect, not yet to proven excessive physics collision complexity.
- `osm_collision_test.gd` was adding `builder.triangle_count` to the variable labelled collision triangles. That counter includes rendered building roofs/walls, roads and facade details. The actual physics estimate is separately tracked by `builder.collision_triangles`, incremented in `osm_district.gd::_build_collision`.
- Corrected the city-wide budget test to compare the 42,000 ceiling against `collision_triangles`. Render triangle totals remain printed separately for diagnostics. Shape ceilings, triangle ceilings, footprint probes and assertions were not relaxed.
- The previous figures of 76,309,119 triangles and 429 over-budget tiles were render-triangle totals incorrectly presented as collision complexity. They must not be used to justify collision simplification until the corrected run reports actual collision counts.
- Commit: `fb8c834d30b7fa3d3131a3831f16ae6ed8398feb`.
- Validation is pending. Run the full Godot renderer regression on this commit. Inspect the new actual collision totals and all remaining `Convex decomposing failed!` diagnostics. If actual collision budgets still fail, fix polygon validation/decomposition without changing render geometry or weakening walkability probes. Do not mark the issue resolved until CI passes.


## 12. Collision report now tracks the true maximum tile — 2027-01-02

- Follow-up review found the first metric correction still left the old worst-tile accumulator tied to `triangle_count` (render triangles). The city-wide over-budget count already uses `collision_triangles`, but the reported maximum-tile assertion also needs to use the physics metric.
- Updated `scripts/district/osm_collision_test.gd` to track the maximum-shape tile and maximum-collision-triangle tile independently. Render triangles are retained as a separate diagnostic and do not participate in the physics budget.
- Commit: `829cb168f426fdc7c8822a7f623e66397e6aa05f`. Fresh CI for this exact commit is required; the earlier run on `fb8c834` does not validate this follow-up.


## 13. Save-slot foundation and regression — 2027-01-02

- Added scripts/save/game_save_store.gd as a standalone versioned local save-slot store. It validates slot IDs, writes JSON through a temporary file, validates schema/payload on load, returns deep copies, lists slots, and deletes slots. Gameplay integration is intentionally not claimed: player/world/economy/mission systems still need to provide and restore their authoritative payloads through an approved integration point.
- Added scripts/save/game_save_store_test.gd covering round-trip, timestamp, defensive copy, path traversal rejection, sorted listing, missing/corrupt saves and deletion.
- Added the save-store test to the Godot regression workflow.
- Commits: service ba7d1187f883cc5a60fc93880a59e8b7cc244bac, test 99c2aae9c2e6c7428b37fb50834f0acac2f35cd8, workflow c42ef56946403e73e66ebe5aadc0f40480adfa88.
- Validation is pending in fresh Godot CI. Do not describe the game as having complete save/load until gameplay integration and end-to-end reload tests pass.

## 14. Renderer regression parse failure found and corrected — 2027-01-02

- The first CI run on 829cb168 exposed a GDScript parse error: stale worst_tris references remained in the final maximum-tile assertion after the accumulator was renamed.
- Corrected the assertion to use worst_collision_tris in commit a17c396e71485f295058a5787da72b9c66aa8bc9. Fresh validation is required.


## 15. Session-save coordination foundation — 2027-01-02

- Corrected the JSON round-trip test to compare numeric values semantically (JSON parsing may represent serialized numeric values using a different numeric Variant type). Commit: `69e22e1b3ff1abb6e450082a2c55b77ca0b67817`.
- Added versioned world-clock serialization and validation methods, plus checks for restored time and invalid schema/minute values. Commits: `a10ab5a9dd3dcc6df59fc4ef82d3ded5edf18331` and `254d0eed1f1aa5ec80dae1f7629b7757ee03a64c`.
- Added atomic replacement coverage for an existing save slot. Commit: `b63a4266179c64f68030f20276cdaa6e3fd82782`.
- Added `GameSessionSaveCoordinator` to capture/restore player transform, activity-progression data (when supported by the player), and world-clock state through the save store. Added a focused coordinator regression and registered it in the Godot workflow. Commits: `ad746f636e65b443939052661800a7e9b2de4d3a`, `a52d7308b315778f79252a13db473b2545614941`, `c0a0c5a20b612c8ba258e35e0539a169d9097398`.
- Important boundary: the coordinator is a tested-by-design integration service but is not yet invoked by the protected launch script. Actual startup restore and pause/exit autosave require an approved edit to `scripts/main.gd`; do not claim in-game persistence until that edit and end-to-end CI/device validation are complete.
- Fresh Godot and Android workflows were queued/in progress during this audit. Check their final conclusions on the latest main HEAD before claiming pass/fail.


## 9. Session-save and collision findings on 2027-01-02

- Latest inspected session-save source before this audit update: `6a8905c17fd115acf1a989b0b87cfe8bbf7c354b`.
- The Android debug export completed successfully on `a52d7308b315778f79252a13db473b2545614941`; this remains a debug build/export result, not a physical-device test.
- The Godot regression run `53261115107` on `c0a0c5a20b612c8ba258e35e0539a169d9097398` passed project import and the deterministic gameplay/data regression batch, then failed the renderer-dependent OSM collision budget test.
- Actual city-wide collision metrics from that run: 30,346 sections; 342,405 buildings; 9,162,584 estimated collision triangles; 76,309,119 render triangles; 525,629 collision shapes. The render and collision counters are now separate.
- Four tiles exceeded the 42,000 collision-triangle ceiling. The worst was `al_qobabat_t46_-293`: 2,326 buildings, 3,215 shapes, 52,192 collision triangles and 386,848 render triangles. No tile exceeded the 4,000-shape ceiling. The test recorded repeated `Convex decomposing failed!` engine diagnostics.
- This is a genuine collision complexity failure, not the old render/collision metric mix-up. Do not raise the ceiling, remove collision or weaken assertions. The collision pipeline needs collision-only polygon cleanup/simplification and focused probes proving that L-shaped notches and shopfront recesses remain walkable. Coordinate this change with Instinct, who owns the current OSM collision pipeline investigation.
- Added four malformed-session regression checks in commit `872fe980f786cce7a9c480b2019e739159204930`: reject malformed player transforms and out-of-range clock payloads before mutating live player/clock state. Fresh CI for this commit must be checked before treating these additional assertions as passed.
- The save coordinator is still not called by the launch scene. Startup restore and pause/exit autosave remain blocked by the protected `scripts/main.gd` integration gate; no complete in-game save/load claim is justified.

## 9. Session wallet and shop transaction integration — 2027-01-02

- The main-scene autosave smoke test now credits the player wallet, saves the live session, mutates the balance, restores the session, and checks that the original balance returns.
- Wallet ledger validation now rejects non-monotonic timestamps, inconsistent transaction arithmetic, and overlong reasons; dedicated regression cases were added.
- The grocery interior now uses the nearby player's authoritative wallet API when available. It does not maintain a second independent balance for a real player; successful purchases debit the wallet, update stock, emit the purchase signal, and refresh the HUD.
- Added scripts/interiors/shop_wallet_integration_test.gd and registered it in the Godot regression workflow. The test covers wallet debit, stock decrement, signal balance, insufficient funds, unknown products, exact-balance purchase, and out-of-stock rejection.
- Source commits include 7ef8d672 (wallet ledger validation), 43efa692 (wallet validation regressions), 16995a3c (shop wallet integration), 4510ac1a/1769eeb5 (shop integration test), 92392ced (CI registration), 9a2b3de0 (HUD/ledger assertions), and 91db226f (main-scene wallet persistence smoke test).
- Latest CI runs for these changes were queued at the time of this note. Do not mark the new tests passed until a current-main Godot run completes.
- The grocery interior remains a standalone prototype and is not yet entered from the streamed city. Persistent product stock/inventory, doors/exit transition, vehicle purchase/ownership, income/jobs, and real-city placement remain outstanding.