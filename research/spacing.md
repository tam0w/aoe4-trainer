# Formation movement in Live combat

## What changed

The original movement order assigned a fixed horizontal layout by selection index. Riders could cross to swap places on a simple retreat. A map corner clipped multiple destinations to the same point. The existing collision pass only separated combatants, escaping workers and raiders. An ordinary move could therefore walk through a stationary line.

Live movement now uses the following rules.

- Each connected region forms up independently. A mixed selection of boats and soldiers keeps its own footing. A Shift order after boarding keeps the requested coordinates until landing.
- A line faces the direction of travel. A wedge has a forward tip. Spread widens the distance between slots to 1.9 times the normal spacing. Cavalry, ships and siege take more space than foot soldiers.
- The group fits at a map edge by translating together. A bounded search fills available positions around an inlet, held units and previously assigned friendly destinations. The assignment swaps pairs of slots to reduce unnecessary crossings. The original click stays available for scoring.
- A formation hotkey can immediately spread stationary troops. During a retreat it changes the current slots while preserving the direction, next waypoint and original order. Hold, direct targeting, transport operations, stuns and active bracing take priority.
- Marching troops sidestep nearby blockers using part of their movement budget. Every displacement is checked against the shoreline. Units on hold, braced spears and stunned riders keep their positions.

## Tests

Run `.tools/godot --headless -s tests/test_spacing.gd`. The fixtures cover rank direction, reversals, queued turns, blocked destinations, retreating, steering around a guard, mixed selections, a one-ship channel and a 120-unit group. The transport suite also checks a queued move that starts on the far bank.

## Limits

This is a soft collision model. Crowded troops can still overlap briefly, especially while landing or crossing narrow terrain. A region too small to fit the formation compresses the surplus positions inside the correct region. The pathfinder uses unit centers, so a narrow strip of land can still carry a large siege engine. Formations do not synchronize marching speeds across different unit types. Practice combat retains its original movement for existing timed exercises.
