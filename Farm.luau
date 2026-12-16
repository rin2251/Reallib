local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local PLR = Players.LocalPlayer

local Farm = {range = 150, weapon = nil}
local HIT = "21961235"
local run = 0
local heartbeat

-- {quest, NPC name, minimum level, slot inside the quest}
local QUESTS = {
	{"BanditQuest1","Bandit",0,1}, {"MarineQuest","Trainee",0,1},
	{"JungleQuest","Monkey",10,1}, {"JungleQuest","Gorilla",15,2}, {"JungleQuest","The Gorilla King",20,3},
	{"BuggyQuest1","Pirate",30,1}, {"BuggyQuest1","Brute",40,2}, {"BuggyQuest1","Bobby",55,3},
	{"DesertQuest","Desert Bandit",60,1}, {"DesertQuest","Desert Officer",75,2},
	{"SnowQuest","Snow Bandit",90,1}, {"SnowQuest","Snowman",100,2}, {"SnowQuest","Yeti",105,3},
	{"MarineQuest2","Chief Petty Officer",120,1}, {"MarineQuest2","Vice Admiral",130,2},
	{"SkyQuest","Sky Bandit",150,1}, {"SkyQuest","Dark Master",175,2},
	{"PrisonerQuest","Prisoner",190,1}, {"PrisonerQuest","Dangerous Prisoner",210,2},
	{"ImpelQuest","Warden",220,1}, {"ImpelQuest","Chief Warden",230,2}, {"ImpelQuest","Swan",240,3},
	{"ColosseumQuest","Toga Warrior",250,1}, {"ColosseumQuest","Gladiator",275,2},
}

-- Boss list confirmed by you (spelled as in the quest table)
local BOSSES = {
	["The Gorilla King"] = true, Bobby = true, Yeti = true, ["Vice Admiral"] = true,
	Warden = true, ["Chief Warden"] = true, Swan = true,
}

-- From your console log (14:37:44): PlayerGui.Main.Quest appears when a quest is accepted
local QUEST_PANEL: {string}? = {"Main", "Quest"}

local function questActive(): boolean?
	if not QUEST_PANEL then return nil end
	local node: Instance? = PLR:FindFirstChild("PlayerGui")
	for _, name in QUEST_PANEL do
		node = node and node:FindFirstChild(name)
	end
	if node and node:IsA("GuiObject") then return node.Visible end
	return nil
end

function Farm.weapons()
	local list, seen = {}, {}
	for _, box in {PLR.Character, PLR:FindFirstChild("Backpack")} do
		for _, t in box:GetChildren() do
			if t:IsA("Tool") and not seen[t.Name] then
				seen[t.Name] = true
				table.insert(list, t.Name)
			end
		end
	end
	return list
end

local function alive()
	local ch = PLR.Character
	local h = ch and ch:FindFirstChildOfClass("Humanoid")
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	if h and root and h.Health > 0 then return ch, h, root end
	return nil
end

local function selected(ch)
	local bp = PLR:FindFirstChild("Backpack")
	local t = ch:FindFirstChild(Farm.weapon) or (bp and bp:FindFirstChild(Farm.weapon))
	return t and t:IsA("Tool") and t or nil
end

local function living(m)
	local h = m:FindFirstChildOfClass("Humanoid")
	local root = m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("Head")
	if h and h.Health > 0 then return root end
	return nil
end

local function nearest(name, from)
	local env = workspace:FindFirstChild("Enemies")
	local best, dist = nil, math.huge
	for _, m in env and env:GetDescendants() or {} do
		if m:IsA("Model") and m.Name == name then
			local part = living(m)
			local d = part and (part.Position - from).Magnitude
			if d and d < dist then best, dist = m, d end
		end
	end
	return best
end

-- Highest normal mob for the level, unless a higher boss is unlocked and alive
local function choose(level, from)
	local base = QUESTS[1]
	for _, q in QUESTS do
		if not BOSSES[q[2]] and level >= q[3] then base = q end
	end
	local pick = base
	for _, q in QUESTS do
		if BOSSES[q[2]] and level >= q[3] and q[3] > base[3] and nearest(q[2], from) then pick = q end
	end
	return pick
