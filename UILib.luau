--!strict
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Theme = {
	Bg = Color3.new(0, 0, 0), Light = Color3.new(1, 1, 1),
	Dark = Color3.fromRGB(23, 23, 23), Panel = Color3.fromRGB(44, 44, 44),
	Fill = Color3.fromRGB(136, 136, 136), Font = Enum.Font.GothamBlack,
}

local Library = {}

local function new(class: string, props: {[string]: any}, parent: Instance?): any
	local obj: any = Instance.new(class)
	for k, v in props do obj[k] = v end
	obj.Parent = parent
	return obj
end

-- Cut top-left and bottom-right corners, built from 1px strips (no image assets)
local function shape(class: string, parent: Instance, size: UDim2, pos: UDim2, color: Color3, cut: number)
	local holder = new(class, {Size = size, Position = pos, BackgroundTransparency = 1, BorderSizePixel = 0}, parent)
	if class == "TextButton" then holder.Text = "" end
	local parts = {}
	local function strip(p: UDim2, s: UDim2)
		table.insert(parts, new("Frame", {Position = p, Size = s, BackgroundColor3 = color, BorderSizePixel = 0}, holder))
	end
	strip(UDim2.fromOffset(0, cut), UDim2.new(1, 0, 1, -cut * 2))
	for i = 0, cut - 1 do
		strip(UDim2.fromOffset(cut - i, i), UDim2.new(1, -(cut - i), 0, 1))
		strip(UDim2.new(0, 0, 1, -cut + i), UDim2.new(1, -(i + 1), 0, 1))
	end
	local function paint(c: Color3)
		for _, f in parts do TweenService:Create(f, TweenInfo.new(0.2), {BackgroundColor3 = c}):Play() end
	end
	return holder, paint
end

