# Character Creator — The Real City

Status: approved design specification and implementation handoff; not yet a playable in-game feature.

## Player flow
- Add a Character Creator before the first playable session, with a later entry from the in-game wardrobe/profile menu.
- Let the player preview the avatar in a rotatable 3D viewer, with front, side and rear views, neutral lighting, and a live preview of every change.
- Provide Save, Randomize, Reset, and Cancel. Confirm before replacing a saved appearance.
- Support at least three local appearance presets/slots where the save architecture permits; persist the selected appearance with the player save.
- UI must be Arabic-first and RTL, touch-friendly, and usable on common Android aspect ratios.

## Customization categories
1. Base presentation: selectable masculine/feminine/androgynous character presentation presets, with compatible clothing options.
2. Body proportions: a bounded height control and neutral silhouette/build presets or bounded proportion controls (shoulder width, torso proportions, arm/leg proportions). These are cosmetic only; do not attach health, fitness, worth, or gameplay-power judgements to body shape. Keep animation and collision safe and consistent.
3. Head and face: face presets, jaw/cheek/nose/ear variation, eye shape, eyebrows, eye colour, and optional glasses.
4. Hair: bald, short, medium, long, curly, wavy, straight, and tied styles as available; hair colour palette plus custom colour where supported.
5. Facial hair: clean-shaven and several beard/moustache styles, with colour matching hair.
6. Skin and detail palette: broad natural skin-tone palette; optional freckles/scars only as cosmetic toggles and never as medical claims.
7. Clothing: tops, jackets, shirts, hoodies, trousers, shorts, footwear, and outfit sets; each category has multiple colours and material variants. Include modest and everyday Egyptian streetwear options.
8. Accessories: hats, watches, glasses, bags, and simple jewellery.
9. Wardrobe: unlock/purchase and equip clothing through the game's economy only after a real inventory/economy service exists; creator preview itself must not charge money.

## Visual and technical requirements
- Original high-quality stylized-realistic character assets; no copied game models.
- Separate reusable body, head, hair, clothing and accessory components with compatible attachment points.
- Use material instances/palettes rather than duplicating meshes for every colour.
- Hair/clothing must avoid obvious clipping across the supported proportion range; use compatible outfit variants where necessary.
- Keep gameplay collision independent from cosmetic mesh proportions. If height changes, update the visual rig and camera presentation safely; do not let appearance edits break ground contact, swimming, vehicle seating, or interaction reach.
- Preserve animation retargeting and consistent skeleton naming across body and clothing variants.
- Runtime LODs, texture budgets, and Android-friendly material/draw-call budgets; reserve highest-detail assets for close-up previews.
- Appearance must not change speed, stamina, health, strength, or other gameplay stats.
- NPCs should use the same modular appearance catalogue with deterministic seeded combinations and role-appropriate outfits, while avoiding obvious repeated faces/outfits in nearby crowds.

## Data and persistence
- Store stable IDs for body preset, face preset, hair style/colour, skin palette, eye colour, facial hair, clothing IDs/colours, accessories, and proportions.
- Validate IDs against available catalogues and clamp proportion values before applying.
- Save appearance as data, not a duplicate copy of every mesh. Missing/unowned clothing IDs should fall back safely.
- Keep NPC randomization deterministic from a stable seed so streamed NPCs do not change appearance every time a tile reloads.

## Acceptance checks
- Every category updates the preview without restarting the game.
- Save/reload restores the exact selected appearance.
- Reset and randomize work without corrupting the save.
- Test minimum/maximum body-proportion values for mesh clipping, ground contact, animation, swimming and vehicle seating.
- Check UI usability in portrait and landscape Android layouts.
- Verify representative close-up and gameplay-distance visuals and measure Android performance.
- Report separately: implemented, imported, run in Godot, tested in scene, and tested on Android hardware.

## Current baseline and implementation boundary
- scripts/characters/player_human_visual.gd is currently a low-cost procedural placeholder with fixed proportions and colours.
- scripts/player.gd instantiates that visual and owns the player collider, movement, camera and mobile controls.
- The spec does not claim that a creator UI, saved appearance, modular asset catalogue, or NPC appearance catalogue already exists.
- Integrate appearance data with the player visual without silently changing scripts/player.gd or scenes/main.tscn in this handoff. Any edits to those protected files require a reviewed diff and Omar's explicit approval.
- Coordinate NPC appearance integration with Instinct before changing scripts/npc/ or scenes/npc/.