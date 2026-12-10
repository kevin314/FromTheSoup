# From the Soup

A 3D underwater evolution game for CS 415. Start as a tiny blob, eat to grow, evolve along a branching tree, and take down the apex predator. See the [proposal](<From the Soup — CS 415 4-Credit Game Proposal.md>).

## Requirements

- Godot 4.7+ (standard build, GDScript); `brew install --cask godot`
- Git LFS (`git lfs install`): models, textures and audio are stored in LFS

## Running

Open `project.godot` in Godot and press F5.

**Controls:** WASD to swim, mouse to look, Space/Shift to rise/sink, E or right mouse for your ability, Esc to free the mouse.

## Testing

```sh
godot --headless --path . res://tests/smoke_test.tscn
```

Runs the core loop (spawning, eating, healing, branch choice, Dash, Spikes, boss fight) and exits non-zero on failure.

## Layout

| Path | Contents |
|---|---|
| `scenes/` | `.tscn` scenes: `main`, `player/`, `creatures/`, `pickups/`, `ui/` |
| `scripts/autoload/` | `GameState`: health, score, evolution progress, win/lose |
| `scripts/player/` | Player swim controller and camera |
| `scripts/creatures/` | `Creature` base class plus `Prey`, `Predator`, `ApexPredator` |
| `scripts/pickups/` | Food and healing kelp |
| `scripts/world/` | Spawner and arena logic |
| `scripts/resources/` | `EvolutionStage` resource definition |
| `resources/evolution/` | One `.tres` per form; edit these to tune the evolution tree |
| `models/` | Game-ready GLBs (`player/`, `creatures/`, `environment/`) |
| `meshes/` | Raw Meshy exports (FBX + textures); ignored by Godot |
| `tools/meshy_to_glb.py` | Blender script: raw Meshy FBX → decimated, normalized GLB |
| `textures/`, `audio/` | Other assets |
| `tests/` | Headless gameplay smoke test |
| `docs/` | LLM usage log and other course docs |

## Evolution tree

```
Blob ──┬── Dart ───── Barracuda          (Dash)    ← hunters
       └── Urchin ─── Leviathan Urchin   (Spikes)  ← grazers
```

**Diet-driven evolution:** there is no menu, your diet picks your path. Everything you eat adds diet points equal to its evolution value × a weight (plankton orbs ×1, prey ×2.5, predators ×3). When the meter fills, you become the next form whose `diet_lean` (−1 grazer … +1 hunter) is closest to your own lean. In practice, getting about 30% or more of your growth from hunting makes you a Dart. The HUD shows a Grazer/Hunter meter and an "Evolving into" preview. Weights are in `GameState.DIET_WEIGHTS`; each form's lean is in its `.tres` file.