end

local function attack(ch, tool, root)
	local env = workspace:FindFirstChild("Enemies")
	local hits, prim, best = {}, nil, math.huge
	for _, m in env and env:GetChildren() or {} do
		local part = m:IsA("Model") and living(m)
		local d = part and (part.Position - root.Position).Magnitude
		if d and d <= Farm.range then
			table.insert(hits, {m, part})
			if d < best then prim, best = part, d end
		end
	end
	if not prim then return end
	for _, box in {tool, ch, PLR:FindFirstChild("Backpack")} do
		for _, r in box:GetDescendants() do
			local n = string.lower(r.Name)
			if r:IsA("RemoteEvent") and (n == "m1remote" or (box == tool and (n:find("m1") or n:find("attack") or n:find("swing") or n:find("punch") or n:find("hit")))) then
				r:FireServer(1)
			end
		end
	end
	local mods = RS:FindFirstChild("Modules")
	local net = mods and mods:FindFirstChild("Net")
	local reg = net and net:FindFirstChild("RE/RegisterAttack")
	local hit = net and net:FindFirstChild("RE/RegisterHit")
	if reg then reg:FireServer(0.5, 1) end
	if hit then hit:FireServer(prim, hits, {}, HIT) end
end

Farm.height = 8 -- studs above the target
local target: Model? = nil
local hovering = false

local function hover(hum, root, part)
	hovering = true
	hum.PlatformStand = true -- stops the Humanoid from standing back up
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	-- -90 degrees on X points the character's front straight down
	root.CFrame = CFrame.new(part.Position + Vector3.new(0, Farm.height, 0)) * CFrame.Angles(math.rad(-90), 0, 0)
end

local function release()
	if not hovering then return end
	hovering = false
	local _, hum, root = alive()
	if hum then
		hum.PlatformStand = false
		root.CFrame = CFrame.new(root.Position)
		hum:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

function Farm.stop()
	run += 1
	target = nil
	release()
	if heartbeat then heartbeat:Disconnect(); heartbeat = nil end
end

function Farm.start(onError)
	Farm.stop()
	local me = run
	local data = PLR:FindFirstChild("Data")
	local level = PLR:FindFirstChild("Level") or (data and data:FindFirstChild("Level"))
	local remotes = RS:FindFirstChild("Remotes")
	local quest = remotes and remotes:FindFirstChild("QuestRequest")
	if not level or not quest then
		onError(if level then "QuestRequest not found" else "Level value not found")
		return
	end

	local flip = false
	heartbeat = RunService.Heartbeat:Connect(function()
		local ch, hum, root = alive()
		if not ch then return end
		local part = target and living(target)
		if part then hover(hum, root, part) else release() end
		local tool = selected(ch)
		if not tool then return end
		flip = not flip
		if flip then hum:UnequipTools() else hum:EquipTool(tool) end
		attack(ch, tool, root)
	end)

	task.spawn(function()
		local last
		while run == me do
			local _, _, root = alive()
			if not root then
				task.wait(0.3)
				continue
			end
			local pick = choose(level.Value, root.Position)
			local active = questActive()
			-- Panel unset: only ask when the target quest changes, so progress is never reset
			if pick ~= last or active == false then
				local ok = pcall(function()
					quest:InvokeServer("StartQuest", {Number = pick[4], Table = pick[1]})
				end)
				if ok then last = pick end
				task.wait(0.5)
			end
			local _, _, now = alive()
			local npc = now and nearest(pick[2], now.Position)
			while run == me and npc and npc.Parent do
				local ch = alive()
				if not ch or not living(npc) then break end
				target = npc
				local tool = ch:FindFirstChild(Farm.weapon)
				if tool and tool:IsA("Tool") then pcall(tool.Activate, tool) end
				task.wait(0.1)
			end
			if run == me then target = nil end
			task.wait(0.3)
		end
	end)
end

return Farm
