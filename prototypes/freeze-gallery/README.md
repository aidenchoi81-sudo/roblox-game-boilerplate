# Freeze! Gallery prototype

Grey-block test of one question: is it fun to hold still while the guard walks past?

## How to test

1. Open `FreezeGallery.rbxl` in Roblox Studio and press Play (F5). The room you see before that is a preview; players, bots and controls only appear in Play.
2. Round 1 you are a thief: take a painting (hold E) and carry it to a green exit.
3. When the guard comes, stand by an empty plinth and press 1 to 4 to freeze. Space steps down. You wobble more the longer you hold.
4. Round 2 you are the guard: walk up to a statue that wobbles and press E to accuse. You have 3 wrong guesses.
5. For 2 to 4 players use Test > Clients and Servers. The results screen shows rounds, time and how often each player pressed Go again.

Touch gets on-screen buttons. Gamepad uses X to take or accuse, the D-pad to pose and A to step down.

## Choices the brief left open

- The guard is faster than the thieves, so hiding beats running.
- A posed player turns into the same blocky statue as the real ones, so avatars never give anyone away.
- The lights go out every 30 seconds and about half the real statues move, so the guard cannot win by memory. Set `Blackout.Enabled` to `false` to compare.
- With no accusations left, the guard can still grab thieves who are moving.
- If every human thief is caught by a bot guard, the round ends early instead of making them wait.

Every tuning number is in `src/shared/Config.luau`.

## Working on it

`./check.sh` formats, type-checks and builds `build/FreezeGallery.rbxl`. It needs Lune, the tools in the repository's `aftman.toml` and `globalTypes.d.luau`; set `GLOBAL_TYPES` to use a copy elsewhere.

With [Lune](https://github.com/lune-org/lune) installed:

- `lune run tests/round.luau` plays three rounds against a stand-in for the Roblox engine.
- `lune run tests/balance.luau 40` plays 40 all-bot rounds and prints win rates. Add settings such as `Guard.WalkSpeed=15` to try numbers.

The stand-in has no real physics, rendering, sound or network, so it does not replace playing in Studio.
