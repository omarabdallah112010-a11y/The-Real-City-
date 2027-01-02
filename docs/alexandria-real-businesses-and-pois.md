# Alexandria — real businesses, services and active-place inventory

## Requirement

The city must use real, geographically grounded businesses and public services wherever reliable, openly licensed data is available. This includes shops, supermarkets, pharmacies, cafés, restaurants, bakeries, markets, malls, banks, ATMs, hospitals, clinics, police/fire stations, schools, universities, transit stops/stations, cinemas, hotels, parks and other places that make a district function.

A building footprint is not proof of a business. A generic generated shopfront is not a real shop. Never attach a real name, brand, address, category or exact entrance to a location unless the source supports it.

## Evidence classes

Every place record must carry a provenance/evidence state:

- `verified_osm`: explicit OSM feature with stable element type + ID, coordinates/geometry, relevant category tags and extraction timestamp.
- `verified_secondary`: checked against a separately licensed or authoritative source; store source URL, date and licence/terms.
- `needs_review`: a candidate with incomplete, conflicting or stale data; do not present it as verified in-game.
- `generic_filler`: fictional, unbranded background business used only where no real record is available. It must not impersonate a real business.

Keep the original OSM tags and element identity. Preserve Arabic and English names, brand, operator, opening-hours, cuisine, phone and website only when actually supplied by the source and allowed by its licence. Do not infer missing values.

## Current repository evidence (main at 4cb2f815806215cc71c9330d80e33b569a5c4ce8)

The existing central extract `world/osm/alexandria_central_2026-12-31.json` contains 2,975 elements, but its saved query `alexandria_central_query.overpassql` requests only highway ways and building ways. Tag inspection found 11 `shop` features, 38 `amenity` features, 5 `office`, 3 `tourism`, 10 `leisure`, and 1 `healthcare` feature. These are incidental tags on returned highway/building ways, not a deliberate complete POI inventory. Some features have no name.

The Sidi Gaber extract contains 1,872 elements, 1,028 building features and 10 amenity tags, but no shop tags in the returned dataset. This does not prove that the district has no shops; it proves that the current extract/query cannot establish a reliable shop inventory there.

Therefore the existing city files must not be described as containing all real businesses or all vital services.

## Acquisition

Use the companion query `world/osm/alexandria_central_poi_query.overpassql` as a dedicated POI pass for the central bounding box. Repeat the same category set for each approved Alexandria area using its exact licensed-data boundary; do not stretch the central bounding box to imply city-wide coverage.

The query includes nodes, ways and relations for shops, amenities, offices, crafts, tourism, leisure, healthcare, public transport, railways, historic features and selected retail/commercial building types. Save each response with:
- source endpoint and exact query file;
- WGS84 bounds / area identifier;
- UTC extraction timestamp;
- OSM element type and ID;
- original tags and geometry or centre;
- required ODbL attribution and licence URL.

Do not replace an existing extract until its new response has been validated. Avoid silently mixing snapshots from different dates.

## Validation and placement

Before a place becomes an authored in-game location:

1. Validate category and name fields; preserve source values without inventing translations.
2. Deduplicate nodes/ways/relations that describe the same real establishment, retaining all source IDs.
3. Check coordinates fall inside the declared area and do not conflict with road/building footprints.
4. For polygon features, use their actual footprint. For point features, place an entrance/access marker only if the source provides it or a separately documented review confirms it.
5. Keep real businesses at their real relative locations. Do not move them to make a denser or more convenient gameplay layout.
6. Build a visually appropriate facade/interior template from category and footprint, but keep the source identity separate from the art asset.
7. Mark stale, closed, disputed or incomplete records for review rather than silently presenting them as current.
8. Add automated checks for duplicate source IDs, invalid coordinates, missing provenance, category mismatch and overlap with unrelated buildings.

## District character

Use local density and mix from source data rather than a universal shop distribution. Central commercial streets should reflect their actual mapped mix; residential streets should not become continuous malls; transport hubs and markets should have their documented surrounding uses. Where OSM coverage is sparse, keep the street architecture and generic unbranded storefronts plausible, but clearly separate those from real named businesses.

## Runtime and Android

POI records are data, not a command to instantiate every interior. Stream POIs by tile and category; render distant shops as signage/facade details, use interactive interiors only near the player, and batch repeated generic props. Keep named real places and service locations as high-priority landmarks. Do not load every shop interior across Alexandria at once.

## Licence and attribution

OpenStreetMap data is © OpenStreetMap contributors and available under ODbL 1.0: https://opendatacommons.org/licenses/odbl/1-0/. Preserve attribution and comply with ODbL share-alike requirements for derived databases. Any additional source must have its own documented permission/licence. Do not scrape Google Maps, proprietary map tiles, imagery or 3D geometry.


## Restaurant identity and visual-fidelity rule — 2027-01-02

- Restaurants and cafés represented as named venues must correspond to real Alexandria businesses, not invented chains or fictional names presented as real.
- Preserve the exact branch identity and map position only when supported by a reliable source. A chain name alone is not enough to establish which branch occupies a building.
- Capture Arabic/English name, brand/operator, cuisine, category, address/coordinates, website/phone/opening hours and source evidence only when explicitly available and licence-permitted. Never fabricate menu items, prices, opening hours, branch details or interior layouts.
- Build original game-ready 3D models of the real venue's recognisable exterior/signage and, where reliable references exist, its interior character. Do not copy copyrighted logos, photos, menus or architectural assets without permission; use permitted factual naming and original geometry/materials.
- If a venue cannot be verified, keep it as `needs_review` or use clearly fictional, unbranded `generic_filler`; never attach a real restaurant name to a guessed location.
- Keep a district-by-district restaurant inventory with source URL/OSM element ID, extraction/review date, evidence class and confidence. Validate the dedicated POI query rather than treating the existing road/building extracts as a complete restaurant list.
