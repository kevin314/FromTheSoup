You are required to use and document your use of at least one generative AI tool for coding when making your game. It can be just using chatbot or attempting actual software engineering by trying use agentic development such as Claude Code. You are required to document your use of the tools and will need to record some data about how well/poorly the LLM  functioned for you.

Save any/all chat transcripts to submit with the project

Create a list of which assets were produced by the LLM or AI tool 

For each significant task you give the LLM, keep a record of how well the LLM performed. Did it one-shot the task you gave it or did you need to fix things?


# Initial Design
I've always really enjoyed browser games Bubble Tanks, UPGRADE COMPLETE! and later on, io games like diep.io. They involved a clear sense of accomplishment and progression with their upgrade systems, and it made it very engaging to see my controllable "character" level up and become more powerful. So my initial idea was to prompt Claude (Opus 5.5), to help me design a game involving evolutions that the player goes through.

I thought this idea could work well with all the meshes I can create using Meshy or Claude, as each evolution branch could essentially involve a new look/mesh for my character.

So the agent came up with a pretty solid set of mechanics for the game, involving an apex predator, food, a spawner that manages the population on the map, etc. All of this was done in one-shot, with my simple prompt being "come up with a game involving evolution."

# Environment Setup

After the design and proposal were done, I switched to Claude Code (Opus 5.5), the agentic coding tool, to set up the actual project. Before writing any code, I had it review the proposal first. It pointed out five gaps I hadn't considered: how to decide who can eat whom when two creatures are about the same size, how the boss fight actually works, how to animate Meshy models (they come out unrigged, and auto-rigging is built for humanoids, not fish), normalizing the scale of Meshy imports, and whether the high score should be saved between sessions.

Next I had it `git init` the repo. It one-shot this, adding a Godot-specific `.gitignore` and setting up Git LFS for models, textures and audio, which matched what I had written in the proposal.

Then I asked it to set up the project skeleton. Godot wasn't installed on my machine yet, so it wrote every file by hand without being able to test anything: `project.godot` with the input map and physics layer names, the main scene (an underwater environment with fog and a seafloor), a player with swimming controls and a follow camera, a `GameState` global for health/score/evolution, a `Creature` base class, a stub spawner, a HUD, a README, and an LLM usage log. One design choice I liked is that each evolution stage is its own data file (`resources/evolution/*.tres`), so I can rebalance the evolution tree without touching code. It also caught and fixed one bug on its own before I ran anything (the model's facing broke when swimming straight up or down).

Finally, I asked how to install Godot, and Claude installed it for me with Homebrew (`brew install --cask godot`), which got Godot 4.7.2. It then loaded the project without opening a window to check for errors. Its first attempt silently didn't run because it used the `timeout` command, which doesn't exist on macOS. It noticed this and reran the check. The project loaded with no script or scene errors. Since the skeleton had targeted Godot 4.3, it updated the project to 4.7. One harmless warning remains when the game exits, caused by the evolution stage data type referencing itself; Claude recommended leaving it.

| Task | One-shot? | Fixes needed |
|---|---|---|
| Review the proposal | n/a (feedback only) | None |
| `git init` with `.gitignore` and Git LFS | Yes | None |
| Project skeleton | Mostly | Claude fixed one bug on its own. It had to update the target version from Godot 4.3 to 4.7 after the install. A harmless warning on exit remains |
| Install Godot and check the project | Mostly | Claude's first check failed silently (`timeout` isn't on macOS). It caught this and reran it |
| My own fixes | — | None at this stage; see Gameplay Implementation for issues found once I played it |

# Gameplay Implementation

Next, I asked Claude Code to implement the whole plan from the proposal. In one pass it built every mechanic using placeholder shapes (colored spheres with eyes) so the game would be playable before the Meshy models were ready: prey that flee, predators that chase or flee depending on size, the apex predator boss, food orbs, healing kelp, a spawner with a difficulty ramp, the Dart/Urchin branch-choice menu, Dash and Spikes, a boss health bar, invisible arena walls, and a game-over/victory screen with restart and a saved high score.

Since Claude can't play the game itself, it wrote a scripted smoke test (`tests/smoke_test.tscn`) that drives the real mechanics without opening a window (moving creatures onto the player, filling the evolution meter, pressing the branch buttons, and so on). The test caught one real bug: an Urchin's spikes could damage the boss at Stage 2, when the proposal says only Stage 3 can. Claude fixed it. Two other failures turned out to be bugs in the test itself. Claude also made a mistake of its own: its test runs saved a fake high score (503) into my real save file. It noticed, deleted the file, and made the test skip saving.

So by its own checks this was nearly a one-shot. But when I actually played it, I found three problems that the automated test couldn't catch, because they're about how the game feels, not whether the code works:

1. **Predators chased forever.** Once an enemy fish locked on, it never stopped, so all I could do was run.
2. **Evolution orbs were hard to pick up.** They were tiny and barely moved, so they were fiddly to touch.
3. **Orbs gave too little progress.** Each orb was worth 5 points against a 100-point meter, so filling the bar took far too long.

I described these to Claude in plain language and it made these changes:

1. Predators now give up after chasing for 4 seconds and ignore the player for 6 seconds. A chase also ends if I get 20 units away. Their detection range dropped from 18 to 12, and any creature that lands a hit now swims away for 1.5 seconds so it can't pin me.
2. Orbs are over twice as big, with a larger pickup radius, and they drift faster. Orbs within a few units get pulled toward me, and that pull radius grows as I evolve.
3. Orbs are now worth 12 points at Stage 1 (about 9 orbs to evolve, instead of 20), and their value scales with my size so they stay useful at Stage 2.

Claude added tests for each fix (predators give up, attackers back off, orbs give their full value, nearby orbs get pulled in), and all 41 checks pass.

After playing again, I still had to collect too many orbs, and there weren't enough of them around. Claude made a second balance pass:

- Orbs are now worth 20 points at Stage 1 (5 orbs to evolve) and 40 at Stage 2.
- The arena-wide orb count doubled from 40 to 80.
- The spawner now keeps at least 15 orbs within 20 units of the player, topping them up as I eat them or swim away. Before, orbs were spread evenly through the whole 90×30×90 arena, so the area around me often felt empty. A cap stops the total from growing without limit.

Its first test run had one failure, but it was the test's own fault: it expected exactly 80 orbs and didn't account for the new nearby top-up. Claude updated the test, and all checks pass.

| Task | One-shot? | Fixes needed |
|---|---|---|
| Implement all gameplay from the proposal | Code: mostly. Game feel: no | Claude's own test caught a boss-damage bug, and it cleaned up a high score its tests had saved. My playtest found three feel problems: endless chasing, hard-to-collect orbs, and orbs worth too little |
| Fix the three playtest issues | Partly | Chasing and pickup fixes worked. The orb economy was still too slow and needed a second round |
| Second orb balance pass | To be confirmed by playtesting | Automated checks pass. I still need to play it again to judge the feel |
