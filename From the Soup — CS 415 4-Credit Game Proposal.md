# From the Soup — CS 415 4-Credit Game Proposal

*From the Soup* is a 3D underwater evolution game. The player starts as a tiny creature, eats to grow, and evolves through a branching set of forms, each one a model generated with Meshy, until it is strong enough to take down the apex predator hunting it.

## Technology

The game will be built in the Godot 4 engine with GDScript, targeting desktop (Windows/macOS), with an optional HTML5 web export if time allows. All 3D models for creatures, food, plants and the arena dressing will be generated with Meshy (text-to-3D and image-to-3D) and imported into Godot as GLB files. Simple collision shapes will be added in Godot because Meshy's generated meshes are high-poly. The project will be kept in a GitHub repository with Git LFS for model and texture files.

## LLM

I will use Anthropic's Claude in two ways. I will use the Claude chat interface for design discussion and planning, and Claude Code (an agentic coding tool) to implement game systems directly in the Godot project's script and scene files. All chat transcripts will be saved. For each major task I give the LLM, I will record whether it one-shot the task, what I had to fix, and roughly how long the task took.

## Game Genre

From the Soup is a 3D arcade survival / evolution game in the eat-or-be-eaten style, played from a third-person camera in an enclosed underwater arena. Its distinguishing feature is a branching evolution tree. At the second stage the player chooses between two evolutionary paths, and each path changes the creature's model, size and special ability, so different runs play differently.

## Goals

The player's goal is to survive, grow, and reach a final evolved form, then defeat the apex predator that roams the arena. The player earns evolution points and score by eating food and smaller creatures, while avoiding or escaping larger predators that damage them. Filling the evolution meter triggers an evolution. The game is won by eating the apex predator at the final stage and lost if the player's health reaches zero. A high score (based on creatures eaten and time survived) gives replay value.

## Actors

- **Player creature:** controlled by the player. It has five Meshy-generated forms: Stage 1 *Blob*; Stage 2 *Dart* or *Urchin*; and Stage 3 *Barracuda* (final Dart form) or *Leviathan Urchin* (final Urchin form).
- **Food particles:** small drifting plankton that give a few evolution points.
- **Prey fish:** small creatures that swim around and flee from the player when nearby.
- **Predators:** larger creatures that chase the player when they are bigger than the player, and flee once the player has outgrown them.
- **Apex predator (boss):** a large creature with high health that can only be defeated by a Stage 3 player.
- **Healing kelp:** a pickup that restores health and respawns at random locations.
- **Spawner:** keeps the arena stocked with food, prey and predators, and increases the difficulty over time.
- **Arena:** the bounded underwater environment (rocks, coral and seafloor props from Meshy) that confines movement.
- **HUD:** displays health, score, evolution meter and current stage, plus a game-over/victory screen with restart.

## Mechanics

- **Swim:** the player moves freely through the arena with keyboard and mouse controls and a follow camera.
- **Eat:** touching a creature smaller than the player eats it, removing it and awarding evolution points and score.
- **Take damage:** touching a creature larger than the player damages the player and briefly knocks them back. The player dies when health reaches zero.
- **Heal:** collecting healing kelp restores health up to a maximum.
- **Evolve:** filling the evolution meter swaps the player's model, increases its size, and changes its stats (speed, max health).
- **Branch choice:** on reaching Stage 2, the player chooses Dart or Urchin, which decides their ability and final form.
- **Dash (Dart path):** a short-cooldown burst of speed for catching prey and escaping predators.
- **Spikes (Urchin path):** predators that bite the player take contact damage, and the player takes reduced damage.
- **Predator AI:** predators chase the player when bigger and flee when smaller. Prey always flee when the player is near.
- **Difficulty ramp:** the spawner gradually increases predator count and speed over time.
- **Boss fight:** the apex predator can be damaged and eaten only by a Stage 3 player, which wins the game.
- **Restart:** resets health, score, evolution stage, and all spawned actors.
