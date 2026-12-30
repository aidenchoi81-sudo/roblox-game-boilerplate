--!strict

local Playtest = {}

type Record = {
	JoinedAt: number,
	Rounds: number,
	GuardRounds: number,
	GoAgain: number,
	Offers: number,
	HasAnswered: boolean,
}

local records: { [Player]: Record } = {}

local function publish(player: Player, record: Record)
	player:SetAttribute("RoundsPlayed", record.Rounds)
	player:SetAttribute("SecondsPlayed", math.floor(os.clock() - record.JoinedAt))
	player:SetAttribute("GoAgainCount", record.GoAgain)
	player:SetAttribute("GoAgainOffers", record.Offers)
	player:SetAttribute("IsReady", record.HasAnswered)
end

function Playtest.Add(player: Player)
	records[player] = {
		JoinedAt = os.clock(),
		Rounds = 0,
		GuardRounds = 0,
		GoAgain = 0,
		Offers = 0,
		HasAnswered = true,
	}
	publish(player, records[player])
end

function Playtest.RoundFinished(player: Player, wasGuard: boolean)
	local record = records[player]
	if not record then
		return
	end
	record.Rounds += 1
	record.GuardRounds += if wasGuard then 1 else 0
	record.Offers += 1
	record.HasAnswered = false
	publish(player, record)
end

function Playtest.GoAgain(player: Player): boolean
	local record = records[player]
	if not record or record.HasAnswered then
		return false
	end
	record.HasAnswered = true
	record.GoAgain += 1
	publish(player, record)
	return true
end

function Playtest.CloseOffers()
	for player, record in records do
		record.HasAnswered = true
		publish(player, record)
	end
end

function Playtest.IsEveryoneReady(): boolean
	for _, record in records do
		if not record.HasAnswered then
			return false
		end
	end
	return next(records) ~= nil
end

function Playtest.Remove(player: Player)
	local record = records[player]
	if not record then
		return
	end
	records[player] = nil
	print(
		`[Freeze] Playtest: {player.Name} played {record.Rounds} rounds ({record.GuardRounds} as guard)`
			.. ` in {math.floor(os.clock() - record.JoinedAt)}s and pressed Go again`
			.. ` {record.GoAgain} of {record.Offers} times`
	)
end

return Playtest
