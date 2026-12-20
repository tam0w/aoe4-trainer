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

This is a soft collision model. Crowded troops can still overlap briefly, especially while landing or crossing narrow terrain. A region too small to fit the formation compresses the surplus positions inside the correct region. The pathfinder uses unit centers, so a narrow strip of land can still carry a large siege engine. Mixed ground formations share a local marching speed. Practice combat retains its original movement for existing timed exercises.

## Mixed marches

[Player reports](https://www.reddit.com/r/aoe4/comments/txnff2/) describe nearby units marching at the slowest member's pace. [Patch 11009](https://www.ageofempires.com/news/age-of-empires-iv-patch-11009) documents siege formation catch-up. The trainer caps a shared ground move, patrol or attack-move at the slowest nearby member's pace. This applies to land soldiers, monks and siege. Separate orders, death or stopping a slow member release the others. Shift orders retain the pace of the active leg until the next one starts. Pursuit and direct attacks use individual speed.

Five tiles from a local group leader is an estimated grouping distance. A water gap prevents grouping. There is no extra catch-up speed. A ram preparing a committed strike holds its ground during local collision resolution, so neighbors cannot push a ram out of reach mid-swing. Formation behavior still needs comparison with the retail game in crowded spaces.
