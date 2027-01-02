# Swimming and Running Progression

## Player-facing behaviour
Swimming and running are separate, optional skills. Repeated eligible activity sessions improve the matching skill; swimming never awards running progress and running never awards swimming progress. Both start at level 1 and progress toward level 10 / skill 100.

## Progression model
- Record valid activity duration, effort and current in-game fatigue. Reject invalid/negative inputs and cap one session at 180 minutes to prevent accidental or abusive save inflation.
- Apply diminishing returns: early practice is more rewarding, while each additional session yields a smaller skill increase.
- Skill is hard-capped at 100. Movement bonuses are also capped; swimming can add at most 30% to the base swim speed and running at most 22% to base run speed. These are design ceilings, not a promise of final balance.
- Keep the two skill tracks independent. Track cumulative minutes and session counts for the profile UI.
- Fatigue reduces the XP quality of a session; it does not permanently lower skill. Rest/recovery belongs to the wider time/fatigue system.
- Do not award progress for standing still in a water volume, menu time, or repeated zero-distance movement. Gameplay integration should verify meaningful movement/distance and session completion.
- No body-weight, calorie, body-shape or appearance scoring. Skill represents game experience only.

## Existing movement integration boundary
The player currently uses fixed SPEED and SWIM_SPEED constants and detects water through swim_water_volume.gd. The new scripts/skills/activity_progression.gd is a standalone progression/save-data component and deliberately does not modify scripts/player.gd or scripts/main.gd. Integrate it only after the player/save ownership and fatigue/session lifecycle are coordinated. Changes to scripts/player.gd should be coordinated with Instinct before editing shared movement code.

## Save contract
Version 1 stores activity_xp, total_minutes and session_count for swimming and running. Invalid, negative, non-finite or unsupported save data must be rejected. A future save-system adapter should own persistence; this component only serializes/deserializes a dictionary.

## Acceptance checks
1. Swimming and running start independently at zero progress.
2. A valid session increases only its matching skill.
3. Invalid activity and duration are rejected.
4. Per-session duration is bounded.
5. Skill has diminishing returns and a hard ceiling.
6. Speed multipliers never exceed their configured caps.
7. Save/restore preserves both skill tracks and counters.
8. Gameplay integration awards progress only for meaningful movement and applies the speed multiplier to the correct movement mode.
9. Test in Godot 4.3, then verify water entry/exit, land movement, save/load, fatigue and Android input/performance.

## Current status
The standalone progression component and structural test are authored. They are not yet connected to player movement, the fatigue system, profile UI or persistent save manager. Godot execution is required before calling the tests passed.
