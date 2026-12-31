# Alexandria facade kit — prototype 01

## Intent
An original, reusable five-storey Alexandria residential-over-retail building module. The prototype establishes authored geometry rules for the contemporary mixed-use streetscape; it is not claimed to be a survey-accurate copy of a named property.

## Facade composition
- Ground floor: three shopfront bays with front-wall gaps, framed glazing set behind the facade plane, sign fascia and faded fabric awnings.
- Upper floors: five vertical bays with actual wall gaps around window openings, glazing behind the facade, stone sills/lintels, alternating shallow balconies and external AC units.
- Roofline: parapet, concrete roof deck, three water tanks and a small service frame.
- Materials are separated by use so the kit can later receive licensed PBR texture sets without changing geometry.
- Prototype collision uses rear/side walls, upper facade and ground-floor piers. Shop bays remain available for later door/interior integration; this is not yet a complete enterable building.

## Neighbourhood design language
These are art-direction rules, not claims that one generated model represents every property in the district.

| Area | Building language |
|---|---|
| Sidi Bishr / Miami | Dense mixed-use blocks, varied balcony depth, shopfronts at street level, mixed plaster/paint repairs and practical rooftop services. |
| Stanley / Gleem / Roushdy | More ordered stone/plaster facades, larger glazing, cleaner balcony rhythm, selected contemporary mid/high-rise forms. |
| Mansheya / Anfoushi / Bahary | Narrower and irregular frontage modules, older plaster and stone, shutters, layered additions and varied roof clutter. |
| Agami / Biṭṭāsh | Lower-rise apartment and villa compounds, wider setbacks, coastal weathering and less continuous street walls. |
| Smouha | Planned residential/commercial blocks, more consistent setbacks, larger compounds and modern facade systems. |

## Variation rules
- Do not repeat the same full facade in adjacent buildings. Vary width, floor count, bay count, balcony placement, window proportions, shopfront treatment, roof equipment and palette.
- Keep a district-level palette and architectural grammar, but allow individual buildings to show repairs, repainting, extensions and age.
- Reserve unique landmark geometry for verified real-world landmarks; use original generic assets elsewhere.
- Use current, licensed geographic/building data for placement. Do not copy Google Maps 3D geometry or imagery into game assets.

## Integration and quality gates
- This is a standalone prototype scene; it does not replace the street generator or claim city-wide coverage.
- Validate scale, normals, lighting, openings and collision in Godot from street-level and oblique views before integration.
- Add licensed PBR plaster/stone/glass maps and district material palettes only after visual review.
- Preserve close-range geometry. Future distance LODs must be separately reviewed against screenshots so silhouette and facade rhythm are not lost.
- Android performance must be measured on hardware; desktop/headless triangle and draw-call counts are not mobile FPS evidence.
