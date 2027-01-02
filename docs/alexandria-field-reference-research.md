# Alexandria Field Reference Research — 2027-01-02

Purpose: build a source-backed visual and place reference library for The Real City. This is a research log, not a complete or current business inventory. Every business record must retain provenance and confidence.

## High-value primary / institutional references

### 1. Atlas of Alexandria — Alexandria and Mediterranean Research Center, Bibliotheca Alexandrina
- Source: https://www.bibalex.org/alexmed/Publication/default.aspx?type=6
- The centre's publication page describes the second edition as a 96-map atlas based primarily on field surveys conducted from 2007–2010.
- It covers the Mediterranean coast to the north, Maamoura to the east, Western Harbour to the west, and the railway line to the south.
- It includes building uses and numbering, street/square/district names (historical and modern), and major street directions.
- Use: historical street/block structure, street naming, building-use context and district morphology.
- Limitation: survey is old and geographic coverage does not represent the entire west-to-east playable Alexandria scope. Do not treat it as a current shop directory or current tenant list.

### 2. Alexandria Metro Phase 1 — Abou Qir to Misr Station, Resettlement Action Plan
- Source: https://www.aiib.org/en/projects/details/2021/_download/egypt/ResettlementPlan-EGY-Alexandria-AbouQir-Metro-P000207.pdf
- Relevant page: printed page 67/208 (PDF page index 66), Figure 4-1.
- The report includes photographs captioned "Shops in Miami area" and "Sidi Bishr area". The Miami photo shows a street-level plant/flower shop frontage with pots and merchandise extending to the pavement; no reliable shop name is legible in the supplied image. The Sidi Bishr photo shows a row of mobile/electronics retail frontages with visible brand signage including Huawei, realme and OPPO; the photo does not establish the legal names of the individual retailers.
- The report's table lists segment-level maximum shop counts along the metro corridor (including Sidi Bishr, Miami, Asafra and Mandara). These are project-study corridor figures, not a census of all Alexandria businesses.
- Use: real storefront typologies, commercial frontage patterns and street-level visual details in the eastern districts.
- Limitation: project survey context and publication date mean these are reference evidence, not proof that each business still occupies the same unit today.

## Video / street-level visual references

These are useful for street morphology, facade rhythm, sidewalk activity, traffic, storefront density and public-space ambience. Search-result metadata and descriptions were reviewed; individual frames have not yet been exhaustively inspected, so no exact shop identity is asserted from these videos yet.

- Downtown walk from Shallalat Gardens through Misr Station and Nabi Daniel to Raml Station: https://www.youtube.com/watch?v=Btq6-tlqx-g
- 4K street/market walk covering Al Gomrok, Nobar Souq, historic fish markets, Karmouz, Sidi Morsi Abu al-Abbas Mosque and Corniche: https://zolotube.com/watch?v=DzOZToIo50w
- Multi-neighbourhood street-life tour listing Mansheya, Corniche, Stanley, Roshdy, San Stefano, Sidi Gaber, Miami, Sidi Bishr and Bahary: https://www.youtube.com/watch?v=wbOyB4Uo6Ao
- Additional Corniche walk reference: https://www.youtube.com/watch?v=SxxUAffevjw

Frame review workflow:
1. Establish the exact street/segment from video title, route narration, landmarks and map context.
2. Pause on each storefront; record only text that is genuinely legible (Arabic/English), category, facade/sign colours, approximate block position and capture date if known.
3. Match the candidate to a current independent source (OSM object, official business page, reliable directory, current street imagery, or owner/user confirmation).
4. Store source URL, observed date, evidence class and confidence. If only a visual type is clear, create a generic category reference, not a named real business.
5. Never infer a shop's name from a neighbouring brand sign or from the building's address alone.

## Initial verified place anchors from current place search

These are useful district anchors, not an exhaustive POI dataset:
- Raml Station — Mahmoud Al Falaki / Al Attarin.
- Bibliotheca Alexandrina — Azarita / Chatby edge.
- Mansheya and Souq at Tork — traditional commercial fabric.
- Fouad Street — historic central corridor.
- Sidi Bishr and Miami — metro-corridor storefront references documented in the RAP.
- City Centre Alexandria / Carrefour — modern large-format retail anchor in Moharam Bek / Amreya side.

Business names, coordinates and current operating status must be revalidated against authoritative records before being imported as live POIs.

## Evidence classes for game data

- `verified_osm`: current OSM object with stable OSM type/id and useful tags; still retain OSM timestamp and ODbL attribution.
- `verified_secondary`: a second reliable source supports the name/category/location; preserve source URL and checked date.
- `needs_review`: visual or map candidate without enough corroboration.
- `generic_filler`: unnamed procedural storefront; never display as a real named business.

## Rights and usage
- Use video and photographs as visual observation/research references only unless their licence explicitly permits reuse.
- Do not copy video frames, commercial photography, Google Maps imagery, 3D tiles or map-rendered geometry into game assets.
- Recreate original meshes/materials from observed architectural characteristics.
- For OSM-derived data, retain required ODbL attribution and comply with database share-alike obligations.
