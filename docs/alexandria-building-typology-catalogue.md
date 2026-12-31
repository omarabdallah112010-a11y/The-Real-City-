# Alexandria building typology catalogue

This catalogue records the authored facade families currently available as standalone prototypes. It is not a claim that the city streamer already places them automatically.

| Typology | Prototype | Intended urban context | Signature features |
|---|---|---|---|
| Mixed-use mid-rise | `AlexandriaFacadeKit` | Dense contemporary corridors, including Sidi Bishr / Miami-style mixed-use streets | Three shop bays, five upper window bays, balconies, AC units, roof tanks |
| Heritage mixed-use | `AlexandriaHeritageFacade` | Selected older central streets around Mansheya, Attarin, Anfoushi and Bahary | Narrow shopfront, timber shutters, stone trim, irregular older-street rhythm |
| Coastal villa | `AlexandriaCoastalVilla` | Lower-rise coastal residential parcels in Agami / Bitash and selected villa pockets | Two floors, large windows, central entry, balconies and pergola |
| Contemporary apartment | `AlexandriaModernApartment` | Selected newer mid-rise residential blocks around Smouha / Roushdy | Six floors, central vehicle portal, glazed bays, alternating balconies, solar collectors |
| Everyday walk-up | `AlexandriaEverydayWalkup` | Dense mixed-income residential side streets, including selected Sidi Bishr / Miami corridors | Four floors, one shopfront, separate residential entry, two upper window bays, alternating balconies / AC units |

## Placement policy
- These are reusable authored families, not address-accurate scans or a substitute for OSM footprints.
- Use parcel footprint, road width, land-use tags, local density and neighborhood typology to choose a family. Do not select only by a city-wide random seed.
- OSM footprints can provide placement and approximate building mass; facade family selection is a separate art-direction layer. Do not claim OSM supplies facade detail it does not contain.
- Keep a mix of heights, widths, balcony patterns, glazing ratios, materials and roof clutter. Avoid repeating the same instance next to itself.
- Historical families should be limited to appropriate older streets; contemporary apartment families should not overwrite heritage blocks; coastal villas should not fill dense commercial corridors.
- Any automated selector must be tested on representative street screenshots before being enabled city-wide.

## Integration status
All four families currently have standalone prototype scenes. The newer heritage, villa and contemporary apartment families have independent collision regression scenes. The prototypes are not yet wired into the streamed OSM district builder. Godot validation and Android profiling must be recorded separately from source commits.
