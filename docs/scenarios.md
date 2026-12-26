# Scenarios and scoring

In **Practice → Scenarios**, choose a situation and press Enter to play. Use **Start guided** on that same screen for prompts based on [your hotkeys](controls.md). Read the first prompt before starting the clock. Toggle **Hints** during the attempt to hide or show the prompts.

The separate **Guided drills** tab has eight untimed exercises for learning the controls. **Free practice** lets you try commands without objectives or a score.

| Section | What to practise |
| --- | --- |
| Single actions | Withdraw a wounded knight, stop a raid, add archers to a group, queue five villagers, switch camera views, shelter villagers or place a house. |
| Camera movement | Switch between Sacred Sites, fight on two fronts or scout while producing. |
| Army control | Manage control groups, control knights, add reinforcements, protect siege, split an army, group warships, land troops, raid a camp, protect crossbows, aim an outpost, split ranged fire, stop a charge or dodge a volley. |
| Economy and production | Queue units, run two Town Centers, change army composition, clear a population block or move villagers to new camps. |
| Buildings and upgrades | Place buildings, research upgrades or age up. |

Use the arrow keys to select a scenario, Page Up and Page Down to scroll, Home and End to jump to either end, and Tab to switch modes. Click a section heading to fold or expand it.

## Usage

Pick any scenario and choose **1, 3, 5, 10 or 20 attempts** before pressing Enter. Each attempt resets the battlefield, queues, selection and groups. Where the design allows variation, use **Same setup** to repeat the same opening or **Vary setup** to change it. With variation enabled, later attempts can switch fronts, routes, unit types or camera destinations. The author controls the variation under **Brief and camera**.

The preview shows the starting units and map. **New setup** changes the starting conditions the author allowed to vary. Repeated unguided attempts start immediately. Guided attempts and editor tests with an opening objective wait for your first action. Pause stops every clock.

After a run, press Enter to retry the same setup, N for a new setup or Escape to return to the list. A retry reuses the saved scenario and random seed with your current controls. Enemies can respond differently if you change your orders.

To practise one part of a longer scenario, finish a single attempt and choose **Repeat ×5** beside the objective in results. For example, choose **Stop the counterattack** in **Switching between Sacred Sites** to skip straight to the attack. This reconstructs the objective from the scenario definition. It can restore prerequisite groups and buildings, but won't replay the exact positions, injuries or queues from your previous attempt.

Choose **Retest full scenario** after the five attempts. The full scenario returns with hints off and a different setup when the design supports one. The comparison uses the same objective in both runs and shows any change in speed or hints.

## Scoring

Several objectives can run at once. Each has a deadline. Missing one costs a point and the others continue. A queue objective counts orders immediately, while a training objective counts finished units. You can rally new troops to a threatened position and switch fronts while they travel.

Stop a raid by engaging the attackers anywhere along the route and forcing them to retreat before they break through. A move into the marker alone earns no credit. Some raids choose the less defended of two targets when they spawn. Capturing a site still requires a unit to hold the site itself.

In a raid, villager downtime adds up across all workers who are interrupted, seeking shelter, inside or returning. In **Switching between Sacred Sites**, get two mill workers back to work as well as defending the camp.

For sustained villager production each starting Town Center has enough food for five villagers, then one more every four simulation seconds. Cancellations refund the allowance. Keep each queue going through the last fight even after reaching the quota. Each Town Center has its own idle limit. The short batch exercise has no food limit.

## Results

Only finished runs enter **History**. The exit icon at the upper left abandons the attempt. Best scenario times require a full score at 100% speed. Untimed guided drills have separate records.

On the timeline, a thick line marks the time available. A green dot marks completion and a red dot marks a missed deadline. Open **Details** beside an attempt to see the selection, order and completion times. For a mangonel dodge, reaction time starts when the stones leave the mangonel.

- **Camera** measures when the view first came within 400 map units of the objective after its cue. It cannot tell when you noticed the threat. A minimap dispatch can succeed without a camera time.
- **Response** measures time from the cue to the order that counted. When intercepting, the responding unit has to hit that wave. An unrelated early click gets no time credit. A pre-positioned guard may win without a timed response.
- **Corrections** counts detected errors such as sending a group the wrong way or leaving a recruit out. You can still complete an objective after correcting it. The median uses only clean attempts with a timed response.
- **Finished** includes travel or combat time. In the full run's objective table, completion times use the scenario clock.

## Examples

For example, in **Sheltering villagers**, clear the guards with your idle military shortcut and a move order. Box-select the five miners, then seek shelter or target the Town Center. You can skip moving the guards if you can already select the correct workers. A broad worker shortcut could also pick up the woodcutters.

In **Withdrawing a wounded knight**, try five varied attempts. After the initial withdrawal, look for one or two injured knights. When everyone is healthy, disengage from spearmen or send your knights against archers. Choose **Same setup** to rehearse just the initial pull.

In **Army control**, select **Stopping a cavalry charge** or **Dodging a mangonel volley**. Both start with five attempts. **Vary setup** can change the side, angle and timing of the attack. Try the same setup if you want to repeat one input. Hints show your own key assignments.

- **Stopping a cavalry charge**. Select the spearmen with 1. Right-click into the path between the knights and traders, then hold position with V or stop with S. The spears need a moment to set. The objective counts when an ordered spearman intercepts a charge and the group survives. Watch for lowered weapons and a ring over a stunned rider.
- **Dodging a mangonel volley**. Select the archers with 1. Wait for the stones to leave the mangonel, then right-click to move sideways. With Hints on, three circles show where the stones will land. With Hints off, follow the stones and their shadows. The targeted group must take no hits, and at least one threatened unit must escape after release.

Choose an exercise under **Army control**. Start guided to see prompts with your bindings. Each of these exercises runs five times by default.

- **Moving between volleys**. Attack with the archers. When the arrows leave, pull back at least half a tile, then attack again during reload. Repeat until you have three consecutive volleys. Keep everyone alive. Three of the four archers must complete the sequence.
- **Pulling a wounded knight back to a monk**. Select the wounded rider alone, send them back to the monk and hold the other knights in position. The rider has to move about two tiles and regain 10 HP. Bringing the monk up to the line or withdrawing everybody fails the exercise.
- **Switching targets between shots**. Select the handcannoneers and focus each horseman in turn. Switch during reload. An automatic hit on the second rider cannot replace a direct attack order. Both traders must survive.
- **Surrounding archers**. Send two groups of horsemen around different sides. Once they have split, attack from each side. The two hits must land within two seconds of each other.
- **Baiting a cavalry charge**. Hold your spears in place. Once the knight commits, pull the targeted archers behind the spears without getting hit.
- **Defending two camps at once**. Shelter miners in the outpost, switch to the wood line and focus the attacking knight with crossbows. Return the miners to work once the danger has passed.
- **Covering reinforcements**. Intercept the knight with spearmen. Move the new archers to the existing archers and add them to group 1. Keep the incoming archers unharmed.

See [simulation limits](simulation.md#limitations) for timing differences and the [editor guide](editor.md) to change an exercise.