local function text(parent: Instance, str: string, color: Color3, size: UDim2?, pos: UDim2?): TextLabel
	return new("TextLabel", {
		Text = str, TextColor3 = color, Font = Theme.Font, TextSize = 15, ZIndex = 2,
		BackgroundTransparency = 1, Size = size or UDim2.fromScale(1, 1), Position = pos or UDim2.new(),
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, parent)
end

local function isPress(i: InputObject)
	return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
end

function Library.new(opts: {Title: string?, Parent: Instance?, ToggleKey: Enum.KeyCode?,
	Theme: any?, OpenText: string?, Logo: string?}?)
	local o: any = opts or {}
	-- Theme: Color3 or {r, g, b}; replaces every white in the UI
	local t = o.Theme
	Theme.Light = if typeof(t) == "Color3" then t elseif t then Color3.fromRGB(t[1], t[2], t[3]) else Color3.new(1, 1, 1)
	local connections: {RBXScriptConnection} = {}
	local function connect(signal: any, fn: any)
		table.insert(connections, signal:Connect(fn))
	end

	local gui = new("ScreenGui", {Name = "WrenchUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling},
		o.Parent or Players.LocalPlayer:WaitForChild("PlayerGui"))

	local openText = o.OpenText or "OPEN"
	local openBtn = shape("TextButton", gui, UDim2.fromOffset(150, 44), UDim2.new(0.5, -75, 0, 12), Theme.Bg, 11)
	local hasLogo = o.Logo ~= nil and o.Logo ~= ""
	if hasLogo then
		new("ImageLabel", {Image = o.Logo, BackgroundTransparency = 1, ZIndex = 2, ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(12, 7)}, openBtn)
	end
	text(openBtn, openText, Theme.Light, UDim2.new(1, if hasLogo then -54 else -16, 1, 0),
		UDim2.fromOffset(if hasLogo then 46 else 8, 0))

	local win = shape("Frame", gui, UDim2.fromOffset(540, 300), UDim2.fromScale(0.5, 0.55), Theme.Bg, 26)
	win.AnchorPoint = Vector2.new(0.5, 0.5)
	local scale = new("UIScale", {}, win)
	local camera = workspace.CurrentCamera
	local base, opened, anim = 1, true, 0
	local function fit()
		local v = camera.ViewportSize
		base = math.clamp(math.min(v.X / 600, v.Y / 380), 0.4, 1)
		if opened then scale.Scale = base end
	end
	fit()
	connect(camera:GetPropertyChangedSignal("ViewportSize"), fit)

	local bar = new("Frame", {Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, Active = true, ZIndex = 2}, win)
	text(bar, o.Title or "WRENCH HUB", Theme.Light)

	local function toggleWindow()
		opened = not opened
		anim += 1
		local me = anim
		if opened then
			if not win.Visible then scale.Scale = base * 0.8 end
			win.Visible = true
		end
		local info = TweenInfo.new(0.25, Enum.EasingStyle.Quint, if opened then Enum.EasingDirection.Out else Enum.EasingDirection.In)
		TweenService:Create(scale, info, {Scale = if opened then base else 0.01}):Play()
		task.delay(0.25, function()
			if me == anim and not opened then win.Visible = false end
		end)
	end
	connect(UIS.InputBegan, function(i, processed)
		if not processed and i.KeyCode == (o.ToggleKey or Enum.KeyCode.RightShift) then toggleWindow() end
	end)

	-- One drag at a time, shared by the title bar and sliders
	local drag: ((Vector3) -> ())? = nil
	local dragInput: InputObject? = nil
	local function startDrag(i: InputObject, fn: (Vector3) -> ())
		drag, dragInput = fn, i
	end
	connect(UIS.InputChanged, function(i)
		if drag and dragInput then
			local mouse = dragInput.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseMovement
			if mouse or i == dragInput then drag(i.Position) end
		end
	end)
	connect(UIS.InputEnded, function(i)
		if dragInput and (i == dragInput or i.UserInputType == dragInput.UserInputType) then drag, dragInput = nil, nil end
	end)
	connect(UIS.WindowFocusReleased, function() drag, dragInput = nil, nil end)
	local moved = false
	connect(openBtn.InputBegan, function(i)
		if isPress(i) then
			local from, start = i.Position, openBtn.Position
			moved = false
			startDrag(i, function(p)
				local dx, dy = p.X - from.X, p.Y - from.Y
				if math.abs(dx) + math.abs(dy) > 8 then moved = true end
				if moved then
					openBtn.Position = UDim2.new(start.X.Scale, start.X.Offset + dx, start.Y.Scale, start.Y.Offset + dy)
				end
			end)
		end
	end)
	connect(openBtn.Activated, function()
		if not moved then toggleWindow() end
		moved = false
	end)
	connect(bar.InputBegan, function(i)
		if isPress(i) then
			local from, start = i.Position, win.Position
			startDrag(i, function(p)
				win.Position = UDim2.new(start.X.Scale, start.X.Offset + p.X - from.X, start.Y.Scale, start.Y.Offset + p.Y - from.Y)
			end)
		end
	end)

	local function scroller(pos: UDim2, size: UDim2, parent: Instance)
		local s = new("ScrollingFrame", {Position = pos, Size = size, BackgroundTransparency = 1, BorderSizePixel = 0,
			ScrollBarThickness = 4, ScrollBarImageColor3 = Theme.Light, ScrollingDirection = Enum.ScrollingDirection.Y, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y}, parent)
		new("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, s)
		return s
	end
	local tabList = scroller(UDim2.fromOffset(16, 44), UDim2.new(0, 124, 1, -56), win)

	local window: any = {}
	local pages: {any} = {}

	function window:Tab(name: string)
		local button, paint = shape("TextButton", tabList, UDim2.new(1, -8, 0, 46), UDim2.new(), Theme.Bg, 12)
		local label = text(button, name, Theme.Light)
		label.TextSize = 16
		local page = scroller(UDim2.fromOffset(150, 44), UDim2.new(1, -162, 1, -56), win)
		local function select()
			for _, p in pages do p.set(false) end
			page.Visible = true
			paint(Theme.Light)
			label.TextColor3 = Theme.Bg
		end
		table.insert(pages, {set = function(_: boolean)
			page.Visible = false
			paint(Theme.Bg)
			label.TextColor3 = Theme.Light
		end})
		connect(button.Activated, select)
		if #pages == 1 then select() else page.Visible = false end

		local order = 0
		local function row(title: string?, height: number?)
			order += 1
			local r = new("Frame", {Size = UDim2.new(1, -8, 0, height or 40), BackgroundTransparency = 1, LayoutOrder = order}, page)
			if title then
				text(r, title, Theme.Light, UDim2.new(1, -170, 0, 40)).TextXAlignment = Enum.TextXAlignment.Left
			end
			return r
		end

		local tab: any = {}

		function tab:Section(title: string)
			local r = row(nil, 26)
			text(r, title, Theme.Fill).TextXAlignment = Enum.TextXAlignment.Left
		end

		function tab:Label(value: string)
			local l = text(row(nil, 28), value, Theme.Light)
			l.TextXAlignment = Enum.TextXAlignment.Left
			return {Set = function(v: string) l.Text = v end}
		end

		function tab:Button(title: string, callback: () -> ())
			local b = shape("TextButton", row(title), UDim2.fromOffset(150, 40), UDim2.new(1, -150, 0, 0), Theme.Light, 10)
			text(b, "Button", Theme.Bg)
			connect(b.Activated, function() task.spawn(callback) end)
		end

		function tab:Toggle(title: string, default: boolean, callback: (boolean) -> ())
			local b, paint = shape("TextButton", row(title), UDim2.fromOffset(90, 40), UDim2.new(1, -90, 0, 0), Theme.Panel, 9)
			local knob, paintKnob = shape("Frame", b, UDim2.fromOffset(34, 32), UDim2.fromOffset(4, 4), Theme.Light, 7)
			knob.ZIndex = 2
			local state = default
			local function render()
				paint(if state then Theme.Light else Theme.Panel)
				paintKnob(if state then Theme.Dark else Theme.Light)
				TweenService:Create(knob, TweenInfo.new(0.15), {Position = UDim2.fromOffset(if state then 52 else 4, 4)}):Play()
			end
			local function set(v: boolean)
				state = v
				render()
				task.spawn(callback, v)
			end
			render()
			connect(b.Activated, function() set(not state) end)
			return {Set = set, Get = function() return state end}
		end

		function tab:Slider(title: string, min: number, max: number, default: number, step: number, callback: (number) -> ())
			assert(max > min and step > 0, "Slider: need max > min and step > 0")
			local r = row(title, 66)
			local shown = text(r, "", Theme.Light, UDim2.fromOffset(100, 40), UDim2.new(1, -100, 0, 0))
			local hit = new("TextButton", {Text = "", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 28)}, r)
			local track = new("Frame", {Position = UDim2.new(0, 14, 0.5, -6), Size = UDim2.new(1, -28, 0, 12), BackgroundColor3 = Theme.Panel, BorderSizePixel = 0}, hit)
			local fill = new("Frame", {BackgroundColor3 = Theme.Fill, BorderSizePixel = 0}, track)
			local knob = shape("Frame", track, UDim2.fromOffset(28, 26), UDim2.new(), Theme.Light, 7)
			knob.AnchorPoint, knob.ZIndex = Vector2.new(0.5, 0.5), 2
			local value = min
			local function apply(v: number)
				value = math.clamp(min + math.floor((v - min) / step + 0.5) * step, min, max)
				local a = (value - min) / (max - min)
				fill.Size, knob.Position = UDim2.fromScale(a, 1), UDim2.fromScale(a, 0.5)
				shown.Text = string.format("%.10g", value)
			end
			local function set(v: number)
				local old = value
				apply(v)
				if value ~= old then task.spawn(callback, value) end
			end
			apply(default)
			connect(hit.InputBegan, function(i)
				if not isPress(i) then return end
				local function move(p: Vector3)
					local w = track.AbsoluteSize.X
					if w > 0 then set(min + math.clamp((p.X - track.AbsolutePosition.X) / w, 0, 1) * (max - min)) end
				end
				page.ScrollingEnabled = false
				local ended: RBXScriptConnection
				ended = i:GetPropertyChangedSignal("UserInputState"):Connect(function()
					if i.UserInputState == Enum.UserInputState.End or i.UserInputState == Enum.UserInputState.Cancel then
						page.ScrollingEnabled = true
						ended:Disconnect()
					end
				end)
				move(i.Position)
				startDrag(i, move)
			end)
			return {Set = set, Get = function() return value end}
		end

		function tab:Dropdown(title: string, items: {string}, default: string, callback: (string) -> ())
			local r = row(title)
			local head = shape("TextButton", r, UDim2.fromOffset(160, 40), UDim2.new(1, -160, 0, 0), Theme.Panel, 10)
			local current = text(head, default, Theme.Light, UDim2.new(1, -40, 1, 0))
			local arrow = text(head, "▼", Theme.Light, UDim2.fromOffset(36, 40), UDim2.new(1, -38, 0, 0))
			local value, open = default, false
			local options = {}
			local function show(v: boolean)
				open = v
				arrow.Text = if v then "▲" else "▼"
				r.Size = UDim2.new(1, -8, 0, if v then 40 + #items * 32 else 40)
				for _, b in options do b.Visible = v end
			end
			local function set(v: string)
				if not table.find(items, v) then return end
				value, current.Text = v, v
				task.spawn(callback, v)
			end
			local function build(list: {string})
				show(false)
				for _, b in options do b:Destroy() end
				table.clear(options)
				items = list
				for i, item in items do
					local b = new("TextButton", {Text = item, Font = Theme.Font, TextSize = 14, TextColor3 = Theme.Light,
						BackgroundColor3 = Theme.Dark, BorderSizePixel = 0, Visible = false,
						Size = UDim2.fromOffset(160, 30), Position = UDim2.new(1, -160, 0, 42 + (i - 1) * 32)}, r)
					table.insert(options, b)
					b.Activated:Connect(function() set(item); show(false) end)
				end
			end
			build(items)
			connect(head.Activated, function() show(not open) end)
			return {Set = set, Refresh = build, Get = function() return value end}
		end

		function tab:Textbox(title: string, placeholder: string, callback: (string) -> ())
			local box = new("TextBox", {Text = "", PlaceholderText = placeholder, ClearTextOnFocus = false, Font = Theme.Font,
				TextSize = 14, TextColor3 = Theme.Light, BackgroundColor3 = Theme.Panel, BorderSizePixel = 0,
				Size = UDim2.fromOffset(160, 36), Position = UDim2.new(1, -160, 0, 2)}, row(title))
			connect(box.FocusLost, function() task.spawn(callback, box.Text) end)
			return {Get = function() return box.Text end}
		end

		function tab:Keybind(title: string, default: Enum.KeyCode, callback: () -> ())
			local b = shape("TextButton", row(title), UDim2.fromOffset(120, 40), UDim2.new(1, -120, 0, 0), Theme.Panel, 10)
			local label = text(b, default.Name, Theme.Light)
			local key, waiting = default, false
			connect(b.Activated, function() waiting, label.Text = true, "..." end)
			connect(UIS.InputBegan, function(i, processed)
				if waiting then
					if i.UserInputType ~= Enum.UserInputType.Keyboard then return end
					if i.KeyCode ~= Enum.KeyCode.Escape then key = i.KeyCode end
					waiting, label.Text = false, key.Name
				elseif not processed and i.KeyCode == key then
					task.spawn(callback)
				end
			end)
			return {Get = function() return key end}
		end

		return tab
	end

	local toasts = new("Frame", {Position = UDim2.new(1, -276, 0, 12), Size = UDim2.new(0, 264, 1, -24), BackgroundTransparency = 1}, gui)
	new("UIListLayout", {Padding = UDim.new(0, 8), VerticalAlignment = Enum.VerticalAlignment.Bottom}, toasts)

	function window:Notify(message: string, seconds: number?)
		local t = shape("Frame", toasts, UDim2.new(1, 0, 0, 48), UDim2.new(), Theme.Bg, 12)
		text(t, message, Theme.Light)
		task.delay(seconds or 3, function() t:Destroy() end)
	end

	function window:Destroy()
		drag, dragInput = nil, nil
		for _, c in connections do c:Disconnect() end
		table.clear(connections)
		gui:Destroy()
	end

	return window
end

return Library
