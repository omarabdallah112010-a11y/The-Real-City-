# Alexandria building typology catalogue

This catalogue records five authored facade families currently available as standalone prototypes. They are reusable art assets, not address-accurate scans, and the city streamer does not yet place them automatically.

| Typology | Prototype | Intended urban context | Signature features |
|---|---|---|---|
| Mixed-use mid-rise | `AlexandriaFacadeKit` | Dense contemporary corridors, including Sidi Bishr / Miami-style mixed-use streets | Three shop bays, five upper window bays, balconies, AC units, roof tanks |
| Heritage mixed-use | `AlexandriaHeritageFacade` | Selected older central streets around Mansheya, Attarin, Anfoushi and Bahary | Narrow shopfront, timber shutters, stone trim, irregular older-street rhythm |
| Coastal villa | `AlexandriaCoastalVilla` | Lower-rise coastal residential parcels in Agami / Bitash and selected villa pockets | Two floors, large windows, central entry, balconies and pergola |
| Contemporary apartment | `AlexandriaModernApartment` | Selected newer mid-rise residential blocks around Smouha / Roushdy | Six floors, central vehicle portal, glazed bays, alternating balconies, solar collectors |
| Everyday walk-up | `AlexandriaEverydayWalkup` | Dense mixed-income residential side streets, including selected Sidi Bishr / Miami corridors | Four floors, one shopfront, separate residential entry, two upper window bays, alternating balconies / AC units |\n| Corner mixed-use | `AlexandriaCornerMixedUse` | Selected dense commercial/residential intersections where two active street frontages meet | Four floors, glazed shop bays on two elevations, shutters, repeated balconies, AC units, rainwater pipe, awning, PBR plaster and roof services |

## Placement policy
- Use parcel footprint, road width, land-use tags, local density and neighbourhood typology to choose a family. Do not select only by a city-wide random seed.
- OSM footprints provide placement and approximate building mass; facade-family selection is a separate art-direction layer. Do not claim OSM supplies facade detail it does not contain.
- Keep a mix of heights, widths, balcony patterns, glazing ratios, materials and roof clutter. Avoid repeating the same instance next to itself.
- Historical families should be limited to appropriate older streets; contemporary apartment families should not overwrite heritage blocks; coastal villas should not fill dense commercial corridors.
- Any automated selector must be tested on representative street screenshots before being enabled city-wide.

## Regression coverage and integration status

| Family | Standalone scene | Collision regression scene | Execution status in this repository record |
|---|---|---|---|
| Mixed-use mid-rise | `scenes/alexandria_facade_prototype.tscn` | `scenes/facade_collision_test.tscn` | Test scene exists; latest execution result not recorded here |
| Heritage mixed-use | `scenes/alexandria_heritage_facade.tscn` | `scenes/heritage_facade_collision_test.tscn` | Test scene exists; latest execution result not recorded here |
| Coastal villa | `scenes/alexandria_coastal_villa.tscn` | `scenes/coastal_villa_collision_test.tscn` | Test scene exists; latest execution result not recorded here |
| Contemporary apartment | `scenes/alexandria_modern_apartment.tscn` | `scenes/modern_apartment_collision_test.tscn` | Test scene exists; latest execution result not recorded here |
| Everyday walk-up | `scenes/alexandria_everyday_walkup.tscn` | `scenes/everyday_walkup_collision_test.tscn` | Test scene exists; latest execution result not recorded here |\n| Corner mixed-use | `scenes/alexandria_corner_mixed_use.tscn` | `scenes/alexandria_corner_mixed_use_collision_test.tscn` | Regression scene added; execution result not recorded |

The six prototypes are not yet wired into the streamed OSM district builder. The current OSM district supplies building massing; facade-family selection and placement remain a separate integration task. Do not enable automatic placement city-wide until the regression scenes run successfully and representative street screenshots confirm that family choice, scale, openings and collision are correct. Godot desktop validation and Android hardware profiling must be recorded separately.
