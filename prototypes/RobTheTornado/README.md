# Rob the Tornado (prototype)

A grey-block test of one question: is harpooning loot out of a tornado and racing it home fun?
It is self-contained and does not use the boilerplate's services or packages.

## How to test

1. Open `RobTheTornado.rbxl` in Roblox Studio and press Play (F5). Walk to the orange truck and press E to drive.
2. Drive to the tornado (WASD), stop outside the red circle, and click loot when the gold ring is on it. Hold click to reel, let go when the bar turns red.
3. Drive back to the green yard with as much as you dare. Once you have loot the storm chases with its red area at your back tires, so keep the gas down.
   Banked loot goes in the fenced pen behind the yard; get out and walk up to the gate to go in.
4. For touch, use Test > Device and pick a phone. For co-op, use Test > Clients and Servers with 2 to 4 players. One drives, the rest press F to ride and shoot.
5. The box at the top right counts runs, trips home, throws, time played and storms you chose to go out for again. The server output prints the same line when a run ends or a player leaves.

Gamepad: left stick drives, right stick looks, RT fires and reels, X drives, Y rides.

In Studio only, number keys jump to a state: 1 brings the storm close, 2 fills the truck, 3 throws the truck, 4 ends the storm.

## Tuning

Every number is in `src/shared/Config.luau`.

## Source

| Folder | Contents |
| --- | --- |
| `src/shared` | Config, and the pure rules both sides run: reel, storm, orbit, driving, throw path |
| `src/server` | `Match` (all rules and outcomes), truck and map builders, `Main` |
| `src/client` | Input, truck handling, camera, storm and loot visuals, harpoon, HUD, sound |
| `tests` | Lune scripts that run the rules and whole simulated runs without Studio |

The map is saved in `assets/Map.rbxm` so it shows before you press Play. `assets/Preview.rbxm` is a still truck and tornado that the server removes on Play. Both come from the builders in `src/server`.

Build with:

```sh
lune run scripts/Bake .
rojo build default.project.json -o build/RobTheTornado.rbxl
```

Tests, from this folder, with [Lune](https://github.com/lune-org/lune) 0.10.4:

```sh
lune run tests/Rules .
lune run tests/MapFile .
lune run tests/Simulate .
lune run tests/Play . Touch 180 3
```

`Play` runs the real client and server scripts against a small stand-in for the engine in `tests/FakeEngine.luau`. It does not cover real physics, networking or how the interface looks.

The interface is built in code because there was no Studio connection when this was made.
