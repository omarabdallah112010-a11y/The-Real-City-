# Public Transport and Passenger Mobility System

## Status
Approved system specification. This document does not claim that public transport is implemented or playable.

## Core requirement
Alexandria must have ordinary, usable public transport as part of the living city. The player can identify stops, view routes and service information, wait, board, ride, pay the correct fare, and exit at a valid stop. Vehicles must also operate through the city with believable traffic behaviour and schedules.

## Transport modes
Build and represent services that are supported by reliable Alexandria data:
- City buses and minibuses on documented routes.
- Do not include the Alexandria tram as an active service in the launch-era city. It may appear only as historical context in a clearly dated archival/reference view, never as a rideable or operating service.
- Shared microbuses on locally supported corridors, with route variants and realistic stopping behaviour.
- Taxis as a separate on-demand passenger service.
- Other rail/metro services only when their operational status is verified for the selected world-data snapshot. Planned, closed, suspended or under-construction services must not be shown as operating.

Do not assume every mode operates in every district. Coverage, routes, stop locations, service hours and vehicle types must come from sourced data or be clearly marked as fictionalised gameplay routes.

## Player passenger experience
- Add discoverable stop markers and readable Arabic route/line identifiers.
- At a stop, show available destinations, route direction, next service estimate where supported, fare basis and service status.
- Allow the player to wait, board, ride, and exit at supported stops. Prevent boarding while the vehicle is moving or when capacity rules disallow it.
- Support ticket/payment interactions using the in-game currency system, with one fare charged per valid trip and no duplicate charges after reload.
- Provide a simple route map or stop sequence and optional destination guidance.
- Keep the camera and mobile controls usable while riding; provide a safe exit interaction at stops.
- Model passenger capacity and occupancy in a lightweight way suitable for Android.

## Vehicle and route simulation
- Vehicles follow route geometry and stop sequences, respect road direction and traffic rules, dwell at stops, and resume service.
- Use schedules and service frequency tied to the in-game clock, with reduced or unavailable service outside operating hours where appropriate.
- Support route variants, direction, service disruptions and congestion only where the underlying route data supports them.
- NPC passengers can wait, board, alight and transfer using lightweight simulation; distant passengers/vehicles use reduced-cost simulation.
- Vehicle interiors need only be detailed enough for the player's camera and interactions; exterior models and route signage must be recognisable and original.

## Data integrity and Alexandria accuracy
- Preserve real geographic distances and route lengths; streaming may partition loading but must never compress the city or shorten routes.
- Store source, licence, snapshot date and confidence for each route/stop dataset. Prefer appropriately licensed OpenStreetMap or official/public transport data.
- Validate stop coordinates, route continuity, direction and road connectivity. Never invent a real-world operator, stop or service status.
- Keep historic/retired routes separate from active services. Label fictional gameplay additions as fictional rather than presenting them as real services.

## Integration
- Reuse the authoritative world clock, economy/ledger, save system, POI registry, interaction framework, road/traffic navigation and vehicle controller APIs.
- Persist the player's current trip/route state safely where needed; restore or cancel an interrupted trip without duplicate fare deductions.
- Integrate taxi and public-transport driving jobs only after passenger transport and vehicle systems are genuinely playable.
- Do not create parallel clock, currency, route registry, save or vehicle systems.

## Implementation order
1. Audit main for road graph, POIs, world clock, traffic, vehicle controller, economy, save/load and passenger interaction APIs; report exact files and active ownership before edits.
2. Build and validate an Alexandria stop/route dataset with source and service-status metadata.
3. Implement one short, verified bus or minibus route end-to-end with a rideable vehicle, stops, boarding/alighting, fares and save/reload.
4. Add remaining supported bus/minibus/microbus routes incrementally; do not implement an active tram route.
5. Add passenger NPC behaviour, route UI and schedule/traffic variations.
6. Run data validation, Godot 4.3 import/runtime tests, route continuity tests and Android device tests; report exact commands and exit codes.

## Acceptance tests
- Every displayed active route has valid ordered stops and connected route geometry.
- Player can reach a stop, board a stationary service, pay once, ride and exit at a valid stop.
- Fare is charged exactly once across reload/repeated interaction signals.
- Vehicles follow their route and stop at the correct locations without crossing disconnected road segments.
- Schedules respond to world time and inactive services are not presented as running.
- The city footprint and real route distances remain unchanged by streaming.
- The tested route works with mobile controls and does not block ordinary walking/driving gameplay.
- A service is not labelled real/active without source and snapshot evidence.
