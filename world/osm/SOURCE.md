# OpenStreetMap extract — central Alexandria

- Data: OpenStreetMap, extracted from the Overpass API.
- Endpoint: https://overpass-api.de/api/interpreter
- Extract timestamp reported by the server: 2026-12-31T14:15:33Z
- Query: `world/osm/alexandria_central_query.overpassql`, run as the request body of a POST.
- Bounding box: south 31.188, west 29.893, north 31.206, east 29.917 (WGS84). This is the
  Raml Station / Nabi Daniel / Fouad Street area of central Alexandria.
- Contents: 2,975 elements — 1,656 highway ways and 1,319 building ways, with geometry
  (`out geom;`), 2.2 MB of JSON.
- Request header: a User-Agent identifying the project. The endpoint rejects requests without one.

## Licence

OpenStreetMap data is © OpenStreetMap contributors and is available under the
Open Database License (ODbL) 1.0 — https://opendatacommons.org/licenses/odbl/1-0/.

Attribution is required. Anywhere this data, or anything derived from it, is shown or
distributed, it must carry: "© OpenStreetMap contributors, available under the Open
Database License (ODbL)."

The ODbL is share-alike for derived databases: if a district built from this extract is
distributed as a database, the derived database carries the same licence. Map tiles,
images and screenshots produced from the game are "Produced Work" under the ODbL and
need the attribution, not the share-alike.

## What it is used for

The second authored district tile, built through `scripts/district/district_builder.gd`
and the district JSON schema, so the schema is exercised by real geography rather than by
values invented for a demo. The extract is the input; the district JSON is derived from it
and records the same source, date and licence.

Nothing here comes from Google Maps or any other proprietary source, and no traced or
copied map imagery is included.
