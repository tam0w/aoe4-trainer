# aoe4-trainer

[aoe4-trainer](https://aoe4.tamimmuhammed.com/) is a browser-based trainer for Age of Empires IV. It lets you practise a few seconds of a match at a time with your own hotkeys and settings. Pick a scenario from the library or build one around a situation you keep running into.
![Five miners and three spearmen mixed together beside the mining camp. The first hint shows the hotkey for selecting idle soldiers.](docs/sheltering-villagers.png)

## Why I Built It

I started out looking for a hotkey trainer because I have some fairly odd keybinds in AoE4. The one I tried was useful for practising things like queuing units and placing buildings.

Say I'm fighting over a Sacred Site and a few horsemen show up at my gold. I jump back home and drag a box around my villagers. I end up selecting the spearmen standing between them. My idle villager hotkey is useless here (they're all mining). How quickly can I get just those villagers into the Town Center and get back to the fight?

I could get raided in every game I play tonight and never get that particular selection again. Even in a custom game, I'd spend more time setting it up than practising it.

What I like about [Kovaak's](https://kovaaks.com/) is how specific you can get about the mouse movement you want to practise. I wanted the same thing for AoE4. In this case I'd spend five minutes picking the miners out of that crowd, then add the fight at the Sacred Site back in.

## Quick Start

1. [Open the trainer](https://aoe4.tamimmuhammed.com/) in a desktop browser. You don't need an account or a copy of AoE4.
2. If you use custom hotkeys, go to **Controls → Import hotkeys** and select your [`.rkp` file](docs/controls.md#setup).
3. Click the fullscreen button and allow keyboard access if prompted.
4. Pick any scenario. Press **Enter** to start or choose **Start guided** for prompts that show your hotkeys.

## Scenarios

A scenario is a part of a match you can play over and over. In **Fighting on two fronts**, you're defending two Sacred Sites when a raid hits home. To practise just the interception, choose **Repeat ×5** beside **Stop the raid at home** in the results. Then try it again with both sites to defend.

Other scenarios cover picking miners out of a crowd, adding reinforcements to control groups mid-fight and keeping two Town Centers producing villagers.

The [scenario editor](docs/editor.md) lets you modify any of the 38 built-in scenarios or build your own from scratch. You can share a scenario by sending someone a link.

![Switching between Sacred Sites in the scenario editor. Arrows show where each raid is headed.](docs/scenario-editor.png)

## Documentation

- [Controls and settings](docs/controls.md)
- [Scenarios and scoring](docs/scenarios.md)
- [Scenario editor](docs/editor.md)
- [Simulation and limitations](docs/simulation.md)
- [Running locally, testing and deployment](docs/development.md)

## Contributing

If something works here that would get your units killed in AoE4, please [open an issue](https://github.com/tam0w/aoe4-trainer/issues). Include the scenario, the orders you gave and what happened. For a custom scenario, include the editor's share link.

To contribute a scenario, [build and test it in the browser editor](AGENTS.md).

## Licenses

[MIT](LICENSE). See the [third-party notices](NOTICE.txt) and [art credits](ART.md). This is an independent project, unaffiliated with Microsoft, World's Edge or AoE4 World.
