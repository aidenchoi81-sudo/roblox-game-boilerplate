--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

export type Entry = { Player: Player?, Role: "Guard" | "Thief" }

local Roster = {}

local lastGuardRound: { [Player]: number } = {}
local previousGuard: Player? = nil

function Roster.Forget(player: Player)
	lastGuardRound[player] = nil
	if previousGuard == player then
		previousGuard = nil
	end
end

function Roster.PickGuard(players: { Player }, round: number): Player?
	if #players == 0 or (#players == 1 and (round == 1 or previousGuard == players[1])) then
		return nil
	end
	local best, bestRound = players[1], math.huge
	for _, player in players do
		local last = lastGuardRound[player] or 0
		if last < bestRound then
			best, bestRound = player, last
		end
	end
	return best
end

function Roster.Next(players: { Player }, round: number): { Entry }
	local guard = Roster.PickGuard(players, round)
	previousGuard = guard
	if guard then
		lastGuardRound[guard] = round
	end
	local entries: { Entry } = { { Player = guard, Role = "Guard" } }
	for _, player in players do
		if player ~= guard then
			table.insert(entries, { Player = player, Role = "Thief" })
		end
	end
	while #entries < Config.Round.ActorCount do
		table.insert(entries, { Role = "Thief" })
	end
	return entries
end

return Roster
