# Alexandria facade kit — prototype 01

## Intent
An original, reusable five-storey Alexandria residential-over-retail building module. The prototype establishes authored geometry rules for the contemporary mixed-use streetscape; it is not claimed to be a survey-accurate copy of a named property.

## Facade composition
- Ground floor: three recessed retail bays, framed glazing, a sign band and faded fabric awnings.
- Upper floors: five vertical bays, recessed dark glazing, stone sills/lintels, alternating shallow balconies and external AC units.
- Roofline: parapet, concrete roof deck, three water tanks and a small service frame.
- Materials are separated by use so the kit can later receive licensed PBR texture sets without changing geometry.

## Neighbourhood variants to author next
- Sidi Bishr / Miami: denser mixed-use blocks, balconies, varied shopfronts and mid-rise heights.
- Stanley / Gleem / Roushdy: cleaner stone/plaster facades, larger glazing, more consistent balcony rhythm and selective modern towers.
- Mansheya / Anfoushi: tighter frontage widths, older plaster/stone details, shutters and irregular roof clutter.
- Agami: lower-rise apartment/villa compounds and coastal wear.

## Integration and quality gates
- This is a standalone prototype scene; it does not replace the street generator or claim city-wide coverage.
- Next pass: validate scale and shading in Godot, add a collision shell, create district material palettes, and integrate only after visual comparison against the existing street camera.
- Preserve close-range geometry. Future distance LODs must be separately reviewed against screenshots so silhouette and facade rhythm are not lost.
