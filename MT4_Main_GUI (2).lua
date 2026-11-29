-- MT4 UI: v = pill, - = bar, X = close, drag the curve on the corner to resize
-- Every call of MT4Instance builds a fully independent copy of the GUI (own window, own sub-GUIs, own state).
local ENV = (getgenv and getgenv()) or _G
local launch
local function MT4Instance(id)
local SUFFIX = (id > 1) and ("_" .. id) or ""
local function notify(text)
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", { Title = "MT4", Text = text, Duration = 8 })
	end)
end
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Stats = game:GetService("Stats")
local MarketplaceService = game:GetService("MarketplaceService")
local player = Players.LocalPlayer
local THEME = {
	Background = Color3.fromRGB(14, 14, 24),
	Panel = Color3.fromRGB(28, 29, 46),
	Dark = Color3.fromRGB(40, 40, 62),
	Accent = Color3.fromRGB(124, 77, 255),
	Border = Color3.fromRGB(175, 145, 255),
	Text = Color3.fromRGB(235, 235, 245),
	Red = Color3.fromRGB(196, 54, 66),
}
local HEADER_H = 46
local NORMAL_W = 0.76
local NORMAL_H = 0.82
local MIN_W = 350
local MIN_H = 160
local CENTER = UDim2.fromScale(0.5, 0.55)
local BAR_POS = UDim2.fromScale(0.5, 0.2315)
local GRIP = Color3.fromRGB(150, 150, 170)
local function make(class, props)
	local obj = Instance.new(class)
	local parent = props.Parent
	props.Parent = nil
	for k, v in pairs(props) do
		obj[k] = v
	end
	obj.Parent = parent
	return obj
end
local function round(obj, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = obj
	return c
end
local function stroke(obj, color, thickness, transparency)
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.Parent = obj
	return s
end
local function tween(obj, props, time)
	local t = TweenService:Create(obj, TweenInfo.new(time or 0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	t:Play()
	return t
end
local function isPointer(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
end
local function isSame(startInput, input, moving)
	if startInput.UserInputType == Enum.UserInputType.Touch then
		return input == startInput
	end
	return input.UserInputType == (moving and Enum.UserInputType.MouseMovement or Enum.UserInputType.MouseButton1)
end
local Library = {}
Library.__index = Library
function Library:_track(conn)
	table.insert(self._conns, conn)
	return conn
end
function Library:_drag(handle, begin, move, finish)
	local root = self._root
	local mine, start
	local function stop()
		local was = mine
		mine = nil
		root._active = nil
		if was and finish then finish() end
	end
	self:_track(handle.InputBegan:Connect(function(input)
		if not isPointer(input) then return end
		local a = root._active
		if a and a.UserInputState ~= Enum.UserInputState.End then return end
		if begin(input) ~= false then
			mine, start, root._active = input, input.Position, input
		end
	end))
	self:_track(UserInputService.InputChanged:Connect(function(input)
		if not mine then return end
		if mine.UserInputState == Enum.UserInputState.End then return stop() end
		if isSame(mine, input, true) then move(input, start) end
	end))
	self:_track(UserInputService.InputEnded:Connect(function(input)
		if mine and isSame(mine, input, false) then stop() end
	end))
end
function Library:_draggable(handle, target, onStart)
	local origin
	self:_drag(handle, function()
		if onStart then onStart() end
		origin = target.Position
	end, function(input, start)
		local d = input.Position - start
		target.Position = UDim2.new(origin.X.Scale, origin.X.Offset + d.X, origin.Y.Scale, origin.Y.Offset + d.Y)
	end)
end
function Library:CreateWindow(config)
	config = config or {}
	local title = config.Title or "MT4"
	local self = setmetatable({}, Library)
	self._conns = {}
	self._root = self
	self._order = 0
	local gui = make("ScreenGui", {
		Name = "MT4Library" .. SUFFIX,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 100,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})
	self.Gui = gui
	local collapsed = false
	local winSize = UDim2.new(NORMAL_W, 0, NORMAL_H, 0)
	local posTween, sizeTween
	local main = make("Frame", {
		Name = "Main",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = CENTER,
		Size = winSize,
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local face = make("Frame", {
		Name = "Face",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = THEME.Background,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = main,
	})
	-- Keep a reference so the corner radius can change when minimized.
	local faceCorner = round(face, 14)
	self._strokes = { stroke(face, THEME.Border, 1.5, 0.45) }

	-- Wire of the Christmas lights just inside the border (the round bulbs were removed)
	local lightsLayer = make("Frame", {
		Name = "ChristmasLights",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Active = false,
		ZIndex = 10,
		Parent = face,
	})
	local WIRE = Color3.fromRGB(15, 15, 15)
	local INSET = 4
	local wires = {}
	for i = 1, 4 do
		wires[i] = make("Frame", { BackgroundColor3 = WIRE, BorderSizePixel = 0, ZIndex = 10, Parent = lightsLayer })
	end
	local function layoutLights()
		local W, H = lightsLayer.AbsoluteSize.X, lightsLayer.AbsoluteSize.Y
		local show = W >= 120 and H >= 90
		lightsLayer.Visible = show
		if not show then return end
		wires[1].Position, wires[1].Size = UDim2.fromOffset(INSET + 8, INSET), UDim2.fromOffset(W - 2 * (INSET + 8), 2)
		wires[2].Position, wires[2].Size = UDim2.fromOffset(INSET + 8, H - INSET - 2), UDim2.fromOffset(W - 2 * (INSET + 8), 2)
		wires[3].Position, wires[3].Size = UDim2.fromOffset(INSET, INSET + 8), UDim2.fromOffset(2, H - 2 * (INSET + 8))
		wires[4].Position, wires[4].Size = UDim2.fromOffset(W - INSET - 2, INSET + 8), UDim2.fromOffset(2, H - 2 * (INSET + 8))
	end
	self:_track(lightsLayer:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutLights))
	layoutLights()

	-- Santa in his sleigh, pulled by nine connected reindeer, flies around the window border and loops forever
	local santaLayer = make("Frame", {
		Name = "SantaBorder",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Active = false,
		ZIndex = 20,
		Parent = main,
	})
	local function shape(parent, x, y, w, h, color, radius, rot)
		local f = make("Frame", {
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, h),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Rotation = rot or 0,
			ZIndex = 22,
			Parent = parent,
		})
		if radius then round(f, radius) end
		return f
	end
	local BROWN, DARK, ANTLER = Color3.fromRGB(150, 92, 48), Color3.fromRGB(95, 55, 28), Color3.fromRGB(215, 175, 110)
	local RED, GOLD, WHITE = Color3.fromRGB(200, 30, 40), Color3.fromRGB(255, 200, 40), Color3.fromRGB(250, 245, 240)
	-- Rudolph-style reindeer, facing right (the direction of travel)
	local function makeReindeer(parent)
		local r = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(34, 24),
			BackgroundTransparency = 1,
			ZIndex = 22,
			Parent = parent,
		})
		shape(r, 7, 17, 4, 7, DARK, 2)   -- back leg
		shape(r, 18, 17, 4, 7, DARK, 2)  -- front leg
		shape(r, 3, 8, 24, 13, BROWN, 6) -- body
		shape(r, 20, 3, 11, 11, BROWN, 5) -- head
		shape(r, 28, 6, 6, 6, Color3.fromRGB(255, 40, 40), 3) -- red nose
		shape(r, 22, 0, 2, 6, ANTLER, 1, -15) -- antlers
		shape(r, 26, 0, 2, 6, ANTLER, 1, 15)
		return r
	end
	-- Red sleigh with gold runner and Santa riding in it
	local function makeSleigh(parent)
		local s = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(42, 30),
			BackgroundTransparency = 1,
			ZIndex = 22,
			Parent = parent,
		})
		shape(s, 12, 11, 14, 10, RED, 4)      -- Santa's coat
		shape(s, 13, 4, 12, 9, WHITE, 4)      -- face and beard
		shape(s, 12, 0, 13, 6, RED, 3)        -- hat
		shape(s, 22, 0, 4, 4, WHITE, 2)       -- hat pom
		shape(s, 1, 17, 40, 9, RED, 4)        -- sleigh body
		shape(s, 0, 26, 42, 3, GOLD, 2)       -- gold runner
		return s
	end
	local REINDEER = 9
	local STEP, SLEIGH_GAP, SPEED = 30, 38, 140
	local pieces, offsets, ropes = {}, {}, {}
	for i = 1, REINDEER do
		pieces[i] = makeReindeer(santaLayer)
		offsets[i] = (i - 1) * STEP
	end
	pieces[REINDEER + 1] = makeSleigh(santaLayer)
	offsets[REINDEER + 1] = (REINDEER - 1) * STEP + SLEIGH_GAP
	for i = 1, #pieces - 1 do -- harness ropes connecting each piece to the next one
		ropes[i] = make("Frame", {
			Name = "SantaRope" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(STEP, 2),
			BackgroundColor3 = Color3.fromRGB(120, 75, 40),
			BorderSizePixel = 0,
			ZIndex = 21,
			Parent = santaLayer,
		})
	end
	self:_track(RunService.RenderStepped:Connect(function()
		local W, H = santaLayer.AbsoluteSize.X, santaLayer.AbsoluteSize.Y
		if W < 60 or H < 30 then return end
		local P = 2 * (W + H)
		local head = (os.clock() * SPEED) % P
		local pts = {}
		for i, piece in ipairs(pieces) do
			local s = (head - offsets[i]) % P
			local x, y, rot
			if s < W then -- top edge, flying right
				x, y, rot = s, 0, 0
			elseif s < W + H then -- right edge, flying down
				x, y, rot = W, s - W, 90
			elseif s < 2 * W + H then -- bottom edge, flying left
				x, y, rot = W - (s - W - H), H, 180
			else -- left edge, flying up
				x, y, rot = 0, H - (s - 2 * W - H), 270
			end
			piece.Position = UDim2.fromOffset(x, y)
			piece.Rotation = rot
			pts[i] = Vector2.new(x, y)
		end
		for i, rope in ipairs(ropes) do
			local a, b = pts[i], pts[i + 1]
			local d = b - a
			local len = d.Magnitude
			if len > STEP * 2.2 then
				rope.Visible = false -- the two pieces are on opposite sides of the loop's seam
			else
				rope.Visible = true
				rope.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
				rope.Size = UDim2.fromOffset(len, 2)
				rope.Rotation = math.deg(math.atan2(d.Y, d.X))
			end
		end
	end))
	local header = make("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, HEADER_H),
		BackgroundTransparency = 1,
		Active = true,
		Parent = face,
	})
	local logo = make("TextLabel", {
		Text = "M  T  4",
		Font = Enum.Font.GothamBlack,
		TextSize = 22,
		TextColor3 = Color3.new(1, 1, 1),
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 16, 0, 0),
		Size = UDim2.new(0, 90, 1, 0),
		Parent = header,
	})
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 30
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 0)),
		ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 140, 0)),
		ColorSequenceKeypoint.new(0.34, Color3.fromRGB(255, 255, 0)),
		ColorSequenceKeypoint.new(0.51, Color3.fromRGB(0, 255, 0)),
		ColorSequenceKeypoint.new(0.68, Color3.fromRGB(0, 180, 255)),
		ColorSequenceKeypoint.new(0.84, Color3.fromRGB(100, 0, 255)),
		ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 200)),
	})
	gradient.Parent = logo
	self._logo = logo
	self._logoGradient = gradient
	self._logoSeq = gradient.Color

	-- Animated diagonal rainbow
	local rainbowConnection
	rainbowConnection = RunService.RenderStepped:Connect(function()
		if not logo or not logo.Parent then
			rainbowConnection:Disconnect()
			return
		end
		gradient.Offset = Vector2.new(
			math.sin(os.clock() * 1.5) * 0.5,
			math.sin(os.clock() * 1.5) * 0.5
		)
	end)
	self:_track(rainbowConnection)

	local statsLabel = make("TextLabel", {
		Text = "-- FPS | -- ms",
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextColor3 = THEME.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 112, 0, 0),
		Size = UDim2.new(0, 108, 1, 0),
		Parent = header,
	})
	-- Game name sits right beside the FPS | ms readout. When it is too long it ends with "...", and clicking it shows the full name.
	local fullGameName = game.Name
	local gameLabel = make("TextButton", {
		Text = game.Name,
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextColor3 = THEME.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 220, 0, 0),
		Size = UDim2.new(1, -220 - 304, 1, 0),
		Parent = header,
	})
	gameLabel.Activated:Connect(function()
		notify(fullGameName)
	end)
	-- Responsive header: as the window gets smaller the game name and the FPS | ms readout shrink to "...",
	-- and when it is very small only the music buttons and the volume slider are left.
	local statsText = "-- FPS | -- ms"
	local updateLayout
	updateLayout = function()
		local avail = header.AbsoluteSize.X - 112 - 304
		local STATS_W, DOTS_W = 108, 24
		local function stats(visible, text, width)
			statsLabel.Visible = visible
			if visible then
				statsLabel.Text = text
				statsLabel.Size = UDim2.new(0, width, 1, 0)
			end
		end
		local function name(visible, text, x, width)
			gameLabel.Visible = visible
			if visible then
				gameLabel.Text = text
				gameLabel.Position = UDim2.new(0, x, 0, 0)
				gameLabel.Size = UDim2.new(0, width, 1, 0)
			end
		end
		if avail >= STATS_W + 60 then
			stats(true, statsText, STATS_W)
			name(true, fullGameName, 112 + STATS_W, avail - STATS_W)
		elseif avail >= STATS_W + DOTS_W then
			stats(true, statsText, STATS_W)
			name(true, "...", 112 + STATS_W, DOTS_W)
		elseif avail >= DOTS_W * 2 then
			stats(true, "...", DOTS_W)
			name(true, "...", 112 + DOTS_W, DOTS_W)
		else
			stats(false)
			name(false)
		end
	end
	self:_track(header:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() updateLayout() end))
	updateLayout()
	-- Music buttons beside the game name: play, stop, download link
	local function musicButton(name, glyph, xFromRight)
		local b = make("TextButton", {
			Name = name,
			Text = glyph,
			Font = Enum.Font.GothamBold,
			TextSize = 14,
			TextColor3 = THEME.Text,
			AutoButtonColor = true,
			BackgroundColor3 = THEME.Dark,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, xFromRight, 0.5, 0),
			Size = UDim2.fromOffset(24, 24),
			Parent = header,
		})
		round(b, 6)
		return b
	end
	self._musicDownload = musicButton("MusicDownload", utf8.char(0x2193), -164)
	self._musicPlay = musicButton("MusicPlay", utf8.char(0x25B6), -136)
	self._musicStop = musicButton("MusicStop", utf8.char(0x25A0), -108)
	-- Music volume slider (0% - 300%) beside the download button
	local volLabel = make("TextLabel", {
		Name = "MusicVolumeLabel",
		Text = "100%",
		Font = Enum.Font.GothamMedium,
		TextSize = 11,
		TextColor3 = THEME.Text,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -262, 0.5, 0),
		Size = UDim2.fromOffset(34, 24),
		Parent = header,
	})
	local volHit = make("TextButton", {
		Name = "MusicVolume",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -194, 0.5, 0),
		Size = UDim2.fromOffset(64, 24),
		Parent = header,
	})
	local volBar = make("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(1, 0, 0, 6),
		BackgroundColor3 = THEME.Dark,
		BorderSizePixel = 0,
		Parent = volHit,
	})
	round(volBar, 3)
	local volFill = make("Frame", {
		Size = UDim2.new(1 / 3, 0, 1, 0),
		BackgroundColor3 = THEME.Accent,
		BorderSizePixel = 0,
		Parent = volBar,
	})
	round(volFill, 3)
	local volKnob = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1 / 3, 0, 0.5, 0),
		Size = UDim2.fromOffset(12, 12),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = volHit,
	})
	round(volKnob, 6)
	self._musicVolume = 1
	local function setVolumeFrac(frac)
		local v = math.floor(math.clamp(frac, 0, 1) * 60 + 0.5) / 20 -- 5% steps, 0 to 3
		self._musicVolume = v
		volFill.Size = UDim2.new(v / 3, 0, 1, 0)
		volKnob.Position = UDim2.new(v / 3, 0, 0.5, 0)
		volLabel.Text = math.floor(v * 100 + 0.5) .. "%"
		if self._onMusicVolume then self._onMusicVolume(v) end
	end
	local function volFromX(input)
		setVolumeFrac((input.Position.X - volHit.AbsolutePosition.X) / math.max(volHit.AbsoluteSize.X, 1))
	end
	self:_drag(volHit, volFromX, volFromX)
	task.spawn(function()
		local ok, info = pcall(function()
			return MarketplaceService:GetProductInfo(game.PlaceId)
		end)
		if ok and info and info.Name then
			fullGameName = info.Name
			gameLabel.Text = info.Name
			if updateLayout then updateLayout() end
		end
	end)
	local frames, last = 0, os.clock()
	self:_track(RunService.RenderStepped:Connect(function()
		frames += 1
		local now = os.clock()
		if now - last >= 0.5 then
			local fps = math.floor(frames / (now - last) + 0.5)
			local ping = 0
			pcall(function()
				ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue())
			end)
			statsText = fps .. " FPS | " .. ping .. " ms"
			updateLayout()
			frames, last = 0, now
		end
	end))
	local controls = make("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 0),
		Size = UDim2.new(0, 96, 1, 0),
		BackgroundTransparency = 1,
		Parent = header,
	})
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 2)
	list.Parent = controls
	local function headerButton(order, text)
		return make("TextButton", {
			LayoutOrder = order,
			Text = text,
			Font = Enum.Font.GothamBold,
			TextSize = 16,
			TextColor3 = THEME.Text,
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Size = UDim2.fromOffset(30, 30),
			Parent = controls,
		})
	end
	local vBtn = headerButton(1, "v")
	local minusBtn = headerButton(2, "-")
	local closeBtn = headerButton(3, "X")
	local body = make("Frame", {
		Name = "Body",
		Position = UDim2.new(0, 0, 0, HEADER_H),
		Size = UDim2.new(1, 0, 1, -HEADER_H),
		BackgroundTransparency = 1,
		Parent = face,
	})
	local profile = make("Frame", {
		Name = "Profile",
		Size = UDim2.new(0, 140, 1, 0),
		BackgroundTransparency = 1,
		Parent = body,
	})
	local avatar = make("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(64, 64),
		BackgroundColor3 = THEME.Panel,
		Parent = profile,
	})
	round(avatar, 32)
	stroke(avatar, THEME.Accent, 2)
	make("TextLabel", {
		Text = config.Username or player.Name,
		Font = Enum.Font.GothamMedium,
		TextSize = 14,
		TextColor3 = THEME.Text,
		TextTruncate = Enum.TextTruncate.AtEnd,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 6, 0, 80),
		Size = UDim2.new(1, -12, 0, 20),
		Parent = profile,
	})
	task.spawn(function()
		local ok, img = pcall(function()
			return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
		end)
		if ok then avatar.Image = img end
	end)

	-- Tab list (left side, scrolls when there are many tabs)
	local tabList = make("ScrollingFrame", {
		Name = "Tabs",
		Position = UDim2.new(0, 10, 0, 108),
		Size = UDim2.new(1, -20, 1, -116),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = profile,
	})
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabList
	-- Main tab (left side)
	local mainTab = make("TextButton", {
		Name = "MainTab",
		Text = "Main",
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = Color3.new(1, 1, 1),
		BackgroundColor3 = THEME.Accent,
		AutoButtonColor = false,
		LayoutOrder = 0,
		Size = UDim2.new(1, 0, 0, 34),
		Parent = tabList,
	})
	round(mainTab, 8)

	local scroll = make("ScrollingFrame", {
		Name = "Elements",
		Position = UDim2.new(0, 148, 0, 4),
		Size = UDim2.new(1, -156, 1, -12),
		BackgroundColor3 = Color3.fromRGB(20, 21, 34),
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = THEME.Accent,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = body,
	})
	round(scroll, 10)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
	pad.Parent = scroll
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll
	self._scroll = scroll
	self._pages = { Main = scroll }
	self._tabBtns = { Main = mainTab }
	self._tabCount = 0
	self._tabList = tabList
	self._select = function(name)
		if not self._pages[name] then return end
		for n, p in pairs(self._pages) do
			p.Visible = (n == name)
			self._tabBtns[n].BackgroundColor3 = (n == name) and THEME.Accent or THEME.Panel
		end
	end
	mainTab.Activated:Connect(function() self._select("Main") end)
	local grip = make("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.fromOffset(40, 40),
		ZIndex = 5,
		Parent = main,
	})
	local clip = make("Frame", {
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Position = UDim2.fromOffset(6, 6),
		Size = UDim2.fromOffset(22, 22),
		Parent = grip,
	})
	local ring = make("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(-17, -17),
		Size = UDim2.fromOffset(34, 34),
		Parent = clip,
	})
	round(ring, 17)
	stroke(ring, GRIP, 4)
	for _, p in ipairs({ UDim2.fromOffset(25, 6), UDim2.fromOffset(6, 25) }) do
		round(make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = p,
			Size = UDim2.fromOffset(4, 4),
			BackgroundColor3 = GRIP,
			BorderSizePixel = 0,
			Parent = grip,
		}), 2)
	end
	local pill = make("Frame", {
		Name = "Pill",
		Visible = false,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 16),
		Size = UDim2.fromOffset(140, 34),
		BackgroundColor3 = THEME.Background,
		Parent = gui,
	})
	round(pill, 17)
	table.insert(self._strokes, stroke(pill, THEME.Border, 1.5, 0.45))
	local dragHandle = make("Frame", {
		Name = "DragHandle",
		Active = true,
		Position = UDim2.new(0, 6, 0.5, -13),
		Size = UDim2.fromOffset(30, 26),
		BackgroundColor3 = Color3.fromRGB(24, 24, 38),
		Parent = pill,
	})
	round(dragHandle, 13)
	local dragIcon = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(8, 14),
		BackgroundTransparency = 1,
		Parent = dragHandle,
	})
	stroke(dragIcon, THEME.Text, 1.5)
	local restoreBtn = make("TextButton", {
		Text = title,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = THEME.Text,
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Position = UDim2.new(0, 40, 0, 0),
		Size = UDim2.new(1, -46, 1, 0),
		Parent = pill,
	})
	local overlay = make("TextButton", {
		Visible = false,
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		ZIndex = 50,
		Parent = gui,
	})
	local dialog = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(380, 170),
		BackgroundColor3 = Color3.fromRGB(24, 24, 38),
		Parent = overlay,
	})
	round(dialog, 14)
	table.insert(self._strokes, stroke(dialog, THEME.Border, 1.5, 0.45))
	make("TextLabel", {
		Text = "Are you sure you want to close out of the script?",
		Font = Enum.Font.GothamMedium,
		TextSize = 17,
		TextWrapped = true,
		TextColor3 = THEME.Text,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 20, 0, 14),
		Size = UDim2.new(1, -40, 0, 70),
		Parent = dialog,
	})
	local yesBtn = make("TextButton", {
		Text = "Yes",
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = Color3.new(1, 1, 1),
		BackgroundColor3 = THEME.Red,
		AutoButtonColor = true,
		Position = UDim2.new(0, 20, 1, -64),
		Size = UDim2.new(0.5, -26, 0, 44),
		Parent = dialog,
	})
	round(yesBtn, 10)
	local noBtn = make("TextButton", {
		Text = "No",
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = Color3.new(1, 1, 1),
		BackgroundColor3 = Color3.fromRGB(46, 46, 70),
		AutoButtonColor = true,
		Position = UDim2.new(0.5, 6, 1, -64),
		Size = UDim2.new(0.5, -26, 0, 44),
		Parent = dialog,
	})
	round(noBtn, 10)
	local function fit(pos, size)
		local s = gui.AbsoluteSize
		local w = size.X.Scale * s.X + size.X.Offset
		local h = size.Y.Scale * s.Y + size.Y.Offset
		local x = math.clamp(pos.X.Scale * s.X + pos.X.Offset, w / 2, math.max(w / 2, s.X - w / 2))
		local y = math.clamp(pos.Y.Scale * s.Y + pos.Y.Offset, h / 2, math.max(h / 2, s.Y - h / 2))
		return UDim2.fromOffset(x, y)
	end
	local function refresh(pos)
		local size = collapsed and UDim2.new(winSize.X.Scale, winSize.X.Offset, 0, HEADER_H) or winSize

		-- Switch between normal corners and fully rounded pill ends.
		faceCorner.CornerRadius = UDim.new(0, collapsed and HEADER_H / 2 or 14)

		if posTween then posTween:Cancel() end
		posTween = tween(main, { Position = fit(pos, size) }, 0.3)
		sizeTween = tween(main, { Size = size }, 0.3)
		body.Visible = not collapsed
		grip.Visible = not collapsed
		minusBtn.Text = collapsed and "+" or "-"
	end
	minusBtn.Activated:Connect(function()
		collapsed = not collapsed
		refresh(collapsed and BAR_POS or CENTER)
	end)
	vBtn.Activated:Connect(function()
		main.Visible = false
		pill.Visible = true
	end)
	restoreBtn.Activated:Connect(function()
		pill.Visible = false
		collapsed = false
		main.Visible = true
		refresh(CENTER)
	end)
	closeBtn.Activated:Connect(function()
		overlay.Visible = true
	end)
	noBtn.Activated:Connect(function()
		overlay.Visible = false
	end)
	yesBtn.Activated:Connect(function()
		self:Destroy()
	end)
	self:_draggable(header, main, function()
		if posTween then posTween:Cancel() end
	end)
	self:_draggable(dragHandle, pill)
	local rs, ra, rp
	self:_drag(grip, function()
		if posTween then posTween:Cancel() end
		if sizeTween then sizeTween:Cancel() end
		rs, ra, rp = main.AbsoluteSize, main.AbsolutePosition, main.Position
	end, function(input, start)
		local d, s = input.Position - start, gui.AbsoluteSize
		local w = math.clamp(rs.X + d.X, MIN_W, math.max(MIN_W, rs.X, s.X - ra.X))
		local h = math.clamp(rs.Y + d.Y, MIN_H, math.max(MIN_H, rs.Y, s.Y - ra.Y))
		winSize = UDim2.fromOffset(w, h)
		main.Size = winSize
		main.Position = UDim2.new(rp.X.Scale, rp.X.Offset + (w - rs.X) / 2, rp.Y.Scale, rp.Y.Offset + (h - rs.Y) / 2)
	end)
	self._getLayout = function()
		return main.Position, winSize, collapsed
	end
	self._setLayout = function(pos, size)
		winSize = size
		collapsed = false
		body.Visible = true
		grip.Visible = true
		minusBtn.Text = "-"
		faceCorner.CornerRadius = UDim.new(0, 14)
		main.Size = size
		main.Position = (gui.AbsoluteSize.X > 0) and fit(pos, size) or pos
	end
	return self
end
function Library:AddTab(name)
	local root = self._root
	root._tabCount += 1
	local page = make("ScrollingFrame", {
		Name = name,
		Visible = false,
		Position = UDim2.new(0, 148, 0, 4),
		Size = UDim2.new(1, -156, 1, -12),
		BackgroundColor3 = Color3.fromRGB(20, 21, 34),
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = THEME.Accent,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = root._scroll.Parent,
	})
	round(page, 10)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
	pad.Parent = page
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = page
	local btn = make("TextButton", {
		Name = name .. "Tab",
		Text = name,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = Color3.new(1, 1, 1),
		BackgroundColor3 = THEME.Panel,
		AutoButtonColor = false,
		LayoutOrder = root._tabCount,
		Size = UDim2.new(1, 0, 0, 34),
		Parent = root._tabList,
	})
	round(btn, 8)
	root._pages[name] = page
	root._tabBtns[name] = btn
	btn.Activated:Connect(function() root._select(name) end)
	-- A tab shares the window's connections and finger lock, but has its own page and row order.
	return setmetatable({ _scroll = page, _order = 0, _root = root }, {
		__index = function(_, k)
			local v = Library[k]
			if v ~= nil then return v end
			return root[k]
		end,
	})
end
function Library:Destroy()
	for _, c in ipairs(self._conns) do
		c:Disconnect()
	end
	self.Gui:Destroy()
end
function Library:_row(height, class)
	self._order += 1
	local row = make(class or "Frame", {
		LayoutOrder = self._order,
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = THEME.Panel,
		BorderSizePixel = 0,
		Parent = self._scroll,
	})
	if row:IsA("TextButton") then
		row.AutoButtonColor = false
		row.Text = ""
	end
	round(row, 8)
	return row
end
function Library:AddLabel(text, color, height)
	local row = self:_row(height or 36)
	local label = make("TextLabel", {
		Text = text,
		Font = Enum.Font.GothamMedium,
		TextSize = 15,
		TextColor3 = color or THEME.Text,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 0),
		Size = UDim2.new(1, -28, 1, 0),
		Parent = row,
	})
	return { SetText = function(_, t) label.Text = t end }
end
function Library:AddButton(text, callback)
	local row = self:_row(44, "TextButton")
	row.Text = text
	row.Font = Enum.Font.GothamMedium
	row.TextSize = 16
	row.TextColor3 = THEME.Text
	row.Activated:Connect(function()
		row.BackgroundColor3 = THEME.Dark
		tween(row, { BackgroundColor3 = THEME.Panel }, 0.25)
		if callback then task.spawn(callback) end
	end)
	return row
end
function Library:AddToggle(text, default, callback)
	local row = self:_row(44)
	make("TextLabel", {
		Text = text,
		Font = Enum.Font.GothamMedium,
		TextSize = 16,
		TextColor3 = THEME.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 0),
		Size = UDim2.new(1, -80, 1, 0),
		Parent = row,
	})
	local track = make("TextButton", {
		Text = "",
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(46, 24),
		BackgroundColor3 = THEME.Dark,
		Parent = row,
	})
	round(track, 12)
	local knob = make("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(18, 18),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = track,
	})
	round(knob, 9)
	local state = default and true or false
	local function set(v, silent)
		state = v
		tween(knob, { Position = v and UDim2.new(1, -21, 0.5, 0) or UDim2.new(0, 3, 0.5, 0) }, 0.15)
		tween(track, { BackgroundColor3 = v and THEME.Accent or THEME.Dark }, 0.15)
		if not silent and callback then task.spawn(callback, v) end
	end
	set(state, true)
	track.Activated:Connect(function() set(not state) end)
	return {
		Set = function(_, v, silent) set(v and true or false, silent) end,
		Get = function() return state end,
	}
end
function Library:AddSlider(text, min, max, default, callback)
	local row = self:_row(60)
	make("TextLabel", {
		Text = text,
		Font = Enum.Font.GothamMedium,
		TextSize = 16,
		TextColor3 = THEME.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 4),
		Size = UDim2.new(1, -90, 0, 24),
		Parent = row,
	})
	local valueLabel = make("TextLabel", {
		Font = Enum.Font.GothamMedium,
		TextSize = 15,
		TextColor3 = THEME.Text,
		TextXAlignment = Enum.TextXAlignment.Right,
		BackgroundTransparency = 1,
		Position = UDim2.new(1, -74, 0, 4),
		Size = UDim2.new(0, 60, 0, 24),
		Parent = row,
	})
	local hit = make("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 30),
		Size = UDim2.new(1, -28, 0, 24),
		Parent = row,
	})
	local bar = make("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(1, 0, 0, 6),
		BackgroundColor3 = THEME.Dark,
		Parent = hit,
	})
	round(bar, 3)
	local fill = make("Frame", {
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = THEME.Accent,
		Parent = bar,
	})
	round(fill, 3)
	local value = default or min
	local function setRel(rel, silent)
		rel = math.clamp(rel, 0, 1)
		value = math.floor(min + (max - min) * rel + 0.5)
		fill.Size = UDim2.new((value - min) / (max - min), 0, 1, 0)
		valueLabel.Text = tostring(value)
		if not silent and callback then callback(value) end
	end
	setRel((value - min) / (max - min), true)
	local function fromX(input)
		setRel((input.Position.X - hit.AbsolutePosition.X) / hit.AbsoluteSize.X)
	end
	self:_drag(hit, fromX, fromX)
	return { Get = function() return value end }
end
-- Color slider: the track shows every color, the last stop is Rainbow. callback(name, color) (color is nil for Rainbow)
function Library:AddColorSlider(text, options, default, callback)
	local n = #options
	local row = self:_row(60)
	make("TextLabel", {
		Text = text,
		Font = Enum.Font.GothamMedium,
		TextSize = 16,
		TextColor3 = THEME.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 4),
		Size = UDim2.new(1, -120, 0, 24),
		Parent = row,
	})
	local valueLabel = make("TextLabel", {
		Font = Enum.Font.GothamMedium,
		TextSize = 15,
		TextColor3 = THEME.Text,
		TextXAlignment = Enum.TextXAlignment.Right,
		BackgroundTransparency = 1,
		Position = UDim2.new(1, -104, 0, 4),
		Size = UDim2.new(0, 90, 0, 24),
		Parent = row,
	})
	local hit = make("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 30),
		Size = UDim2.new(1, -28, 0, 24),
		Parent = row,
	})
	local bar = make("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(1, 0, 0, 8),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = hit,
	})
	round(bar, 4)
	-- every color in order, then a rainbow stretch at the end
	local keys = {}
	for i = 1, n - 1 do
		keys[#keys + 1] = ColorSequenceKeypoint.new((i - 1) / (n - 1) * 0.9, options[i][2])
	end
	local rb = { Color3.fromRGB(255, 0, 0), Color3.fromRGB(255, 255, 0), Color3.fromRGB(0, 255, 0), Color3.fromRGB(0, 255, 255), Color3.fromRGB(0, 80, 255), Color3.fromRGB(255, 0, 200) }
	for i, c in ipairs(rb) do
		keys[#keys + 1] = ColorSequenceKeypoint.new(0.9 + (i - 1) / (#rb - 1) * 0.1, c)
	end
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(keys)
	grad.Parent = bar
	local knob = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.new(0, 16, 0, 16),
		Position = UDim2.new(0, 0, 0.5, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = hit,
	})
	round(knob, 8)
	stroke(knob, Color3.new(0, 0, 0), 1.5, 0.3)
	local index = default or n
	local function setIndex(i, silent)
		index = math.clamp(i, 1, n)
		local frac = (index - 1) / (n - 1)
		knob.Position = UDim2.new(frac, 0, 0.5, 0)
		valueLabel.Text = options[index][1]
		if not silent and callback then callback(options[index][1], options[index][2]) end
	end
	setIndex(index, true)
	local function fromX(input)
		local rel = math.clamp((input.Position.X - hit.AbsolutePosition.X) / hit.AbsoluteSize.X, 0, 1)
		setIndex(math.floor(rel * (n - 1) + 0.5) + 1)
	end
	self:_drag(hit, fromX, fromX)
	return { Get = function() return options[index][1] end, Index = function() return index end, Set = function(i) setIndex(i) end }
end
function Library:AddTextBox(placeholder, callback, default)
	local row = self:_row(44)
	local box = make("TextBox", {
		Text = default or "",
		PlaceholderText = placeholder,
		PlaceholderColor3 = Color3.fromRGB(140, 140, 165),
		Font = Enum.Font.GothamMedium,
		TextSize = 16,
		TextColor3 = THEME.Text,
		ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 14, 0, 0),
		Size = UDim2.new(1, -28, 1, 0),
		Parent = row,
	})
	box.FocusLost:Connect(function()
		if callback then task.spawn(callback, box.Text) end
	end)
	return box
end
-- Fires down() while held and up() on release (uses the one-finger lock)
function Library:AddHoldButton(text, down, up)
	local row = self:_row(44, "TextButton")
	row.Text = text
	row.Font = Enum.Font.GothamMedium
	row.TextSize = 16
	row.TextColor3 = THEME.Text
	self:_drag(row, function()
		row.BackgroundColor3 = THEME.Dark
		if down then down() end
	end, function() end, function()
		row.BackgroundColor3 = THEME.Panel
		if up then up() end
	end)
end
local Window
local ok, err = pcall(function()
	Window = Library:CreateWindow({ Title = "MT4" })
end)
if not ok then
	notify("Error: " .. tostring(err):sub(1, 120))
	warn(err)
	return
end
ENV.MT4_ACTIVE_GUI = Window.Gui
-- ====================================================================
-- MT4 HUB FEATURES
-- ====================================================================
local Lighting = game:GetService("Lighting")
local Mouse = player:GetMouse()

local originalPos = nil
local infJumpEnabled, hitboxEnabled = false, false
local hitboxSize = 10

local function getChar()
	local c = player.Character
	return c, c and c:FindFirstChild("HumanoidRootPart"), c and c:FindFirstChildOfClass("Humanoid")
end


-- TP Speed (from your Speed Escape script): moves you by CFrame steps. Speed (studs/second) is whatever the "Speed Boost (Value)" box says (16 if empty).
local TPS = { on = false, speed = 16, conn = nil, walk = nil, jump = nil }
function TPS.stop()
	TPS.on = false
	if TPS.conn then TPS.conn:Disconnect(); TPS.conn = nil end
	local _, _, hum = getChar()
	if hum then
		hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
		hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
		if TPS.walk then hum.WalkSpeed = TPS.walk end -- normal walk speed comes back
	end
end
function TPS.start()
	if TPS.conn then return end
	TPS.on = true
	local _, _, hum0 = getChar()
	if hum0 then hum0.WalkSpeed = 16 end -- normal walk speed is off while TP Speed is on
	TPS.conn = RunService.RenderStepped:Connect(function(dt)
		local char, root, hum = getChar()
		if char and root and hum then
			hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
			hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)

			if hum.MoveDirection.Magnitude > 0 then
				root.AssemblyAngularVelocity = Vector3.zero
				local moveVelocity = hum.MoveDirection * TPS.speed * dt

				local raycastParams = RaycastParams.new()
				raycastParams.FilterDescendantsInstances = {char}
				raycastParams.FilterType = Enum.RaycastFilterType.Exclude

				local raycastResult = workspace:Raycast(root.Position, moveVelocity, raycastParams)
				if raycastResult then
					root.CFrame = CFrame.new(raycastResult.Position - (hum.MoveDirection * 1.5)) * CFrame.fromMatrix(Vector3.zero, root.CFrame.XVector, root.CFrame.YVector, root.CFrame.ZVector)
				else
					root.CFrame = root.CFrame + moveVelocity
				end
			end
		end
	end)
end
local function copy(s)
	if setclipboard then
		setclipboard(s)
		notify("Copied")
	end
end
local function run(url)
	task.spawn(function()
		local good, e = pcall(function() loadstring(game:HttpGet(url))() end)
		if not good then notify("Script error: " .. tostring(e):sub(1, 100)) end
	end)
end

-- Saved configuration: positions of the windows/GUIs + the Settings colors (file: MT4_Config.json)
local Config = { data = { pos = {}, settings = {} }, frames = {}, folder = "MT4_Config", file = "MT4_Config/config.json", rootFile = "MT4_Config.json" }
function Config.load()
	if not (isfile and readfile) then return end
	for _, path in ipairs({ Config.file, Config.rootFile }) do
		local okExists, exists = pcall(isfile, path)
		if okExists and exists then
			local ok, decoded = pcall(function() return game:GetService("HttpService"):JSONDecode(readfile(path)) end)
			if ok and type(decoded) == "table" then
				Config.data = decoded
				Config.data.pos = Config.data.pos or {}
				Config.data.settings = Config.data.settings or {}
				return
			end
		end
	end
end
-- Writes the config to disk. Returns true, or false + the reason.
function Config.write(json)
	if not writefile then return false, "this executor has no writefile" end
	if makefolder and isfolder then
		pcall(function()
			if not isfolder(Config.folder) then makefolder(Config.folder) end
		end)
	end
	local ok1, err1 = pcall(writefile, Config.file, json)
	if ok1 then return true end
	local ok2, err2 = pcall(writefile, Config.rootFile, json)
	if ok2 then return true end
	return false, tostring(err1 or err2)
end
function Config.udim(u) return { u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset } end
function Config.fromTable(a) return UDim2.new(a[1], a[2], a[3], a[4]) end
-- Registers a GUI frame: it moves to its saved position now, and its position is saved by "Save Configuration"
-- A GUI counts as lost when its title strip can't be grabbed anymore (pushed off the side of the screen)
function Config.isOnScreen(frame)
	local cam = workspace.CurrentCamera
	local vs = cam and cam.ViewportSize or Vector2.new(1280, 720)
	if vs.X <= 0 or vs.Y <= 0 then return true end
	local p, sz, ap = frame.Position, frame.Size, frame.AnchorPoint
	local w = sz.X.Scale * vs.X + sz.X.Offset
	local h = sz.Y.Scale * vs.Y + sz.Y.Offset
	local x = p.X.Scale * vs.X + p.X.Offset - ap.X * w
	local y = p.Y.Scale * vs.Y + p.Y.Offset - ap.Y * h
	local grab = 40
	return x + w >= grab and x <= vs.X - grab and y >= -10 and y <= vs.Y - grab
end
-- Puts a GUI in the middle of the screen
function Config.center(frame, step)
	step = (step or 0) * 30
	local cam = workspace.CurrentCamera
	local vs = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local sz, ap = frame.Size, frame.AnchorPoint
	local w = sz.X.Scale * vs.X + sz.X.Offset
	local h = sz.Y.Scale * vs.Y + sz.Y.Offset
	frame.Position = UDim2.new(0.5, (ap.X - 0.5) * w + step, 0.5, (ap.Y - 0.5) * h + step)
end
-- Moves every tracked GUI that is off screen back to the middle. Returns how many were moved.
function Config.recover(all)
	local moved = 0
	for _, frame in pairs(Config.frames) do
		if frame and frame.Parent and (all or not Config.isOnScreen(frame)) then
			pcall(Config.center, frame, moved)
			moved += 1
		end
	end
	return moved
end
function Config.track(key, frame)
	Config.frames[key] = frame
	local saved = Config.data.pos[key]
	if saved then pcall(function() frame.Position = Config.fromTable(saved) end) end
	-- Saved off screen (or never reachable)? Show it in the middle instead
	if not Config.isOnScreen(frame) then
		pcall(Config.center, frame)
		Config.data.pos[key] = nil
	end
end
Config.load()

-- Mini Menu: your integrated menu script (waypoints, fly, noclip, ESP, freecam, spectate, speed/jump, emote). The "Mini Menu" toggle in Main builds it (ON) or tears it down (OFF).
local flyCleanup
local function closeFlyGui()
	if flyCleanup then
		local c = flyCleanup
		flyCleanup = nil
		c()
	end
end

local function openFlyGui()
	if flyCleanup then return end

	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local UserInputService = game:GetService("UserInputService")
	local Player = Players.LocalPlayer
	local PlayerGui = gethui and gethui() or game:GetService("CoreGui")
	local HttpService = game:GetService("HttpService")
	local Camera = workspace.CurrentCamera
	local conns = {}
	local function track(c) table.insert(conns, c); return c end
	local refreshSpectateList

	-- --- MODULE FOR RAW JOYSTICK INPUT ---
	local Controls = nil
	task.spawn(function()
		local playerScripts = Player:FindFirstChild("PlayerScripts")
		local playerModule = playerScripts and playerScripts:FindFirstChild("PlayerModule")
		if playerModule then
			local ok, mod = pcall(require, playerModule)
			if ok and mod and mod.GetControls then
				Controls = mod:GetControls()
			end
		end
	end)

	-- --- SETTINGS & GLOBALS ---
	local isFlying, noclipEnabled = false, false
	local bv, bg
	local espEnabled = false
	local espUpdateInterval = 3
	local waypoints = {}
	local lastPositionBeforeTP = nil
	local GameID = tostring(game.PlaceId)
	local SavePath = "MT4_Waypoints/Game_" .. GameID .. ".json"
	local MM2_PLACE_ID = 142823291
	local isMM2 = (game.PlaceId == MM2_PLACE_ID or game.GameId == 55167)
	local DefaultRed = Color3.fromRGB(200, 50, 50)
	local ActiveGreen = Color3.fromRGB(50, 200, 50)
	local ButtonDefaultColor = Color3.fromRGB(40, 40, 40)
	local RED_COLOR = Color3.fromRGB(255, 0, 0)
	local GREEN_COLOR = Color3.fromRGB(0, 255, 0)
	local BLUE_COLOR = Color3.fromRGB(0, 120, 255)
	local freeCamEnabled = false
	local DEFAULT_FREECAM_SPEED = 50
	local freeCamSpeed = DEFAULT_FREECAM_SPEED
	local selectedSpectatePlayer = nil
	local cameraYaw = 0
	local cameraPitch = 0
	local SENSITIVITY = 0.007

	-- Walk Speed / Jump / TP Speed State
	local tpSpeedEnabled = false
	local targetWalkSpeed = nil
	local tpMultiplier = 16 / 333.33
	local customJumpValue = nil

	-- --- UI SETUP ---
	local oldGui = PlayerGui:FindFirstChild("MT4_Integrated_Menu" .. SUFFIX)
	if oldGui then oldGui:Destroy() end

	local ScreenGui = Instance.new("ScreenGui", PlayerGui)
	ScreenGui.Name = "MT4_Integrated_Menu" .. SUFFIX
	ScreenGui.ResetOnSpawn = false

	-- Main Menu
	local WPMenu = Instance.new("Frame", ScreenGui)
	WPMenu.Size = UDim2.new(0, 200, 0, 280)
	WPMenu.Position = UDim2.new(0.8, 0, 0.4, 0)
	WPMenu.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	WPMenu.Active = true
	WPMenu.Draggable = true
	Config.track("mini_waypoints", WPMenu)
	WPMenu.ClipsDescendants = true
	Instance.new("UICorner", WPMenu)

	local WPHeader = Instance.new("TextLabel", WPMenu)
	WPHeader.Size = UDim2.new(1, 0, 0, 30)
	WPHeader.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	WPHeader.Text = "Mini menu"
	WPHeader.TextColor3 = Color3.new(1, 1, 1)
	WPHeader.Font = Enum.Font.SourceSansBold
	Instance.new("UICorner", WPHeader)

	local MinBtn = Instance.new("TextButton", WPHeader)
	MinBtn.Size = UDim2.new(0, 30, 1, 0)
	MinBtn.Position = UDim2.new(1, -30, 0, 0)
	MinBtn.Text = "-"
	MinBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
	MinBtn.TextColor3 = Color3.new(1, 1, 1)
	Instance.new("UICorner", MinBtn)

	local isMinimized = false
	MinBtn.MouseButton1Click:Connect(function()
		isMinimized = not isMinimized
		WPMenu.Size = isMinimized and UDim2.new(0, 200, 0, 30) or UDim2.new(0, 200, 0, 280)
		MinBtn.Text = isMinimized and "+" or "-"
	end)

	local ButtonScroll = Instance.new("ScrollingFrame", WPMenu)
	ButtonScroll.Size = UDim2.new(1, 0, 0, 150)
	ButtonScroll.Position = UDim2.new(0, 0, 0, 30)
	ButtonScroll.BackgroundTransparency = 1
	ButtonScroll.CanvasSize = UDim2.new(0, 0, 0, 420)
	ButtonScroll.ScrollBarThickness = 6
	local ButtonList = Instance.new("UIListLayout", ButtonScroll)
	ButtonList.Padding = UDim.new(0, 4)
	ButtonList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	ButtonList.SortOrder = Enum.SortOrder.LayoutOrder

	local orderCounter = 0
	local function nextOrder()
		orderCounter += 1
		return orderCounter
	end

	-- Walk Speed & Jump Value TextBoxes at the very top of the GUI list
	local WalkSpeedBox = Instance.new("TextBox", ButtonScroll)
	WalkSpeedBox.LayoutOrder = nextOrder()
	WalkSpeedBox.Size = UDim2.new(0.9, 0, 0, 30)
	WalkSpeedBox.BackgroundColor3 = ButtonDefaultColor
	WalkSpeedBox.Text = ""
	WalkSpeedBox.PlaceholderText = "Walk speed"
	WalkSpeedBox.PlaceholderColor3 = Color3.fromRGB(170, 170, 170)
	WalkSpeedBox.TextColor3 = Color3.new(1, 1, 1)
	WalkSpeedBox.ClearTextOnFocus = false

	local JumpBox = Instance.new("TextBox", ButtonScroll)
	JumpBox.LayoutOrder = nextOrder()
	JumpBox.Size = UDim2.new(0.9, 0, 0, 30)
	JumpBox.BackgroundColor3 = ButtonDefaultColor
	JumpBox.Text = ""
	JumpBox.PlaceholderText = "Jump value"
	JumpBox.PlaceholderColor3 = Color3.fromRGB(170, 170, 170)
	JumpBox.TextColor3 = Color3.new(1, 1, 1)
	JumpBox.ClearTextOnFocus = false

	local FreeCamSpeedBox = Instance.new("TextBox", ButtonScroll)
	FreeCamSpeedBox.LayoutOrder = nextOrder()
	FreeCamSpeedBox.Size = UDim2.new(0.9, 0, 0, 30)
	FreeCamSpeedBox.BackgroundColor3 = ButtonDefaultColor
	FreeCamSpeedBox.Text = ""
	FreeCamSpeedBox.PlaceholderText = "FreeCam speed (50)"
	FreeCamSpeedBox.PlaceholderColor3 = Color3.fromRGB(170, 170, 170)
	FreeCamSpeedBox.TextColor3 = Color3.new(1, 1, 1)
	FreeCamSpeedBox.ClearTextOnFocus = false

	local btnTPSpeed = Instance.new("TextButton", ButtonScroll)
	btnTPSpeed.LayoutOrder = nextOrder()
	btnTPSpeed.Size = UDim2.new(0.9, 0, 0, 30)
	btnTPSpeed.BackgroundColor3 = ButtonDefaultColor
	btnTPSpeed.Text = "TP speed: OFF"
	btnTPSpeed.TextColor3 = Color3.new(1, 1, 1)

	local WPMark = Instance.new("TextButton", ButtonScroll)
	WPMark.LayoutOrder = nextOrder()
	WPMark.Size = UDim2.new(0.9, 0, 0, 30)
	WPMark.BackgroundColor3 = ButtonDefaultColor
	WPMark.Text = "Mark waypoint"
	WPMark.TextColor3 = Color3.new(1, 1, 1)

	local WPSave = Instance.new("TextButton", ButtonScroll)
	WPSave.LayoutOrder = nextOrder()
	WPSave.Size = UDim2.new(0.9, 0, 0, 30)
	WPSave.BackgroundColor3 = ButtonDefaultColor
	WPSave.Text = "Save Configuration"
	WPSave.TextColor3 = Color3.new(1, 1, 1)

	local WPBack = Instance.new("TextButton", ButtonScroll)
	WPBack.LayoutOrder = nextOrder()
	WPBack.Size = UDim2.new(0.9, 0, 0, 30)
	WPBack.BackgroundColor3 = ButtonDefaultColor
	WPBack.Text = "Teleport back"
	WPBack.TextColor3 = Color3.new(1, 1, 1)

	local FlyToggleBtn = Instance.new("TextButton", ButtonScroll)
	FlyToggleBtn.LayoutOrder = nextOrder()
	FlyToggleBtn.Size = UDim2.new(0.9, 0, 0, 30)
	FlyToggleBtn.BackgroundColor3 = ButtonDefaultColor
	FlyToggleBtn.Text = "FLY GUI"
	FlyToggleBtn.TextColor3 = Color3.new(1, 1, 1)

	local FreeCamBtn = Instance.new("TextButton", ButtonScroll)
	FreeCamBtn.LayoutOrder = nextOrder()
	FreeCamBtn.Size = UDim2.new(0.9, 0, 0, 30)
	FreeCamBtn.BackgroundColor3 = ButtonDefaultColor
	FreeCamBtn.Text = "FreeCam: OFF"
	FreeCamBtn.TextColor3 = Color3.new(1, 1, 1)

	local TpCamBtn = Instance.new("TextButton", ButtonScroll)
	TpCamBtn.LayoutOrder = nextOrder()
	TpCamBtn.Size = UDim2.new(0.9, 0, 0, 30)
	TpCamBtn.BackgroundColor3 = ButtonDefaultColor
	TpCamBtn.Text = "TP to Cam"
	TpCamBtn.TextColor3 = Color3.new(1, 1, 1)

	local EspBtn = Instance.new("TextButton", ButtonScroll)
	EspBtn.LayoutOrder = nextOrder()
	EspBtn.Size = UDim2.new(0.9, 0, 0, 30)
	EspBtn.BackgroundColor3 = ButtonDefaultColor
	EspBtn.Text = "ESP: OFF"
	EspBtn.TextColor3 = Color3.new(1, 1, 1)

	local EmoteBtn = Instance.new("TextButton", ButtonScroll)
	EmoteBtn.LayoutOrder = nextOrder()
	EmoteBtn.Size = UDim2.new(0.9, 0, 0, 30)
	EmoteBtn.BackgroundColor3 = ButtonDefaultColor
	EmoteBtn.Text = "EMOTE"
	EmoteBtn.TextColor3 = Color3.new(1, 1, 1)

	local WPScroll = Instance.new("ScrollingFrame", WPMenu)
	WPScroll.Size = UDim2.new(0.9, 0, 0, 90)
	WPScroll.Position = UDim2.new(0.05, 0, 0, 185)
	WPScroll.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
	WPScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	WPScroll.ScrollBarThickness = 6
	WPScroll.ScrollingEnabled = true
	local WPList = Instance.new("UIListLayout", WPScroll)
	WPList.Padding = UDim.new(0, 4)

	-- --- NEW FLY GUI ---
	local FlyGui = Instance.new("Frame", ScreenGui)
	FlyGui.Size = UDim2.new(0, 140, 0, 200)
	FlyGui.Position = UDim2.new(0.1, 0, 0.4, 0)
	FlyGui.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	FlyGui.Active = true
	FlyGui.Draggable = true
	Config.track("mini_fly", FlyGui)
	FlyGui.ClipsDescendants = true
	FlyGui.Visible = false
	Instance.new("UICorner", FlyGui)

	local FlyHeader = Instance.new("Frame", FlyGui)
	FlyHeader.Size = UDim2.new(1, 0, 0, 30)
	FlyHeader.BackgroundTransparency = 1
	local FlyTitle = Instance.new("TextLabel", FlyHeader)
	FlyTitle.Size = UDim2.new(1, -30, 1, 0)
	FlyTitle.Text = "FLY GUI"
	FlyTitle.BackgroundTransparency = 1
	FlyTitle.TextColor3 = Color3.new(1, 1, 1)
	FlyTitle.Font = Enum.Font.SourceSansBold
	local ToggleSizeBtn = Instance.new("TextButton", FlyHeader)
	ToggleSizeBtn.Size = UDim2.new(0, 30, 1, 0)
	ToggleSizeBtn.Position = UDim2.new(1, -30, 0, 0)
	ToggleSizeBtn.Text = "-"
	ToggleSizeBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
	ToggleSizeBtn.TextColor3 = Color3.new(1, 1, 1)
	Instance.new("UICorner", ToggleSizeBtn)

	local FlyElements = {}
	local FlyBtn = Instance.new("TextButton", FlyGui)
	FlyBtn.Size = UDim2.new(0.9, 0, 0, 30)
	FlyBtn.Position = UDim2.new(0.05, 0, 0.25, 0)
	FlyBtn.Text = "FLY: OFF"
	FlyBtn.BackgroundColor3 = DefaultRed
	Instance.new("UICorner", FlyBtn)
	table.insert(FlyElements, FlyBtn)

	local SpeedBoxFly = Instance.new("TextBox", FlyGui)
	SpeedBoxFly.Size = UDim2.new(0.9, 0, 0, 30)
	SpeedBoxFly.Position = UDim2.new(0.05, 0, 0.5, 0)
	SpeedBoxFly.Text = "60"
	Instance.new("UICorner", SpeedBoxFly)
	table.insert(FlyElements, SpeedBoxFly)

	local NoclipBtnFly = Instance.new("TextButton", FlyGui)
	NoclipBtnFly.Size = UDim2.new(0.9, 0, 0, 30)
	NoclipBtnFly.Position = UDim2.new(0.05, 0, 0.75, 0)
	NoclipBtnFly.Text = "NOCLIP: OFF"
	NoclipBtnFly.BackgroundColor3 = DefaultRed
	Instance.new("UICorner", NoclipBtnFly)
	table.insert(FlyElements, NoclipBtnFly)

	-- --- LOGIC & CONNECTIONS ---

	-- Menu / Waypoint Logic
	FlyToggleBtn.MouseButton1Click:Connect(function()
		FlyGui.Visible = not FlyGui.Visible
	end)

	EmoteBtn.MouseButton1Click:Connect(function()
		loadstring(game:HttpGet("https://rawscripts.net/raw/Universal-Script-7yd7-I-Emote-Script-48024"))()
	end)

	-- --- INTEGRATED ESP LOGIC ---
	local function hasToolNamed(player, toolName)
		local backpack = player:FindFirstChildOfClass("Backpack")
		if backpack and backpack:FindFirstChild(toolName) then
			return true
		end

		local character = player.Character
		if character and character:FindFirstChild(toolName) then
			return true
		end

		return false
	end

	local function getHighlightColor(player)
		if not isMM2 then
			return RED_COLOR
		end

		if hasToolNamed(player, "Knife") then
			return RED_COLOR
		elseif hasToolNamed(player, "Gun") or hasToolNamed(player, "Revolver") then
			return BLUE_COLOR
		else
			return GREEN_COLOR
		end
	end

	local function createESP(player)
		if not espEnabled or player == Player then
			return
		end

		local character = player.Character
		if not character then
			return
		end

		local fillColor = getHighlightColor(player)

		local highlight = character:FindFirstChild("ESPHighlight")
		if not highlight then
			highlight = Instance.new("Highlight")
			highlight.Name = "ESPHighlight"
			highlight.FillTransparency = 0.5
			highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
			highlight.OutlineTransparency = 0
			highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			highlight.Adornee = character
			highlight.Parent = character
		end
		highlight.FillColor = fillColor

		local head = character:FindFirstChild("Head")
		if head and not head:FindFirstChild("NameTag") then
			local nameTag = Instance.new("BillboardGui")
			nameTag.Name = "NameTag"
			nameTag.Size = UDim2.new(2, 0, 0.5, 0)
			nameTag.StudsOffset = Vector3.new(0, 2, 0)
			nameTag.AlwaysOnTop = true
			nameTag.Parent = head

			local nameLabel = Instance.new("TextLabel")
			nameLabel.Size = UDim2.new(1, 0, 1, 0)
			nameLabel.BackgroundTransparency = 1
			nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
			nameLabel.Text = player.Name
			nameLabel.Font = Enum.Font.SourceSansBold
			nameLabel.TextSize = 14
			nameLabel.Parent = nameTag
		end
	end

	local function updateESPVisuals()
		if not espEnabled then
			return
		end

		for _, player in ipairs(Players:GetPlayers()) do
			createESP(player)
		end
	end

	local function clearESPVisuals()
		for _, player in ipairs(Players:GetPlayers()) do
			local character = player.Character
			if character then
				local highlight = character:FindFirstChild("ESPHighlight")
				if highlight then
					highlight:Destroy()
				end

				local head = character:FindFirstChild("Head")
				if head then
					local nameTag = head:FindFirstChild("NameTag")
					if nameTag then
						nameTag:Destroy()
					end
				end
			end
		end
	end

	local function setESPEnabled(state)
		espEnabled = state
		if espEnabled then
			EspBtn.Text = "ESP: ON"
			EspBtn.BackgroundColor3 = ActiveGreen
			updateESPVisuals()
		else
			EspBtn.Text = "ESP: OFF"
			EspBtn.BackgroundColor3 = ButtonDefaultColor
			clearESPVisuals()
		end
	end

	EspBtn.MouseButton1Click:Connect(function()
		setESPEnabled(not espEnabled)
	end)

	task.spawn(function()
		while ScreenGui.Parent do
			if espEnabled then
				updateESPVisuals()
			end
			task.wait(espUpdateInterval)
		end
	end)

	local function hookPlayerESP(player)
		track(player.CharacterAdded:Connect(function()
			if espEnabled then
				task.wait(0.5)
				createESP(player)
			end
		end))
	end

	for _, player in ipairs(Players:GetPlayers()) do
		hookPlayerESP(player)
	end

	track(Players.PlayerAdded:Connect(function(player)
		hookPlayerESP(player)
		if espEnabled then
			updateESPVisuals()
		end
	end))

	track(Players.PlayerRemoving:Connect(function()
		if espEnabled then
			updateESPVisuals()
		end
	end))

	-- UPDATED WAYPOINT LOGIC
	local function AddWP(wpData)
		local Row = Instance.new("Frame", WPScroll)
		Row.Size = UDim2.new(0.9, 0, 0, 26)
		Row.BackgroundTransparency = 1

		-- Editable Name Box
		local nameBox = Instance.new("TextBox", Row)
		nameBox.Size = UDim2.new(0.55, 0, 1, 0)
		nameBox.Text = wpData.Name
		nameBox.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
		nameBox.TextColor3 = Color3.new(1, 1, 1)
		nameBox.ClearTextOnFocus = false
		nameBox.TextScaled = true

		-- Teleport Button
		local tpBtn = Instance.new("TextButton", Row)
		tpBtn.Size = UDim2.new(0.2, 0, 1, 0)
		tpBtn.Position = UDim2.new(0.57, 0, 0, 0)
		tpBtn.Text = "TP"
		tpBtn.BackgroundColor3 = Color3.fromRGB(40, 100, 40)
		tpBtn.TextColor3 = Color3.new(1, 1, 1)

		-- Delete Button
		local del = Instance.new("TextButton", Row)
		del.Size = UDim2.new(0.2, 0, 1, 0)
		del.Position = UDim2.new(0.79, 0, 0, 0)
		del.Text = "X"
		del.BackgroundColor3 = Color3.fromRGB(150, 50, 50)
		del.TextColor3 = Color3.new(1, 1, 1)

		-- Update internal table name when text is changed
		nameBox.FocusLost:Connect(function()
			wpData.Name = nameBox.Text
		end)

		tpBtn.MouseButton1Click:Connect(function()
			if Player.Character and Player.Character:FindFirstChild("HumanoidRootPart") then
				lastPositionBeforeTP = Player.Character.HumanoidRootPart.CFrame
				Player.Character.HumanoidRootPart.CFrame = wpData.CF
			end
		end)

		del.MouseButton1Click:Connect(function()
			Row:Destroy()
			-- Properly remove from the table so deleted waypoints aren't saved
			for i, v in ipairs(waypoints) do
				if v == wpData then
					table.remove(waypoints, i)
					break
				end
			end
			WPScroll.CanvasSize = UDim2.new(0, 0, 0, WPList.AbsoluteContentSize.Y + 10)
		end)

		WPScroll.CanvasSize = UDim2.new(0, 0, 0, WPList.AbsoluteContentSize.Y + 10)
	end

	WPMark.MouseButton1Click:Connect(function()
		if Player.Character and Player.Character:FindFirstChild("HumanoidRootPart") then
			local cf = Player.Character.HumanoidRootPart.CFrame
			local wpData = { Name = "WP " .. (#waypoints + 1), CF = cf }
			table.insert(waypoints, wpData)
			AddWP(wpData)
		end
	end)

	WPSave.MouseButton1Click:Connect(function()
		if not isfolder("MT4_Waypoints") then
			makefolder("MT4_Waypoints")
		end
		local data = {}
		for _, wp in pairs(waypoints) do
			table.insert(data, { Name = wp.Name, Components = { wp.CF:GetComponents() } })
		end
		writefile(SavePath, HttpService:JSONEncode(data))
	end)

	if isfile(SavePath) then
		local data = HttpService:JSONDecode(readfile(SavePath))
		for _, wp in pairs(data) do
			local wpData = { Name = wp.Name, CF = CFrame.new(unpack(wp.Components)) }
			table.insert(waypoints, wpData)
			AddWP(wpData)
		end
	end

	WPBack.MouseButton1Click:Connect(function()
		if Player.Character and Player.Character:FindFirstChild("HumanoidRootPart") and lastPositionBeforeTP then
			local current = Player.Character.HumanoidRootPart.CFrame
			Player.Character.HumanoidRootPart.CFrame = lastPositionBeforeTP
			lastPositionBeforeTP = current
		end
	end)

	-- --- NEW FLY GUI LOGIC ---
	FlyBtn.MouseButton1Click:Connect(function()
		isFlying = not isFlying
		local char = Player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")

		if not root or not hum then
			return
		end

		if isFlying then
			hum.PlatformStand = true
			bv = Instance.new("BodyVelocity", root)
			bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
			bv.Velocity = Vector3.new(0, 0, 0)

			bg = Instance.new("BodyGyro", root)
			bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
			bg.P = 10000
			bg.D = 100
			bg.CFrame = root.CFrame

			FlyBtn.Text = "FLY: ON"
			FlyBtn.BackgroundColor3 = ActiveGreen
		else
			hum.PlatformStand = false
			if bv then
				bv:Destroy()
				bv = nil
			end
			if bg then
				bg:Destroy()
				bg = nil
			end
			FlyBtn.Text = "FLY: OFF"
			FlyBtn.BackgroundColor3 = DefaultRed
		end
	end)

	ToggleSizeBtn.MouseButton1Click:Connect(function()
		local isSmall = (FlyGui.Size.Y.Offset == 30)
		FlyGui.Size = isSmall and UDim2.new(0, 140, 0, 200) or UDim2.new(0, 140, 0, 30)
		for _, el in pairs(FlyElements) do
			el.Visible = isSmall
		end
		ToggleSizeBtn.Text = isSmall and "-" or "+"
	end)

	NoclipBtnFly.MouseButton1Click:Connect(function()
		noclipEnabled = not noclipEnabled
		NoclipBtnFly.Text = "NOCLIP: " .. (noclipEnabled and "ON" or "OFF")
		NoclipBtnFly.BackgroundColor3 = noclipEnabled and ActiveGreen or DefaultRed
	end)

	-- --- SPEED, JUMP & TP SPEED LOGIC ---
	local function updateTPSpeedDisplay()
		btnTPSpeed.Text = "TP speed: " .. (tpSpeedEnabled and "ON" or "OFF")
		btnTPSpeed.BackgroundColor3 = tpSpeedEnabled and ActiveGreen or ButtonDefaultColor
	end

	local function applyJumpToHumanoid(hum)
		if hum and customJumpValue then
			if hum.UseJumpPower then
				hum.JumpPower = customJumpValue
			else
				hum.JumpHeight = customJumpValue
			end
		end
	end

	btnTPSpeed.MouseButton1Click:Connect(function()
		tpSpeedEnabled = not tpSpeedEnabled
		updateTPSpeedDisplay()
		if tpSpeedEnabled then
			local hum = Player.Character and Player.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.WalkSpeed = 16
			end
		elseif targetWalkSpeed then
			local hum = Player.Character and Player.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.WalkSpeed = targetWalkSpeed
			end
		end
	end)

	WalkSpeedBox.FocusLost:Connect(function()
		local numericValue = tonumber(WalkSpeedBox.Text)
		if numericValue and numericValue >= 0 then
			targetWalkSpeed = numericValue
			tpMultiplier = numericValue / 333.33
			local hum = Player.Character and Player.Character:FindFirstChildOfClass("Humanoid")
			if hum and not tpSpeedEnabled then
				hum.WalkSpeed = targetWalkSpeed
			end
		else
			targetWalkSpeed = nil
			tpMultiplier = 16 / 333.33
			WalkSpeedBox.Text = ""
			local hum = Player.Character and Player.Character:FindFirstChildOfClass("Humanoid")
			if hum and not tpSpeedEnabled then
				hum.WalkSpeed = 16
			end
		end
	end)

	JumpBox.FocusLost:Connect(function()
		local val = tonumber(JumpBox.Text)
		if val and val >= 0 then
			customJumpValue = val
			applyJumpToHumanoid(Player.Character and Player.Character:FindFirstChildOfClass("Humanoid"))
		else
			customJumpValue = nil
			JumpBox.Text = ""
			local hum = Player.Character and Player.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				if hum.UseJumpPower then
					hum.JumpPower = 50
				else
					hum.JumpHeight = 7.2
				end
			end
		end
	end)

	local function applyFreeCamSpeedFromInput()
		local parsed = tonumber(FreeCamSpeedBox.Text)
		if parsed and parsed > 0 then
			freeCamSpeed = parsed
		else
			freeCamSpeed = DEFAULT_FREECAM_SPEED
			if FreeCamSpeedBox.Text ~= "" then
				FreeCamSpeedBox.Text = ""
			end
		end
	end

	FreeCamSpeedBox.FocusLost:Connect(applyFreeCamSpeedFromInput)
	FreeCamSpeedBox:GetPropertyChangedSignal("Text"):Connect(function()
		local parsed = tonumber(FreeCamSpeedBox.Text)
		if parsed and parsed > 0 then
			freeCamSpeed = parsed
		elseif FreeCamSpeedBox.Text == "" then
			freeCamSpeed = DEFAULT_FREECAM_SPEED
		end
	end)

	track(Player.CharacterAdded:Connect(function(char)
		local hum = char:WaitForChild("Humanoid", 5)
		if hum then
			applyJumpToHumanoid(hum)
			if not tpSpeedEnabled and targetWalkSpeed then
				hum.WalkSpeed = targetWalkSpeed
			end
		end
	end))

	track(Player.CharacterAdded:Connect(function(char) -- keep flying after you die and respawn
		if isFlying then
			local root = char:WaitForChild("HumanoidRootPart", 5)
			local hum = char:WaitForChild("Humanoid", 5)
			if root and hum and isFlying then
				task.wait(0.2)
				if bv then bv:Destroy(); bv = nil end
				if bg then bg:Destroy(); bg = nil end
				hum.PlatformStand = true
				bv = Instance.new("BodyVelocity", root)
				bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
				bv.Velocity = Vector3.new(0, 0, 0)
				bg = Instance.new("BodyGyro", root)
				bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
				bg.P = 10000
				bg.D = 100
				bg.CFrame = root.CFrame
			end
		end
	end))

	track(RunService.Stepped:Connect(function()
		local char = Player.Character
		if not char then
			return
		end

		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			applyJumpToHumanoid(hum)
			if not tpSpeedEnabled and targetWalkSpeed then
				hum.WalkSpeed = targetWalkSpeed
			end
		end
	end))

	-- --- FREECAM & TP TO CAM LOGIC ---
	local function setFreeCamState(enabled)
		freeCamEnabled = enabled
		if freeCamEnabled then
			selectedSpectatePlayer = nil
			FreeCamBtn.Text = "FreeCam: ON"
			FreeCamBtn.BackgroundColor3 = ActiveGreen
			local x, y = Camera.CFrame:ToEulerAnglesYXZ()
			cameraPitch, cameraYaw = x, y
			Camera.CameraType = Enum.CameraType.Scriptable
			local root = Player.Character and Player.Character:FindFirstChild("HumanoidRootPart")
			if root then
				root.Anchored = true
			end
		else
			FreeCamBtn.Text = "FreeCam: OFF"
			FreeCamBtn.BackgroundColor3 = ButtonDefaultColor
			Camera.CameraType = Enum.CameraType.Custom
			local root = Player.Character and Player.Character:FindFirstChild("HumanoidRootPart")
			if root then
				root.Anchored = false
			end
			local hum = Player.Character and Player.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				Camera.CameraSubject = hum
			end
		end
	end

	local function updateCamera(dt)
		if not freeCamEnabled then
			return
		end
		local moveVector = Controls and Controls:GetMoveVector() or Vector3.new(0, 0, 0)
		local rotationCFrame = CFrame.fromEulerAnglesYXZ(cameraPitch, cameraYaw, 0)

		if moveVector.Magnitude > 0 then
			local forward = rotationCFrame.LookVector
			local right = rotationCFrame.RightVector
			local moveStep = (forward * -moveVector.Z) + (right * moveVector.X)
			Camera.CFrame = CFrame.new(Camera.CFrame.Position + (moveStep * freeCamSpeed * dt)) * rotationCFrame
		else
			Camera.CFrame = CFrame.new(Camera.CFrame.Position) * rotationCFrame
		end
	end

	FreeCamBtn.MouseButton1Click:Connect(function()
		setFreeCamState(not freeCamEnabled)
		if refreshSpectateList then
			refreshSpectateList()
		end
	end)

	TpCamBtn.MouseButton1Click:Connect(function()
		local char = Player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not root then
			return
		end

		lastPositionBeforeTP = root.CFrame
		selectedSpectatePlayer = nil

		local wasFreeCam = freeCamEnabled
		if wasFreeCam then
			root.Anchored = false
		end

		root.CFrame = Camera.CFrame

		if wasFreeCam then
			root.Anchored = true
			Camera.CameraType = Enum.CameraType.Scriptable
		end

		if refreshSpectateList then
			refreshSpectateList()
		end
	end)

	track(UserInputService.InputChanged:Connect(function(input, gameProcessed)
		if not freeCamEnabled or gameProcessed then
			return
		end
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement then
			cameraYaw = cameraYaw - (input.Delta.X * SENSITIVITY)
			cameraPitch = math.clamp(cameraPitch - (input.Delta.Y * SENSITIVITY), math.rad(-85), math.rad(85))
		end
	end))

	-- --- PHYSICS LOOP (TP SPEED, FLY & NOCLIP) ---
	track(RunService.RenderStepped:Connect(function(dt)
		updateCamera(dt)

		if not freeCamEnabled and selectedSpectatePlayer then
			local targetChar = selectedSpectatePlayer.Character
			local targetHum = targetChar and targetChar:FindFirstChildOfClass("Humanoid")
			if targetHum then
				Camera.CameraType = Enum.CameraType.Custom
				Camera.CameraSubject = targetHum
			end
		end

		local char = Player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")

		if char and root and hum then
			if tpSpeedEnabled then
				hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
				hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
			end

			if tpSpeedEnabled and hum.MoveDirection.Magnitude > 0 then
				root.AssemblyAngularVelocity = Vector3.zero
				local moveVelocity = hum.MoveDirection * tpMultiplier

				local raycastParams = RaycastParams.new()
				raycastParams.FilterDescendantsInstances = { char }
				raycastParams.FilterType = Enum.RaycastFilterType.Exclude

				local raycastResult = workspace:Raycast(root.Position, moveVelocity, raycastParams)
				if raycastResult then
					root.CFrame = CFrame.new(raycastResult.Position - (hum.MoveDirection * 1.5)) * CFrame.fromMatrix(Vector3.zero, root.CFrame.XVector, root.CFrame.YVector, root.CFrame.ZVector)
				else
					root.CFrame = root.CFrame + moveVelocity
				end
			end
		end

		if isFlying and char and root and hum then
			local speed = tonumber(SpeedBoxFly.Text) or 60
			if bg then
				bg.CFrame = Camera.CFrame
			end

			local moveVector = Controls and Controls:GetMoveVector() or hum.MoveDirection

			if moveVector.Magnitude > 0 then
				local forward = Camera.CFrame.LookVector * -moveVector.Z
				local right = Camera.CFrame.RightVector * moveVector.X
				local up = hum.Jump and Camera.CFrame.UpVector or Vector3.new(0, 0, 0)

				bv.Velocity = (forward + right + up).Unit * speed
			else
				if bv then
					bv.Velocity = Vector3.new(0, 0, 0)
				end
			end
		end

		if noclipEnabled and char then
			for _, v in pairs(char:GetDescendants()) do
				if v:IsA("BasePart") then
					v.CanCollide = false
				end
			end
		end
	end))

	-- --- SPECTATE SYSTEM (AT BOTTOM OF SCRIPT, NO SEPARATE GUI) ---
	local SpecResetBtn = Instance.new("TextButton", ButtonScroll)
	SpecResetBtn.LayoutOrder = nextOrder()
	SpecResetBtn.Size = UDim2.new(0.9, 0, 0, 28)
	SpecResetBtn.BackgroundColor3 = ButtonDefaultColor
	SpecResetBtn.Text = "Unspectate (Self)"
	SpecResetBtn.TextColor3 = Color3.new(1, 1, 1)
	SpecResetBtn.TextScaled = true

	local SpecSearchBox = Instance.new("TextBox", ButtonScroll)
	SpecSearchBox.LayoutOrder = nextOrder()
	SpecSearchBox.Size = UDim2.new(0.9, 0, 0, 28)
	SpecSearchBox.BackgroundColor3 = ButtonDefaultColor
	SpecSearchBox.Text = ""
	SpecSearchBox.PlaceholderText = "Search username..."
	SpecSearchBox.PlaceholderColor3 = Color3.fromRGB(165, 165, 165)
	SpecSearchBox.TextColor3 = Color3.new(1, 1, 1)
	SpecSearchBox.TextScaled = true
	SpecSearchBox.ClearTextOnFocus = false

	local SpecListHolder = Instance.new("Frame", ButtonScroll)
	SpecListHolder.LayoutOrder = nextOrder()
	SpecListHolder.Size = UDim2.new(0.9, 0, 0, 96)
	SpecListHolder.BackgroundColor3 = Color3.fromRGB(15, 15, 15)

	local SpecScroll = Instance.new("ScrollingFrame", SpecListHolder)
	SpecScroll.Size = UDim2.new(1, 0, 1, 0)
	SpecScroll.BackgroundTransparency = 1
	SpecScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	SpecScroll.ScrollBarThickness = 5

	local SpecList = Instance.new("UIListLayout", SpecScroll)
	SpecList.Padding = UDim.new(0, 4)
	SpecList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	SpecList.SortOrder = Enum.SortOrder.LayoutOrder

	local function resetCameraToSelf()
		selectedSpectatePlayer = nil
		if not freeCamEnabled then
			Camera.CameraType = Enum.CameraType.Custom
			local hum = Player.Character and Player.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				Camera.CameraSubject = hum
			end
		end
	end

	local function spectateTargetPlayer(targetPlr)
		if not targetPlr then
			return
		end
		if freeCamEnabled then
			setFreeCamState(false)
		end
		selectedSpectatePlayer = targetPlr
		Camera.CameraType = Enum.CameraType.Custom
		local char = targetPlr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			Camera.CameraSubject = hum
		elseif char and char:FindFirstChild("HumanoidRootPart") then
			Camera.CameraSubject = char.HumanoidRootPart
		end
	end

	local function matchesSpectateSearch(plr, query)
		if query == "" then
			return true
		end
		local lowerQuery = string.lower(query)
		return string.find(string.lower(plr.Name), lowerQuery, 1, true) ~= nil
	end

	function refreshSpectateList()
		for _, child in ipairs(SpecScroll:GetChildren()) do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end

		local searchQuery = SpecSearchBox.Text
		local order = 0
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= Player and matchesSpectateSearch(plr, searchQuery) then
				order += 1
				local btn = Instance.new("TextButton", SpecScroll)
				btn.LayoutOrder = order
				btn.Size = UDim2.new(0.95, 0, 0, 26)
				btn.BackgroundColor3 = (selectedSpectatePlayer == plr) and ActiveGreen or ButtonDefaultColor
				btn.Text = plr.Name
				btn.TextColor3 = Color3.new(1, 1, 1)
				btn.TextScaled = true
				Instance.new("UICorner", btn)

				btn.MouseButton1Click:Connect(function()
					if selectedSpectatePlayer == plr then
						resetCameraToSelf()
					else
						spectateTargetPlayer(plr)
					end
					refreshSpectateList()
				end)
			end
		end

		SpecScroll.CanvasSize = UDim2.new(0, 0, 0, SpecList.AbsoluteContentSize.Y + 8)
	end

	SpecSearchBox:GetPropertyChangedSignal("Text"):Connect(refreshSpectateList)

	SpecResetBtn.MouseButton1Click:Connect(function()
		resetCameraToSelf()
		refreshSpectateList()
	end)

	Players.PlayerAdded:Connect(refreshSpectateList)
	track(Players.PlayerRemoving:Connect(function(removedPlr)
		if selectedSpectatePlayer == removedPlr then
			resetCameraToSelf()
		end
		refreshSpectateList()
	end))

	ButtonScroll.CanvasSize = UDim2.new(0, 0, 0, 585)
	refreshSpectateList()

	-- Turning the Mini Menu toggle OFF: undo everything and remove the menu
	flyCleanup = function()
		for _, c in ipairs(conns) do c:Disconnect() end
		if freeCamEnabled then
			setFreeCamState(false)
		end
		selectedSpectatePlayer = nil
		Camera.CameraType = Enum.CameraType.Custom
		local hum = Player.Character and Player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			Camera.CameraSubject = hum
			if isFlying then hum.PlatformStand = false end
		end
		isFlying = false
		if bv then bv:Destroy(); bv = nil end
		if bg then bg:Destroy(); bg = nil end
		noclipEnabled = false
		tpSpeedEnabled = false
		if espEnabled then espEnabled = false; clearESPVisuals() end
		ScreenGui:Destroy()
	end

end

-- Freecam & Spectate: your standalone camera script. The "Freecam & Spectate" toggle in Main builds it (ON) or tears it down (OFF).
local freecamCleanup
local function closeFreecamGui()
	if freecamCleanup then
		local c = freecamCleanup
		freecamCleanup = nil
		c()
	end
end

local function openFreecamGui()
	if freecamCleanup then return end

	local Player = player
	local PlayerGui = gethui and gethui() or game:GetService("CoreGui")
	local Camera = workspace.CurrentCamera
	local conns = {}
	local function track(c) table.insert(conns, c); return c end

	local oldGui = PlayerGui:FindFirstChild("MT4_Camera_Spectate_Standalone" .. SUFFIX)
	if oldGui then oldGui:Destroy() end

	-- --- JOYSTICK / MOVEMENT MODULE ---
	local Controls = nil
	task.spawn(function()
		local playerScripts = Player:FindFirstChild("PlayerScripts")
		local playerModule = playerScripts and playerScripts:FindFirstChild("PlayerModule")
		if playerModule then
			local ok, mod = pcall(require, playerModule)
			if ok and mod and mod.GetControls then
				Controls = mod:GetControls()
			end
		end
	end)

	-- --- COLORS & STATE ---
	local ActiveGreen = Color3.fromRGB(50, 200, 50)
	local ButtonDefaultColor = Color3.fromRGB(40, 40, 40)
	local HeaderColor = Color3.fromRGB(30, 30, 30)
	local PanelColor = Color3.fromRGB(20, 20, 20)
	local ListBgColor = Color3.fromRGB(15, 15, 15)

	local DEFAULT_FREECAM_SPEED = 50
	local freeCamSpeed = DEFAULT_FREECAM_SPEED
	local freeCamEnabled = false
	local selectedSpectatePlayer = nil
	local lastPositionBeforeTP = nil
	local cameraYaw = 0
	local cameraPitch = 0
	local SENSITIVITY = 0.007

	-- --- STANDALONE GUI SETUP ---
	local ScreenGui = Instance.new("ScreenGui")
	ScreenGui.Name = "MT4_Camera_Spectate_Standalone" .. SUFFIX
	ScreenGui.ResetOnSpawn = false
	ScreenGui.Parent = PlayerGui

	local MainFrame = Instance.new("Frame")
	MainFrame.Name = "CameraSpectateFrame"
	MainFrame.Size = UDim2.new(0, 200, 0, 335)
	MainFrame.Position = UDim2.new(0.65, 0, 0.3, 0)
	MainFrame.BackgroundColor3 = PanelColor
	MainFrame.Active = true
	MainFrame.Draggable = true
	Config.track("freecam", MainFrame)
	MainFrame.ClipsDescendants = true
	MainFrame.Parent = ScreenGui
	Instance.new("UICorner", MainFrame)

	local Header = Instance.new("TextLabel")
	Header.Name = "Header"
	Header.Size = UDim2.new(1, 0, 0, 30)
	Header.BackgroundColor3 = HeaderColor
	Header.Text = "Camera & Spectate"
	Header.TextColor3 = Color3.new(1, 1, 1)
	Header.Font = Enum.Font.SourceSansBold
	Header.TextSize = 14
	Header.Parent = MainFrame
	Instance.new("UICorner", Header)

	local MinBtn = Instance.new("TextButton")
	MinBtn.Name = "MinimizeBtn"
	MinBtn.Size = UDim2.new(0, 30, 1, 0)
	MinBtn.Position = UDim2.new(1, -30, 0, 0)
	MinBtn.Text = "-"
	MinBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
	MinBtn.TextColor3 = Color3.new(1, 1, 1)
	MinBtn.Font = Enum.Font.SourceSansBold
	MinBtn.Parent = Header
	Instance.new("UICorner", MinBtn)

	local isMinimized = false
	MinBtn.MouseButton1Click:Connect(function()
		isMinimized = not isMinimized
		MainFrame.Size = isMinimized and UDim2.new(0, 200, 0, 30) or UDim2.new(0, 200, 0, 335)
		MinBtn.Text = isMinimized and "+" or "-"
	end)

	-- Action Buttons & Speed TextBox Section
	local FreeCamBtn = Instance.new("TextButton")
	FreeCamBtn.Name = "FreeCamBtn"
	FreeCamBtn.Size = UDim2.new(0.9, 0, 0, 28)
	FreeCamBtn.Position = UDim2.new(0.05, 0, 0, 36)
	FreeCamBtn.BackgroundColor3 = ButtonDefaultColor
	FreeCamBtn.Text = "FreeCam: OFF"
	FreeCamBtn.TextColor3 = Color3.new(1, 1, 1)
	FreeCamBtn.TextSize = 13
	FreeCamBtn.Parent = MainFrame
	Instance.new("UICorner", FreeCamBtn)

	local FreeCamSpeedBox = Instance.new("TextBox")
	FreeCamSpeedBox.Name = "FreeCamSpeedBox"
	FreeCamSpeedBox.Size = UDim2.new(0.9, 0, 0, 26)
	FreeCamSpeedBox.Position = UDim2.new(0.05, 0, 0, 68)
	FreeCamSpeedBox.BackgroundColor3 = ButtonDefaultColor
	FreeCamSpeedBox.Text = ""
	FreeCamSpeedBox.PlaceholderText = "FreeCam speed (50)"
	FreeCamSpeedBox.PlaceholderColor3 = Color3.fromRGB(165, 165, 165)
	FreeCamSpeedBox.TextColor3 = Color3.new(1, 1, 1)
	FreeCamSpeedBox.TextSize = 12
	FreeCamSpeedBox.ClearTextOnFocus = false
	FreeCamSpeedBox.Parent = MainFrame
	Instance.new("UICorner", FreeCamSpeedBox)

	local TpCamBtn = Instance.new("TextButton")
	TpCamBtn.Name = "TpToCamBtn"
	TpCamBtn.Size = UDim2.new(0.9, 0, 0, 28)
	TpCamBtn.Position = UDim2.new(0.05, 0, 0, 98)
	TpCamBtn.BackgroundColor3 = ButtonDefaultColor
	TpCamBtn.Text = "TP to Cam"
	TpCamBtn.TextColor3 = Color3.new(1, 1, 1)
	TpCamBtn.TextSize = 13
	TpCamBtn.Parent = MainFrame
	Instance.new("UICorner", TpCamBtn)

	local ResetCamBtn = Instance.new("TextButton")
	ResetCamBtn.Name = "ResetSpectateBtn"
	ResetCamBtn.Size = UDim2.new(0.9, 0, 0, 26)
	ResetCamBtn.Position = UDim2.new(0.05, 0, 0, 130)
	ResetCamBtn.BackgroundColor3 = ButtonDefaultColor
	ResetCamBtn.Text = "Unspectate (Self)"
	ResetCamBtn.TextColor3 = Color3.new(1, 1, 1)
	ResetCamBtn.TextSize = 12
	ResetCamBtn.Parent = MainFrame
	Instance.new("UICorner", ResetCamBtn)

	-- Player Search Box
	local SearchBox = Instance.new("TextBox")
	SearchBox.Name = "PlayerSearchBox"
	SearchBox.Size = UDim2.new(0.9, 0, 0, 26)
	SearchBox.Position = UDim2.new(0.05, 0, 0, 160)
	SearchBox.BackgroundColor3 = ButtonDefaultColor
	SearchBox.Text = ""
	SearchBox.PlaceholderText = "Search player name..."
	SearchBox.PlaceholderColor3 = Color3.fromRGB(165, 165, 165)
	SearchBox.TextColor3 = Color3.new(1, 1, 1)
	SearchBox.TextSize = 12
	SearchBox.ClearTextOnFocus = false
	SearchBox.Parent = MainFrame
	Instance.new("UICorner", SearchBox)

	-- Spectate Player List
	local PlayerScroll = Instance.new("ScrollingFrame")
	PlayerScroll.Name = "SpectatePlayerList"
	PlayerScroll.Size = UDim2.new(0.9, 0, 0, 132)
	PlayerScroll.Position = UDim2.new(0.05, 0, 0, 192)
	PlayerScroll.BackgroundColor3 = ListBgColor
	PlayerScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	PlayerScroll.ScrollBarThickness = 5
	PlayerScroll.Parent = MainFrame
	Instance.new("UICorner", PlayerScroll)

	local PlayerListLayout = Instance.new("UIListLayout")
	PlayerListLayout.Padding = UDim.new(0, 4)
	PlayerListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	PlayerListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	PlayerListLayout.Parent = PlayerScroll

	-- --- FREECAM SPEED LOGIC ---
	local function applyFreeCamSpeedFromInput()
		local parsed = tonumber(FreeCamSpeedBox.Text)
		if parsed and parsed > 0 then
			freeCamSpeed = parsed
		else
			freeCamSpeed = DEFAULT_FREECAM_SPEED
			if FreeCamSpeedBox.Text ~= "" then
				FreeCamSpeedBox.Text = ""
			end
		end
	end

	FreeCamSpeedBox.FocusLost:Connect(applyFreeCamSpeedFromInput)
	FreeCamSpeedBox:GetPropertyChangedSignal("Text"):Connect(function()
		local parsed = tonumber(FreeCamSpeedBox.Text)
		if parsed and parsed > 0 then
			freeCamSpeed = parsed
		elseif FreeCamSpeedBox.Text == "" then
			freeCamSpeed = DEFAULT_FREECAM_SPEED
		end
	end)

	-- --- SPECTATE & FREECAM LOGIC ---
	local function setFreeCamState(enabled)
		freeCamEnabled = enabled
		if freeCamEnabled then
			selectedSpectatePlayer = nil
			FreeCamBtn.Text = "FreeCam: ON"
			FreeCamBtn.BackgroundColor3 = ActiveGreen
			local x, y = Camera.CFrame:ToEulerAnglesYXZ()
			cameraPitch, cameraYaw = x, y
			Camera.CameraType = Enum.CameraType.Scriptable
			local root = Player.Character and Player.Character:FindFirstChild("HumanoidRootPart")
			if root then
				root.Anchored = true
			end
		else
			FreeCamBtn.Text = "FreeCam: OFF"
			FreeCamBtn.BackgroundColor3 = ButtonDefaultColor
			Camera.CameraType = Enum.CameraType.Custom
			local root = Player.Character and Player.Character:FindFirstChild("HumanoidRootPart")
			if root then
				root.Anchored = false
			end
			local hum = Player.Character and Player.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				Camera.CameraSubject = hum
			end
		end
	end

	local function unspectateSelf()
		selectedSpectatePlayer = nil
		if not freeCamEnabled then
			Camera.CameraType = Enum.CameraType.Custom
			local hum = Player.Character and Player.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				Camera.CameraSubject = hum
			end
		end
	end

	local function spectatePlayer(targetPlr)
		if not targetPlr then
			return
		end
		if freeCamEnabled then
			setFreeCamState(false)
		end
		selectedSpectatePlayer = targetPlr
		Camera.CameraType = Enum.CameraType.Custom
		local char = targetPlr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			Camera.CameraSubject = hum
		elseif char and char:FindFirstChild("HumanoidRootPart") then
			Camera.CameraSubject = char.HumanoidRootPart
		end
	end

	local function matchesSearch(plr, query)
		if query == "" then
			return true
		end
		local lowerQuery = string.lower(query)
		local nameMatch = string.find(string.lower(plr.Name), lowerQuery, 1, true) ~= nil
		local displayMatch = string.find(string.lower(plr.DisplayName), lowerQuery, 1, true) ~= nil
		return nameMatch or displayMatch
	end

	local function refreshPlayerList()
		if not ScreenGui.Parent then return end
		for _, child in ipairs(PlayerScroll:GetChildren()) do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end

		local searchQuery = SearchBox.Text
		local order = 0
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= Player and matchesSearch(plr, searchQuery) then
				order += 1
				local btn = Instance.new("TextButton")
				btn.LayoutOrder = order
				btn.Size = UDim2.new(0.95, 0, 0, 26)
				btn.BackgroundColor3 = (selectedSpectatePlayer == plr) and ActiveGreen or ButtonDefaultColor
				btn.Text = plr.DisplayName .. " (@" .. plr.Name .. ")"
				btn.TextColor3 = Color3.new(1, 1, 1)
				btn.TextSize = 12
				btn.TextScaled = true
				btn.Parent = PlayerScroll
				Instance.new("UICorner", btn)

				btn.MouseButton1Click:Connect(function()
					if selectedSpectatePlayer == plr then
						unspectateSelf()
					else
						spectatePlayer(plr)
					end
					refreshPlayerList()
				end)
			end
		end

		PlayerScroll.CanvasSize = UDim2.new(0, 0, 0, PlayerListLayout.AbsoluteContentSize.Y + 8)
	end

	SearchBox:GetPropertyChangedSignal("Text"):Connect(refreshPlayerList)

	FreeCamBtn.MouseButton1Click:Connect(function()
		setFreeCamState(not freeCamEnabled)
		refreshPlayerList()
	end)

	TpCamBtn.MouseButton1Click:Connect(function()
		local char = Player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not root then
			return
		end

		lastPositionBeforeTP = root.CFrame
		selectedSpectatePlayer = nil

		-- Keep FreeCam active if currently enabled while moving character to Camera.CFrame
		local wasFreeCam = freeCamEnabled
		if wasFreeCam then
			root.Anchored = false
		end

		root.CFrame = Camera.CFrame

		if wasFreeCam then
			root.Anchored = true
			Camera.CameraType = Enum.CameraType.Scriptable
		end

		refreshPlayerList()
	end)

	ResetCamBtn.MouseButton1Click:Connect(function()
		unspectateSelf()
		refreshPlayerList()
	end)

	track(Players.PlayerAdded:Connect(refreshPlayerList))
	track(Players.PlayerRemoving:Connect(function(removedPlr)
		if selectedSpectatePlayer == removedPlr then
			unspectateSelf()
		end
		refreshPlayerList()
	end))

	refreshPlayerList()

	-- --- FREECAM INPUT & CAMERA LOOP ---
	track(UserInputService.InputChanged:Connect(function(input, gameProcessed)
		if not freeCamEnabled or gameProcessed then
			return
		end
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement then
			cameraYaw = cameraYaw - (input.Delta.X * SENSITIVITY)
			cameraPitch = math.clamp(cameraPitch - (input.Delta.Y * SENSITIVITY), math.rad(-85), math.rad(85))
		end
	end))

	local function updateFreeCam(dt)
		if not freeCamEnabled then
			return
		end
		local moveVector = Controls and Controls:GetMoveVector() or Vector3.new(0, 0, 0)
		local rotationCFrame = CFrame.fromEulerAnglesYXZ(cameraPitch, cameraYaw, 0)

		if moveVector.Magnitude > 0 then
			local forward = rotationCFrame.LookVector
			local right = rotationCFrame.RightVector
			local moveStep = (forward * -moveVector.Z) + (right * moveVector.X)
			Camera.CFrame = CFrame.new(Camera.CFrame.Position + (moveStep * freeCamSpeed * dt)) * rotationCFrame
		else
			Camera.CFrame = CFrame.new(Camera.CFrame.Position) * rotationCFrame
		end
	end

	track(RunService.RenderStepped:Connect(function(dt)
		updateFreeCam(dt)

		if not freeCamEnabled and selectedSpectatePlayer then
			local targetChar = selectedSpectatePlayer.Character
			local targetHum = targetChar and targetChar:FindFirstChildOfClass("Humanoid")
			if targetHum then
				Camera.CameraType = Enum.CameraType.Custom
				Camera.CameraSubject = targetHum
			end
		end
	end))

	-- Turning the Freecam & Spectate toggle OFF: undo everything and remove the window
	freecamCleanup = function()
		for _, c in ipairs(conns) do c:Disconnect() end
		if freeCamEnabled then
			setFreeCamState(false)
		end
		selectedSpectatePlayer = nil
		Camera.CameraType = Enum.CameraType.Custom
		local hum = Player.Character and Player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			Camera.CameraSubject = hum
		end
		ScreenGui:Destroy()
	end
end

-- Fly Gui: your standalone fly script. The "Fly Gui" toggle in Main (under Hitbox Expander) builds it (ON) or tears it down (OFF).
local flyScriptCleanup
local function closeFlyScript()
	if flyScriptCleanup then
		local c = flyScriptCleanup
		flyScriptCleanup = nil
		c()
	end
end

local function openFlyScript()
	if flyScriptCleanup then return end

	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local Player = Players.LocalPlayer
	local PlayerGui = gethui and gethui() or game:GetService("CoreGui")
	local Camera = workspace.CurrentCamera
	local conns = {}
	local function track(c) table.insert(conns, c); return c end

	local Controls = nil
	task.spawn(function()
		local PlayerModule = require(Player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
		Controls = PlayerModule:GetControls()
	end)

	local isFlying = false
	local holdingUp, holdingDown = false, false
	local bv, bg
	local noclip = false
	local originalCollision = {}

	local DefaultRed = Color3.fromRGB(200, 50, 50)
	local ActiveGreen = Color3.fromRGB(50, 200, 50)

	local existingFly = PlayerGui:FindFirstChild("Standalone_FlyGui" .. SUFFIX)
	if existingFly then
		existingFly:Destroy()
	end
	local oldNoclipGui = PlayerGui:FindFirstChild("Noclip" .. SUFFIX)
	if oldNoclipGui then
		oldNoclipGui:Destroy()
	end

	local ScreenGui = Instance.new("ScreenGui", PlayerGui)
	ScreenGui.Name = "Standalone_FlyGui" .. SUFFIX
	ScreenGui.ResetOnSpawn = false

	local FlyGui = Instance.new("Frame", ScreenGui)
	FlyGui.Size = UDim2.new(0, 140, 0, 210)
	FlyGui.Position = UDim2.new(0.1, 0, 0.4, 0)
	FlyGui.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	FlyGui.Active = true
	FlyGui.Draggable = true
	Config.track("fly_gui", FlyGui)
	FlyGui.ClipsDescendants = true
	Instance.new("UICorner", FlyGui)

	local FlyHeader = Instance.new("Frame", FlyGui)
	FlyHeader.Size = UDim2.new(1, 0, 0, 30)
	FlyHeader.BackgroundTransparency = 1

	local FlyTitle = Instance.new("TextLabel", FlyHeader)
	FlyTitle.Size = UDim2.new(1, -30, 1, 0)
	FlyTitle.Text = "FLY GUI"
	FlyTitle.BackgroundTransparency = 1
	FlyTitle.TextColor3 = Color3.new(1, 1, 1)
	FlyTitle.Font = Enum.Font.SourceSansBold

	local ToggleSizeBtn = Instance.new("TextButton", FlyHeader)
	ToggleSizeBtn.Size = UDim2.new(0, 30, 1, 0)
	ToggleSizeBtn.Position = UDim2.new(1, -30, 0, 0)
	ToggleSizeBtn.Text = "-"
	ToggleSizeBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
	ToggleSizeBtn.TextColor3 = Color3.new(1, 1, 1)
	Instance.new("UICorner", ToggleSizeBtn)

	local FlyElements = {}

	-- 1. FLY button (top)
	local FlyBtn = Instance.new("TextButton", FlyGui)
	FlyBtn.Size = UDim2.new(0.9, 0, 0, 28)
	FlyBtn.Position = UDim2.new(0.05, 0, 0.17, 0)
	FlyBtn.Text = "FLY: OFF"
	FlyBtn.TextColor3 = Color3.new(1, 1, 1)
	FlyBtn.BackgroundColor3 = DefaultRed
	Instance.new("UICorner", FlyBtn)
	table.insert(FlyElements, FlyBtn)

	-- 2. NOCLIP button (under FLY, engraved into FlyGui, matching FlyBtn colors)
	local NoclipBtn = Instance.new("TextButton", FlyGui)
	NoclipBtn.Size = UDim2.new(0.9, 0, 0, 28)
	NoclipBtn.Position = UDim2.new(0.05, 0, 0.32, 0)
	NoclipBtn.Text = "NOCLIP: OFF"
	NoclipBtn.TextColor3 = Color3.new(1, 1, 1)
	NoclipBtn.BackgroundColor3 = DefaultRed
	Instance.new("UICorner", NoclipBtn)
	table.insert(FlyElements, NoclipBtn)

	-- 3. Speed TextBox (under NOCLIP)
	local SpeedBoxFly = Instance.new("TextBox", FlyGui)
	SpeedBoxFly.Size = UDim2.new(0.9, 0, 0, 28)
	SpeedBoxFly.Position = UDim2.new(0.05, 0, 0.48, 0)
	SpeedBoxFly.Text = "60"
	SpeedBoxFly.TextColor3 = Color3.new(1, 1, 1)
	SpeedBoxFly.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
	SpeedBoxFly.ClearTextOnFocus = false
	Instance.new("UICorner", SpeedBoxFly)
	table.insert(FlyElements, SpeedBoxFly)

	-- 4. UP & DOWN buttons side-by-side (bottom, under TextBox)
	local UpBtn = Instance.new("TextButton", FlyGui)
	UpBtn.Size = UDim2.new(0.43, 0, 0, 30)
	UpBtn.Position = UDim2.new(0.05, 0, 0.68, 0)
	UpBtn.Text = "UP"
	UpBtn.TextColor3 = Color3.new(1, 1, 1)
	UpBtn.BackgroundColor3 = Color3.fromRGB(55, 55, 70)
	Instance.new("UICorner", UpBtn)
	table.insert(FlyElements, UpBtn)

	local DownBtn = Instance.new("TextButton", FlyGui)
	DownBtn.Size = UDim2.new(0.43, 0, 0, 30)
	DownBtn.Position = UDim2.new(0.52, 0, 0.68, 0)
	DownBtn.Text = "DOWN"
	DownBtn.TextColor3 = Color3.new(1, 1, 1)
	DownBtn.BackgroundColor3 = Color3.fromRGB(55, 55, 70)
	Instance.new("UICorner", DownBtn)
	table.insert(FlyElements, DownBtn)

	local function restoreCollision()
		for part, original in pairs(originalCollision) do
			if part and part.Parent then
				part.CanCollide = original
			end
		end
		table.clear(originalCollision)
	end

	local function setNoclip(state)
		noclip = state
		NoclipBtn.Text = noclip and "NOCLIP: ON" or "NOCLIP: OFF"
		NoclipBtn.BackgroundColor3 = noclip and ActiveGreen or DefaultRed
		if not noclip then
			restoreCollision()
		end
	end

	ToggleSizeBtn.MouseButton1Click:Connect(function()
		local isSmall = (FlyGui.Size.Y.Offset == 30)
		FlyGui.Size = isSmall and UDim2.new(0, 140, 0, 210) or UDim2.new(0, 140, 0, 30)
		for _, el in ipairs(FlyElements) do
			el.Visible = isSmall
		end
		ToggleSizeBtn.Text = isSmall and "-" or "+"
	end)

	FlyBtn.MouseButton1Click:Connect(function()
		isFlying = not isFlying
		local char = Player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not root or not hum then
			return
		end

		if isFlying then
			hum.PlatformStand = true
			bv = Instance.new("BodyVelocity", root)
			bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
			bv.Velocity = Vector3.zero

			bg = Instance.new("BodyGyro", root)
			bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
			bg.P = 10000
			bg.D = 100
			bg.CFrame = root.CFrame

			FlyBtn.Text = "FLY: ON"
			FlyBtn.BackgroundColor3 = ActiveGreen
		else
			hum.PlatformStand = false
			holdingUp = false
			holdingDown = false
			if bv then bv:Destroy(); bv = nil end
			if bg then bg:Destroy(); bg = nil end
			FlyBtn.Text = "FLY: OFF"
			FlyBtn.BackgroundColor3 = DefaultRed
		end
	end)

	NoclipBtn.MouseButton1Click:Connect(function()
		setNoclip(not noclip)
	end)

	track(Player.CharacterAdded:Connect(function(char)
		table.clear(originalCollision)
		if isFlying then -- keep flying after you die and respawn
			local root = char:WaitForChild("HumanoidRootPart", 5)
			local hum = char:WaitForChild("Humanoid", 5)
			if root and hum and isFlying then
				task.wait(0.2)
				if bv then bv:Destroy(); bv = nil end
				if bg then bg:Destroy(); bg = nil end
				hum.PlatformStand = true
				bv = Instance.new("BodyVelocity", root)
				bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
				bv.Velocity = Vector3.zero
				bg = Instance.new("BodyGyro", root)
				bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
				bg.P = 10000
				bg.D = 100
				bg.CFrame = root.CFrame
			end
		end
	end))

	UpBtn.MouseButton1Down:Connect(function() holdingUp = true end)
	UpBtn.MouseButton1Up:Connect(function() holdingUp = false end)
	UpBtn.MouseLeave:Connect(function() holdingUp = false end)

	DownBtn.MouseButton1Down:Connect(function() holdingDown = true end)
	DownBtn.MouseButton1Up:Connect(function() holdingDown = false end)
	DownBtn.MouseLeave:Connect(function() holdingDown = false end)

	track(RunService.Stepped:Connect(function()
		if not noclip then return end

		local character = Player.Character
		if not character then return end

		for _, part in ipairs(character:GetDescendants()) do
			if part:IsA("BasePart") then
				if originalCollision[part] == nil then
					originalCollision[part] = part.CanCollide
				end
				part.CanCollide = false
			end
		end
	end))

	track(RunService.RenderStepped:Connect(function()
		if isFlying and Player.Character and Player.Character:FindFirstChild("HumanoidRootPart") then
			local hum = Player.Character:FindFirstChildOfClass("Humanoid")
			local speed = tonumber(SpeedBoxFly.Text) or 60
			if bg then
				bg.CFrame = Camera.CFrame
			end

			local moveVector = Controls and Controls:GetMoveVector() or hum.MoveDirection
			local dir = Vector3.zero

			if moveVector.Magnitude > 0 then
				local forward = Camera.CFrame.LookVector * -moveVector.Z
				local right = Camera.CFrame.RightVector * moveVector.X
				dir += (forward + right)
			end

			if (hum and hum.Jump) or holdingUp then
				dir += Vector3.new(0, 1, 0)
			end
			if holdingDown then
				dir += Vector3.new(0, -1, 0)
			end

			if bv then
				bv.Velocity = dir.Magnitude > 0 and (dir.Unit * speed) or Vector3.zero
			end
		end
	end))

	setNoclip(false)

	-- Turning the Fly Gui toggle OFF: undo everything and remove the menu
	flyScriptCleanup = function()
		for _, c in ipairs(conns) do c:Disconnect() end
		if isFlying then
			isFlying = false
			local hum = Player.Character and Player.Character:FindFirstChildOfClass("Humanoid")
			if hum then hum.PlatformStand = false end
		end
		if bv then bv:Destroy(); bv = nil end
		if bg then bg:Destroy(); bg = nil end
		noclip = false
		restoreCollision()
		ScreenGui:Destroy()
	end

end

-- ESP: your ESP script, without the on-screen buttons (MM2 colors). The "ESP" toggle in Main turns it ON/OFF directly.
local espCleanup
local function closeESP()
	if espCleanup then
		local c = espCleanup
		espCleanup = nil
		c()
	end
end

local function openESP()
	if espCleanup then return end

	local Players = game:GetService("Players")
	local CoreGui = game:GetService("CoreGui")
	local LocalPlayer = Players.LocalPlayer
	local conns = {}
	local function track(c) table.insert(conns, c); return c end

	local MM2_PLACE_ID = 142823291
	local isMM2 = (game.PlaceId == MM2_PLACE_ID)

	local running = true
	local espEnabled = false -- Estado inicial do ESP (desativado)
	local updateInterval = 3 -- Time in seconds between regular updates

	local RED_COLOR = Color3.fromRGB(255, 0, 0)
	local GREEN_COLOR = Color3.fromRGB(0, 255, 0)
	local BLUE_COLOR = Color3.fromRGB(0, 120, 255)

	local function hasToolNamed(player, toolName)
		local backpack = player:FindFirstChildOfClass("Backpack")
		if backpack and backpack:FindFirstChild(toolName) then
			return true
		end

		local character = player.Character
		if character and character:FindFirstChild(toolName) then
			return true
		end

		return false
	end

	local function getHighlightColor(player)
		if not isMM2 then
			return RED_COLOR
		end

		if hasToolNamed(player, "Knife") then
			return RED_COLOR
		elseif hasToolNamed(player, "Gun") then
			return BLUE_COLOR
		else
			return GREEN_COLOR
		end
	end

	-- Create or update the ESP (Highlight + NameTag) on a player
	local function createESP(player)
		if not espEnabled or player == LocalPlayer then
			return
		end

		local character = player.Character
		if not character then
			return
		end

		local fillColor = getHighlightColor(player)

		-- Highlight no personagem inteiro
		local highlight = character:FindFirstChild("ESPHighlight")
		if not highlight then
			highlight = Instance.new("Highlight")
			highlight.Name = "ESPHighlight"
			highlight.FillTransparency = 0.5
			highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
			highlight.OutlineTransparency = 0
			highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			highlight.Adornee = character
			highlight.Parent = character
		end
		highlight.FillColor = fillColor

		-- NameTag above the head
		local head = character:FindFirstChild("Head")
		if head and not head:FindFirstChild("NameTag") then
			local nameTag = Instance.new("BillboardGui")
			nameTag.Name = "NameTag"
			nameTag.Size = UDim2.new(2, 0, 0.5, 0)
			nameTag.StudsOffset = Vector3.new(0, 2, 0)
			nameTag.AlwaysOnTop = true
			nameTag.Parent = head

			local nameLabel = Instance.new("TextLabel")
			nameLabel.Size = UDim2.new(1, 0, 1, 0)
			nameLabel.BackgroundTransparency = 1
			nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
			nameLabel.Text = player.Name
			nameLabel.Font = Enum.Font.SourceSansBold
			nameLabel.TextSize = 14
			nameLabel.Parent = nameTag
		end
	end

	-- Update the ESP of every player
	local function updateVisuals()
		if not espEnabled then
			return
		end

		for _, player in ipairs(Players:GetPlayers()) do
			createESP(player)
		end
	end

	-- Remove Highlight and NameTag when turned off
	local function clearVisuals()
		for _, player in ipairs(Players:GetPlayers()) do
			local character = player.Character
			if character then
				local highlight = character:FindFirstChild("ESPHighlight")
				if highlight then
					highlight:Destroy()
				end

				local head = character:FindFirstChild("Head")
				if head then
					local nameTag = head:FindFirstChild("NameTag")
					if nameTag then
						nameTag:Destroy()
					end
				end
			end
		end
	end

	-- Toggle ON activates the ESP right away (no on-screen button)
	espEnabled = true
	updateVisuals()

	-- Periodic update
	task.spawn(function()
		while running do
			if espEnabled then
				updateVisuals()
			end
			task.wait(updateInterval)
		end
	end)

	-- Atualiza quando jogadores entram, saem ou renascem
	local function hookPlayer(player)
		track(player.CharacterAdded:Connect(function()
			if espEnabled then
				task.wait(0.5)
				createESP(player)
			end
		end))
	end

	for _, player in ipairs(Players:GetPlayers()) do
		hookPlayer(player)
	end

	track(Players.PlayerAdded:Connect(function(player)
		hookPlayer(player)
		if espEnabled then
			updateVisuals()
		end
	end))

	track(Players.PlayerRemoving:Connect(function()
		if espEnabled then
			updateVisuals()
		end
	end))

	-- Turning the ESP toggle OFF: remove the highlights and name tags
	espCleanup = function()
		for _, c in ipairs(conns) do c:Disconnect() end
		espEnabled = false
		running = false
		clearVisuals()
	end

end

-- Hitbox expander
local function setHitbox(v)
	hitboxEnabled = v
	if v then
		task.spawn(function()
			while hitboxEnabled do
				for _, pl in ipairs(Players:GetPlayers()) do
					local hrp = pl ~= player and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
					if hrp then
						hrp.Size = Vector3.new(hitboxSize, hitboxSize, hitboxSize); hrp.Transparency = 0.7; hrp.CanCollide = false
					end
				end
				task.wait(1)
			end
		end)
	else
		for _, pl in ipairs(Players:GetPlayers()) do
			local hrp = pl ~= player and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
			if hrp then hrp.Size = Vector3.new(2, 2, 1); hrp.Transparency = 1 end
		end
	end
end

-- Background hooks (all cleaned up when the window closes)
Window:_track(UserInputService.JumpRequest:Connect(function()
	local _, _, hum = getChar()
	if infJumpEnabled and hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
end))

-- Stop everything cleanly when the window is closed
-- Aimbot: the "Aimbot" toggle in Main builds this panel (ON) or removes it and
-- everything it created (OFF).
local aimCleanup
local function closeAimbot()
	if aimCleanup then
		local c = aimCleanup
		aimCleanup = nil
		c()
	end
end
local function openAimbot()
	if aimCleanup then return end

	local uis, plrs, rs, lp = game:GetService("UserInputService"), game:GetService("Players"), game:GetService("RunService"), player
	local cg = gethui and gethui() or game:GetService("CoreGui")
	local cam = workspace.CurrentCamera
	local conns = {}
	local function track(c) table.insert(conns, c); return c end

	local old = cg:FindFirstChild("MiniAimGUI" .. SUFFIX)
	if old then old:Destroy() end

	local cfg, open = { aim = false, fov = 80, team = false, kill = false, wall = false, esp = false, tag = false, part = "Head", lock = nil, query = "" }, true
	local circle
	if Drawing then
		circle = Drawing.new("Circle")
	else
		circle = { Remove = function() end }
		notify("Drawing API missing: no FOV circle")
	end
	circle.Thickness, circle.Filled, circle.Visible, circle.Color = 1.5, false, false, Color3.fromRGB(0, 200, 255)

	local function ui(cls, p, props, r)
		local o = Instance.new(cls, p)
		for k, v in pairs(props or {}) do o[k] = v end
		if r then Instance.new("UICorner", o).CornerRadius = UDim.new(0, r) end
		return o
	end

	local gui = ui("ScreenGui", cg, { Name = "MiniAimGUI" .. SUFFIX, ResetOnSpawn = false })
	local panel = ui("Frame", gui, { Size = UDim2.new(0, 168, 0, 316), Position = UDim2.new(0, 12, 0, 12), BackgroundColor3 = Color3.fromRGB(16, 18, 24), ClipsDescendants = true }, 8)
	Config.track("aimbot", panel)
	local hdr = ui("Frame", panel, { Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = Color3.fromRGB(24, 28, 36), Active = true }, 8)
	ui("TextLabel", hdr, { Size = UDim2.new(1, -30, 1, 0), Position = UDim2.new(0, 8, 0, 0), BackgroundTransparency = 1, Text = "Aimbot", TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left })
	local minBtn = ui("TextButton", hdr, { Size = UDim2.new(0, 18, 0, 18), Position = UDim2.new(1, -21, 0.5, -9), BackgroundColor3 = Color3.fromRGB(45, 52, 68), TextColor3 = Color3.new(1, 1, 1), Text = "-", Font = Enum.Font.GothamBold, TextSize = 13 }, 4)

	-- Single-pointer drag lock (ignores extra fingers while dragging)
	local dragging, dragInput, dragStart, startPos
	track(hdr.InputBegan:Connect(function(inp)
		if (inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseButton1) and not dragInput then
			dragging, dragInput, dragStart, startPos = true, inp, inp.Position, panel.Position
			inp.Changed:Connect(function()
				if inp.UserInputState == Enum.UserInputState.End and dragInput == inp then
					dragging, dragInput = false, nil
				end
			end)
		end
	end))
	track(uis.InputChanged:Connect(function(inp)
		if dragging and inp == dragInput and (inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseMovement) then
			local delta = inp.Position - dragStart
			panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end))
	track(uis.InputEnded:Connect(function(inp)
		if inp == dragInput then dragging, dragInput = false, nil end
	end))

	track(minBtn.MouseButton1Click:Connect(function()
		open = not open
		minBtn.Text = open and "-" or "+"
		panel.Size = UDim2.new(0, 168, 0, open and 316 or 24)
	end))

	local function syncVisuals()
		for _, p in ipairs(plrs:GetPlayers()) do
			local h = p ~= lp and p.Character and p.Character:FindFirstChild("Head")
			if h then
				local e, t = h:FindFirstChild("AimESPBox"), h:FindFirstChild("AimNameTag")
				if cfg.esp and not e then
					ui("Frame", ui("BillboardGui", h, { Name = "AimESPBox", Size = UDim2.new(2, 0, 2, 0), AlwaysOnTop = true }), { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 0.5, BackgroundColor3 = Color3.fromRGB(255, 60, 60) })
				elseif not cfg.esp and e then
					e:Destroy()
				end
				if cfg.tag and not t then
					ui("TextLabel", ui("BillboardGui", h, { Name = "AimNameTag", Size = UDim2.new(2, 0, 0.5, 0), AlwaysOnTop = true }), { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, TextColor3 = Color3.new(1, 1, 1), Text = p.Name, Font = Enum.Font.SourceSansBold, TextSize = 14 })
				elseif not cfg.tag and t then
					t:Destroy()
				end
			end
		end
	end

	local aimBtn = ui("TextButton", panel, { Size = UDim2.new(1, -12, 0, 20), Position = UDim2.new(0, 6, 0, 28), BackgroundColor3 = Color3.fromRGB(36, 42, 54), TextColor3 = Color3.new(1, 1, 1), Text = "Aimbot: OFF", Font = Enum.Font.GothamBold, TextSize = 11 }, 5)
	local function setAim(s)
		cfg.aim, circle.Visible = s, s
		aimBtn.Text, aimBtn.BackgroundColor3 = "Aimbot: " .. (s and "ON" or "OFF"), s and Color3.fromRGB(25, 130, 85) or Color3.fromRGB(36, 42, 54)
	end
	track(aimBtn.MouseButton1Click:Connect(function() setAim(not cfg.aim) end))

	local fovBox = ui("TextBox", panel, { Size = UDim2.new(1, -12, 0, 19), Position = UDim2.new(0, 6, 0, 51), BackgroundColor3 = Color3.fromRGB(26, 30, 38), TextColor3 = Color3.new(1, 1, 1), PlaceholderText = "FOV (1-1250)", Text = "FOV: " .. cfg.fov, ClearTextOnFocus = true, Font = Enum.Font.GothamBold, TextSize = 10 }, 5)
	track(fovBox.FocusLost:Connect(function()
		local n = tonumber(string.match(fovBox.Text or "", "%-?%d+"))
		if n then cfg.fov = math.clamp(math.floor(n), 1, 1250) end
		fovBox.Text = "FOV: " .. cfg.fov
	end))

	for i, row in ipairs({ { "Team Check", "team" }, { "Kill Check", "kill" }, { "Wall Check", "wall" }, { "ESP", "esp", syncVisuals }, { "NameTag", "tag", syncVisuals } }) do
		local lbl, key, cb = row[1], row[2], row[3]
		local b = ui("TextButton", panel, { Size = UDim2.new(1, -12, 0, 18), Position = UDim2.new(0, 6, 0, 53 + i * 20), BackgroundColor3 = Color3.fromRGB(32, 36, 46), TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.Gotham, TextSize = 10, Text = lbl .. ": OFF" }, 4)
		track(b.MouseButton1Click:Connect(function()
			cfg[key] = not cfg[key]
			b.Text, b.BackgroundColor3 = lbl .. ": " .. (cfg[key] and "ON" or "OFF"), cfg[key] and Color3.fromRGB(25, 130, 85) or Color3.fromRGB(32, 36, 46)
			if cb then cb() end
		end))
	end

	local list = ui("ScrollingFrame", panel, { Size = UDim2.new(1, -12, 0, 108), Position = UDim2.new(0, 6, 0, 175), BackgroundColor3 = Color3.fromRGB(22, 25, 33), BorderSizePixel = 0, ScrollBarThickness = 2, CanvasSize = UDim2.new() }, 5)
	local layout = ui("UIListLayout", list, { Padding = UDim.new(0, 2), HorizontalAlignment = Enum.HorizontalAlignment.Center })
	local searchBox = ui("TextBox", panel, { Size = UDim2.new(1, -12, 0, 20), Position = UDim2.new(0, 6, 0, 288), BackgroundColor3 = Color3.fromRGB(26, 30, 38), TextColor3 = Color3.new(1, 1, 1), PlaceholderText = "Search...", Text = "", ClearTextOnFocus = false, Font = Enum.Font.Gotham, TextSize = 10 }, 5)

	local refreshList
	function refreshList()
		for _, c in ipairs(list:GetChildren()) do if c:IsA("TextButton") then c:Destroy() end end
		local function add(txt, act, fn)
			ui("TextButton", list, { Size = UDim2.new(0.96, 0, 0, 18), BackgroundColor3 = act and Color3.fromRGB(35, 115, 185) or Color3.fromRGB(32, 36, 46), TextColor3 = Color3.new(1, 1, 1), Font = act and Enum.Font.GothamBold or Enum.Font.Gotham, TextSize = 10, TextTruncate = Enum.TextTruncate.AtEnd, Text = txt }, 4).MouseButton1Click:Connect(fn)
		end
		add(cfg.lock == nil and ("[Auto: Closest] " .. utf8.char(0x2713)) or "Auto (Closest)", cfg.lock == nil, function() cfg.lock = nil refreshList() end)
		for _, p in ipairs(plrs:GetPlayers()) do
			if p ~= lp and (cfg.query == "" or string.find(string.lower(p.Name), string.lower(cfg.query), 1, true)) then
				local lck = cfg.lock == p.Name
				add(lck and (p.Name .. " (Locked)") or p.Name, lck, function()
					cfg.lock = (lck and cfg.aim) and nil or p.Name
					if cfg.lock then setAim(true) end
					refreshList()
				end)
			end
		end
		list.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 4)
	end
	track(searchBox:GetPropertyChangedSignal("Text"):Connect(function() cfg.query = searchBox.Text refreshList() end))

	task.spawn(function()
		while gui and gui.Parent do
			if cfg.esp or cfg.tag then syncVisuals() end
			task.wait(3)
		end
	end)
	local function hook(p)
		if p ~= lp then
			track(p.CharacterAdded:Connect(function() task.wait(1) syncVisuals() end))
		end
	end
	for _, p in ipairs(plrs:GetPlayers()) do hook(p) end
	track(plrs.PlayerAdded:Connect(function(p) hook(p) task.wait(0.1) refreshList() syncVisuals() end))
	track(plrs.PlayerRemoving:Connect(function(p) if cfg.lock == p.Name then cfg.lock = nil end refreshList() syncVisuals() end))
	refreshList()

	local function valid(p)
		local c = p ~= lp and p.Character
		local part = c and (cfg.part == "Torso" and (c:FindFirstChild("Torso") or c:FindFirstChild("UpperTorso") or c:FindFirstChild("HumanoidRootPart")) or c:FindFirstChild(cfg.part) or c:FindFirstChild("Head"))
		if not part or (cfg.team and p.Team == lp.Team) then return nil end
		local hum = c:FindFirstChildOfClass("Humanoid")
		if cfg.kill and (not hum or hum.Health <= 0) then return nil end
		if cfg.wall then
			local org, dir, rp = cam.CFrame.Position, part.Position - cam.CFrame.Position, RaycastParams.new()
			rp.FilterType, rp.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { lp.Character }
			local hit = workspace:Raycast(org, dir.Unit * math.min(dir.Magnitude, 500), rp)
			if hit and not c:IsAncestorOf(hit.Instance) then return nil end
		end
		return part
	end

	local function target()
		local lObj = cfg.lock and plrs:FindFirstChild(cfg.lock)
		local lPart = lObj and valid(lObj)
		if lPart then return lPart end
		local best, bestPart, ctr = math.huge, nil, Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
		for _, p in ipairs(plrs:GetPlayers()) do
			local part = valid(p)
			if part then
				local sp, on = cam:WorldToViewportPoint(part.Position)
				local d = on and (Vector2.new(sp.X, sp.Y) - ctr).Magnitude
				if d and d < cfg.fov and d < best then best, bestPart = d, part end
			end
		end
		return bestPart
	end

	rs:BindToRenderStep("AimbotRender", Enum.RenderPriority.Camera.Value + 1, function()
		cam = workspace.CurrentCamera
		if not cam then return end
		circle.Position, circle.Radius, circle.Visible = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2), cfg.fov, cfg.aim
		local part = cfg.aim and target()
		if part then cam.CFrame = CFrame.new(cam.CFrame.Position, part.Position) end
	end)

	aimCleanup = function()
		for _, c in ipairs(conns) do c:Disconnect() end
		pcall(function() rs:UnbindFromRenderStep("AimbotRender") end)
		cfg.esp, cfg.tag, cfg.aim = false, false, false
		pcall(syncVisuals)
		pcall(function() circle.Visible = false; circle:Remove() end)
		gui:Destroy()
	end
end

-- Waypoints: the "Waypoints" toggle in Main builds the menu (ON) or removes it (OFF).
-- Unsaved waypoints are lost when it is turned off; saved ones reload next time.
local wpCleanup
local function closeWaypoints()
	if wpCleanup then
		local c = wpCleanup
		wpCleanup = nil
		c()
	end
end
local function openWaypoints()
	if wpCleanup then return end
	local HttpService = game:GetService("HttpService")
	local Player = player
	local PlayerGui = gethui and gethui() or game:GetService("CoreGui")

	-- --- WAYPOINT STATE & SAVE PATH ---
	local waypoints = {}
	local lastPositionBeforeTP = nil
	local GameID = tostring(game.PlaceId)
	local SavePath = "MT4_Waypoints/Game_" .. GameID .. ".json"

	-- --- THEME PALETTE ---
	local Theme = {
		Bg = Color3.fromRGB(18, 19, 23),
		Surface = Color3.fromRGB(27, 29, 35),
		RowBg = Color3.fromRGB(34, 37, 45),
		InputBg = Color3.fromRGB(45, 49, 59),
		Stroke = Color3.fromRGB(56, 60, 72),
		Text = Color3.fromRGB(238, 240, 245),
		SubText = Color3.fromRGB(155, 162, 178),
		Accent = Color3.fromRGB(56, 142, 92),
		AccentHover = Color3.fromRGB(68, 165, 108),
		Action = Color3.fromRGB(44, 48, 58),
		Danger = Color3.fromRGB(168, 56, 62),
	}

	local function addStroke(instance, color, thickness)
		local stroke = Instance.new("UIStroke")
		stroke.Color = color or Theme.Stroke
		stroke.Thickness = thickness or 1
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = instance
		return stroke
	end

	local function addCorner(instance, radius)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, radius or 6)
		corner.Parent = instance
		return corner
	end

	local function addPadding(instance, pad)
		local padding = Instance.new("UIPadding")
		padding.PaddingTop = UDim.new(0, pad)
		padding.PaddingBottom = UDim.new(0, pad)
		padding.PaddingLeft = UDim.new(0, pad)
		padding.PaddingRight = UDim.new(0, pad)
		padding.Parent = instance
		return padding
	end

	-- --- UI SETUP ---
	local oldGui = PlayerGui:FindFirstChild("MT4_Waypoint_Menu" .. SUFFIX)
	if oldGui then oldGui:Destroy() end

	local ScreenGui = Instance.new("ScreenGui")
	ScreenGui.Name = "MT4_Waypoint_Menu" .. SUFFIX
	ScreenGui.ResetOnSpawn = false
	ScreenGui.Parent = PlayerGui

	local FULL_WIDTH = 224
	local FULL_HEIGHT = 258
	local HEADER_HEIGHT = 34

	local WPMenu = Instance.new("Frame")
	WPMenu.Size = UDim2.new(0, FULL_WIDTH, 0, FULL_HEIGHT)
	WPMenu.Position = UDim2.new(0.76, 0, 0.36, 0)
	WPMenu.BackgroundColor3 = Theme.Bg
	WPMenu.BorderSizePixel = 0
	WPMenu.Active = true
	WPMenu.Draggable = true
	Config.track("waypoints", WPMenu)
	WPMenu.ClipsDescendants = true
	WPMenu.Parent = ScreenGui
	addCorner(WPMenu, 8)
	addStroke(WPMenu, Theme.Stroke, 1)

	-- Header
	local WPHeader = Instance.new("Frame")
	WPHeader.Size = UDim2.new(1, 0, 0, HEADER_HEIGHT)
	WPHeader.BackgroundColor3 = Theme.Surface
	WPHeader.BorderSizePixel = 0
	WPHeader.Parent = WPMenu
	addCorner(WPHeader, 8)

	local HeaderCover = Instance.new("Frame")
	HeaderCover.Size = UDim2.new(1, 0, 0, 8)
	HeaderCover.Position = UDim2.new(0, 0, 1, -8)
	HeaderCover.BackgroundColor3 = Theme.Surface
	HeaderCover.BorderSizePixel = 0
	HeaderCover.Parent = WPHeader

	local HeaderDivider = Instance.new("Frame")
	HeaderDivider.Size = UDim2.new(1, 0, 0, 1)
	HeaderDivider.Position = UDim2.new(0, 0, 1, -1)
	HeaderDivider.BackgroundColor3 = Theme.Stroke
	HeaderDivider.BorderSizePixel = 0
	HeaderDivider.Parent = WPHeader

	local WPTitle = Instance.new("TextLabel")
	WPTitle.Size = UDim2.new(1, -42, 1, 0)
	WPTitle.Position = UDim2.new(0, 10, 0, 0)
	WPTitle.BackgroundTransparency = 1
	WPTitle.Text = "Waypoints"
	WPTitle.TextXAlignment = Enum.TextXAlignment.Left
	WPTitle.TextColor3 = Theme.Text
	WPTitle.Font = Enum.Font.GothamBold
	WPTitle.TextSize = 13
	WPTitle.Parent = WPHeader

	local MinBtn = Instance.new("TextButton")
	MinBtn.Size = UDim2.new(0, 22, 0, 22)
	MinBtn.Position = UDim2.new(1, -30, 0.5, -11)
	MinBtn.BackgroundColor3 = Theme.Action
	MinBtn.Text = "-"
	MinBtn.TextColor3 = Theme.Text
	MinBtn.Font = Enum.Font.GothamBold
	MinBtn.TextSize = 14
	MinBtn.Parent = WPHeader
	addCorner(MinBtn, 5)
	addStroke(MinBtn, Theme.Stroke, 1)

	-- Body Container
	local Body = Instance.new("Frame")
	Body.Size = UDim2.new(1, 0, 1, -HEADER_HEIGHT)
	Body.Position = UDim2.new(0, 0, 0, HEADER_HEIGHT)
	Body.BackgroundTransparency = 1
	Body.Parent = WPMenu
	addPadding(Body, 8)

	local isMinimized = false
	MinBtn.MouseButton1Click:Connect(function()
		isMinimized = not isMinimized
		Body.Visible = not isMinimized
		WPMenu.Size = isMinimized
			and UDim2.new(0, FULL_WIDTH, 0, HEADER_HEIGHT)
			or UDim2.new(0, FULL_WIDTH, 0, FULL_HEIGHT)
		MinBtn.Text = isMinimized and "+" or "-"
	end)

	-- Top 2-Button Row (Mark + Back)
	local TopRow = Instance.new("Frame")
	TopRow.Size = UDim2.new(1, 0, 0, 28)
	TopRow.BackgroundTransparency = 1
	TopRow.Parent = Body

	local function makeButton(parent, text, bgColor, posScale, sizeScale, posOffset, sizeOffset)
		local btn = Instance.new("TextButton")
		btn.Position = UDim2.new(posScale or 0, posOffset or 0, 0, 0)
		btn.Size = UDim2.new(sizeScale or 1, sizeOffset or 0, 1, 0)
		btn.BackgroundColor3 = bgColor
		btn.Text = text
		btn.TextColor3 = Theme.Text
		btn.Font = Enum.Font.GothamMedium
		btn.TextSize = 12
		btn.Parent = parent
		addCorner(btn, 6)
		addStroke(btn, Theme.Stroke, 1)
		return btn
	end

	local WPMark = makeButton(TopRow, "+ Mark", Theme.Action, 0, 0.5, 0, -3)
	local WPBack = makeButton(TopRow, "Undo TP", Theme.Action, 0.5, 0.5, 3, -3)

	-- Save Button
	local WPSave = makeButton(Body, "Save Waypoints", Theme.Accent, 0, 1, 0, 0)
	WPSave.Position = UDim2.new(0, 0, 0, 34)
	WPSave.Size = UDim2.new(1, 0, 0, 28)
	WPSave.Font = Enum.Font.GothamBold

	-- Waypoint List Container
	local WPScroll = Instance.new("ScrollingFrame")
	WPScroll.Size = UDim2.new(1, 0, 1, -70)
	WPScroll.Position = UDim2.new(0, 0, 0, 70)
	WPScroll.BackgroundColor3 = Theme.Surface
	WPScroll.BorderSizePixel = 0
	WPScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	WPScroll.ScrollBarThickness = 4
	WPScroll.ScrollBarImageColor3 = Theme.Stroke
	WPScroll.ScrollingEnabled = true
	WPScroll.Parent = Body
	addCorner(WPScroll, 6)
	addStroke(WPScroll, Theme.Stroke, 1)
	addPadding(WPScroll, 5)

	local WPList = Instance.new("UIListLayout")
	WPList.Padding = UDim.new(0, 5)
	WPList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	WPList.Parent = WPScroll

	-- --- HELPER FUNCTIONS ---
	local function getRootPart()
		local char = Player.Character
		return char and char:FindFirstChild("HumanoidRootPart")
	end

	local function refreshCanvasSize()
		local contentHeight = WPList.AbsoluteContentSize.Y
		WPScroll.CanvasSize = UDim2.new(0, 0, 0, contentHeight + 10)
	end

	local function flashSaveStatus(text, color)
		WPSave.Text = text
		WPSave.BackgroundColor3 = color
		task.delay(1.2, function()
			if WPSave then
				WPSave.Text = "Save Waypoints"
				WPSave.BackgroundColor3 = Theme.Accent
			end
		end)
	end

	local function AddWP(wpData)
		local Row = Instance.new("Frame")
		Row.Size = UDim2.new(1, 0, 0, 28)
		Row.BackgroundColor3 = Theme.RowBg
		Row.BorderSizePixel = 0
		Row.Parent = WPScroll
		addCorner(Row, 5)
		addStroke(Row, Theme.Stroke, 1)

		local nameBox = Instance.new("TextBox")
		nameBox.Size = UDim2.new(1, -74, 1, -6)
		nameBox.Position = UDim2.new(0, 3, 0, 3)
		nameBox.BackgroundColor3 = Theme.InputBg
		nameBox.Text = wpData.Name
		nameBox.TextColor3 = Theme.Text
		nameBox.PlaceholderText = "Name"
		nameBox.PlaceholderColor3 = Theme.SubText
		nameBox.ClearTextOnFocus = false
		nameBox.Font = Enum.Font.Gotham
		nameBox.TextSize = 11
		nameBox.TextXAlignment = Enum.TextXAlignment.Left
		nameBox.Parent = Row
		addCorner(nameBox, 4)
		addPadding(nameBox, 2)

		local tpBtn = Instance.new("TextButton")
		tpBtn.Size = UDim2.new(0, 34, 1, -6)
		tpBtn.Position = UDim2.new(1, -68, 0, 3)
		tpBtn.BackgroundColor3 = Theme.Accent
		tpBtn.Text = "TP"
		tpBtn.TextColor3 = Theme.Text
		tpBtn.Font = Enum.Font.GothamBold
		tpBtn.TextSize = 11
		tpBtn.Parent = Row
		addCorner(tpBtn, 4)

		local del = Instance.new("TextButton")
		del.Size = UDim2.new(0, 26, 1, -6)
		del.Position = UDim2.new(1, -30, 0, 3)
		del.BackgroundColor3 = Theme.Danger
		del.Text = utf8.char(0xD7)
		del.TextColor3 = Theme.Text
		del.Font = Enum.Font.GothamBold
		del.TextSize = 13
		del.Parent = Row
		addCorner(del, 4)

		nameBox.FocusLost:Connect(function()
			wpData.Name = nameBox.Text
		end)

		tpBtn.MouseButton1Click:Connect(function()
			local root = getRootPart()
			if root then
				lastPositionBeforeTP = root.CFrame
				root.CFrame = wpData.CF
			end
		end)

		del.MouseButton1Click:Connect(function()
			Row:Destroy()
			for i, v in ipairs(waypoints) do
				if v == wpData then
					table.remove(waypoints, i)
					break
				end
			end
			refreshCanvasSize()
		end)

		refreshCanvasSize()
	end

	-- --- WAYPOINT ACTIONS ---
	WPMark.MouseButton1Click:Connect(function()
		local root = getRootPart()
		if root then
			local wpData = {
				Name = "WP " .. (#waypoints + 1),
				CF = root.CFrame,
			}
			table.insert(waypoints, wpData)
			AddWP(wpData)
		end
	end)

	WPBack.MouseButton1Click:Connect(function()
		local root = getRootPart()
		if root and lastPositionBeforeTP then
			local current = root.CFrame
			root.CFrame = lastPositionBeforeTP
			lastPositionBeforeTP = current
		end
	end)

	WPSave.MouseButton1Click:Connect(function()
		if not isfolder or not writefile then
			flashSaveStatus("No File API", Theme.Danger)
			return
		end

		if not isfolder("MT4_Waypoints") then
			makefolder("MT4_Waypoints")
		end

		local serialized = {}
		for _, wp in ipairs(waypoints) do
			table.insert(serialized, {
				Name = wp.Name,
				Components = { wp.CF:GetComponents() },
			})
		end

		writefile(SavePath, HttpService:JSONEncode(serialized))
		flashSaveStatus("Saved!", Theme.AccentHover)
	end)

	-- --- LOAD SAVED WAYPOINTS ---
	if isfile and readfile and isfile(SavePath) then
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(readfile(SavePath))
		end)

		if ok and type(decoded) == "table" then
			for _, wp in ipairs(decoded) do
				if type(wp.Components) == "table" and #wp.Components == 12 then
					local wpData = {
						Name = tostring(wp.Name or "Waypoint"),
						CF = CFrame.new(unpack(wp.Components)),
					}
					table.insert(waypoints, wpData)
					AddWP(wpData)
				end
			end
		end
	end

	wpCleanup = function()
		ScreenGui:Destroy()
	end
end

local baseDestroy = Library.Destroy
local infoPopupGui
local Music
function Window:Destroy()
	if Music then Music.kill() end
	if infoPopupGui then infoPopupGui:Destroy(); infoPopupGui = nil end
	closeFlyGui()
	closeFreecamGui()
	closeFlyScript()
	TPS.stop()
	closeAimbot()
	closeWaypoints()
	setHitbox(false)
	closeESP()
	if ENV.MT4_ACTIVE_GUI == self.Gui then ENV.MT4_ACTIVE_GUI = nil end
	baseDestroy(self)
end

-- Script list (used by Games, Other Universal, Misc and Scripts tabs)
local scriptList = {
	{ "FE Troll", "https://raw.githubusercontent.com/3LD4D0/FE-TROLLING-PLAYER-R6-R15/6eff8792afed57458d5114478b453a6f6bce5799/Fe%20trolling%20Player%20R6%20AND%20R15" },
	{ "FE R15", "https://rawscripts.net/raw/Universal-Script-SCRIPT-FE-R15-51561" },
	{ "Bee Swarm", "https://raw.githubusercontent.com/Chris12089/atlasbss/main/script.lua" },
	{ "Brookhaven", "https://rawscripts.net/raw/Brookhaven-RP-Lyra-Hub-Brookhaven-81184" },
	{ "Blox Fruit", "https://rawscripts.net/raw/Universal-Script-New-redz-hub-138537" },
	{ "MM2/FTF/Forsaken", "https://rawscripts.net/raw/Universal-Script-YARHM-12403" },
	{ "99 Nights", "https://rawscripts.net/raw/99-Nights-in-the-Forest-VOIDWARE-99-NIGHTS-49764" },
	{ "Ghost Hub (No Key)", "https://rawscripts.net/raw/Universal-Script-Ghost-Hub-27383" },
	{ "Ghost Hub (Key)", "https://raw.githubusercontent.com/GhostPlayer352/Test4/main/GhostHub" },
}
local function urlOf(name)
	for _, s in ipairs(scriptList) do
		if s[1] == name then return s[2] end
	end
end

-- ====================================================================
-- TABS
-- ====================================================================

-- Main (the window's own page)
-- Layout: textboxes on top, toggles under them, buttons at the bottom.
-- "Hitbox Size" is the last textbox and "Hitbox Expander" the first toggle,
-- so the two sit right next to each other.

-- Textboxes
Window:AddTextBox("Speed Boost (Value)", function(val)
	local n = tonumber(val)
	TPS.walk = n
	TPS.speed = (n and n > 0) and n or 16
	if not TPS.on then -- while TP Speed is on, the box only sets the TP speed
		local _, _, hum = getChar()
		if hum then hum.WalkSpeed = n or 16 end
	end
end)
Window:AddTextBox("Jump Power (Value)", function(val)
	TPS.jump = tonumber(val)
	local _, _, hum = getChar()
	if hum then hum.UseJumpPower = true; hum.JumpPower = TPS.jump or 50 end
end)
-- Keep Speed Boost / Jump Power values after you die and respawn
Window:_track(player.CharacterAdded:Connect(function(char)
	local hum = char:WaitForChild("Humanoid", 5)
	if not hum then return end
	task.spawn(function()
		for _, d in ipairs({0, 0.5, 1.5}) do
			task.wait(d)
			if not hum.Parent then return end
			if TPS.on then hum.WalkSpeed = 16 elseif TPS.walk then hum.WalkSpeed = TPS.walk end
			if TPS.jump then hum.UseJumpPower = true; hum.JumpPower = TPS.jump end
		end
	end)
end))
Window:AddTextBox("Hitbox Size", function(v) hitboxSize = tonumber(v) or 10 end)

-- Toggles
Window:AddToggle("Hitbox Expander", false, setHitbox)
Window:AddToggle("Fly Gui", false, function(on)
	if on then openFlyScript() else closeFlyScript() end
end)
Window:AddToggle("TP Speed", false, function(on)
	if on then TPS.start() else TPS.stop() end
end)
Window:AddToggle("Aimbot", false, function(on)
	if on then openAimbot() else closeAimbot() end
end)
Window:AddToggle("Waypoints", false, function(on)
	if on then openWaypoints() else closeWaypoints() end
end)
Window:AddToggle("ESP", false, function(on)
	if on then openESP() else closeESP() end
end)
Window:AddToggle("Infinite Jump", false, function(v) infJumpEnabled = v end)

-- Buttons
Window:AddButton("Teleport Tool", function()
	local t = Instance.new("Tool")
	t.Name = "Teleport Tool"; t.RequiresHandle = false; t.Parent = player.Backpack
	t.Activated:Connect(function()
		local _, root = getChar()
		if root then
			originalPos = root.CFrame
			root.CFrame = CFrame.new(Mouse.Hit.Position) * (root.CFrame - root.CFrame.Position)
		end
	end)
end)
Window:AddButton("Full Bright", function()
	Lighting.Brightness = 2; Lighting.ClockTime = 14; Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
end)

-- Bottom of Main
Window:AddToggle("Freecam & Spectate", false, function(on)
	if on then openFreecamGui() else closeFreecamGui() end
end)

-- Misc
local Misc = Window:AddTab("Misc")
Misc:AddButton("Emote Script", function() run("https://rawscripts.net/raw/Universal-Script-7yd7-I-Emote-Script-48024") end)
Misc:AddButton("FE Troll", function() run(urlOf("FE Troll")) end)
Misc:AddButton("FE R15", function() run(urlOf("FE R15")) end)
Misc:AddToggle("Mini Menu", false, function(on)
	if on then openFlyGui() else closeFlyGui() end
end)
Misc:AddButton("Run Tool", function()
	local t = Instance.new("Tool")
	t.Name = "Run Tool"; t.RequiresHandle = false; t.Parent = player.Backpack
	local moving = false
	t.Equipped:Connect(function()
		moving = true
		task.spawn(function()
			while moving do
				local _, root = getChar()
				if root then root.Velocity = root.CFrame.LookVector * 125 end
				RunService.Stepped:Wait()
			end
		end)
	end)
	t.Unequipped:Connect(function() moving = false end)
end)
Misc:AddButton("Infinite Zoom Out", function() player.CameraMaxZoomDistance = 100000 end)
Misc:AddButton("Exit 1st Person Force", function() player.CameraMode = Enum.CameraMode.Classic end)

-- Games
local Games = Window:AddTab("Games")
for _, n in ipairs({ "Bee Swarm", "Brookhaven", "Blox Fruit", "MM2/FTF/Forsaken", "99 Nights" }) do
	Games:AddButton(n, function() run(urlOf(n)) end)
end

-- Other Universal
local Other = Window:AddTab("Other Universal")
Other:AddButton("Ghost Hub (No Key)", function() run(urlOf("Ghost Hub (No Key)")) end)
Other:AddButton("Ghost Hub (Key)", function() run(urlOf("Ghost Hub (Key)")) end)

-- Scripts (copy to clipboard)
local Scripts = Window:AddTab("Scripts")
for _, s in ipairs(scriptList) do
	Scripts:AddButton("Copy " .. s[1], function()
		copy('loadstring(game:HttpGet("' .. s[2] .. '"))()')
	end)
end

-- Music (from your MT4 music player script): download link, play and stop buttons beside the game name in the header
Music = {
	url = "https://drive.google.com/uc?export=download&id=13nWibiUeTwkdTT9QB-c16bdtWfggthUl",
	file = "AllIWantForChristmas.mp3",
	busy = false,
	sound = nil,
	volume = 1,
}
function Music.request()
	if typeof(request) == "function" then return request end
	if typeof(http_request) == "function" then return http_request end
	if syn and typeof(syn.request) == "function" then return syn.request end
	return nil
end
function Music.downloaded()
	if not isfile then return false end
	local ok, res = pcall(isfile, Music.file)
	return ok and res == true
end
-- Downloads the MP3 from the link. Returns true, or false + the reason.
function Music.download()
	if Music.busy then return false, "already downloading" end
	Music.busy = true
	local ok, err = pcall(function()
		if not writefile then error("Your executor does not support writefile.") end
		local data
		local req = Music.request()
		if req then
			local response = req({ Url = Music.url, Method = "GET" })
			if not response or not response.Body then error("Download returned no data.") end
			if response.StatusCode and response.StatusCode ~= 200 then
				error("Download failed. HTTP " .. tostring(response.StatusCode))
			end
			data = response.Body
		else
			data = game:HttpGet(Music.url)
		end
		if typeof(data) ~= "string" or #data < 1000 then error("Downloaded file is empty or incomplete.") end
		local isID3 = string.sub(data, 1, 3) == "ID3"
		local b1, b2 = string.byte(data, 1), string.byte(data, 2)
		if not isID3 and not (b1 == 255 and b2 and b2 >= 224) then
			error("Google Drive did not return a valid MP3 file.")
		end
		writefile(Music.file, data)
	end)
	Music.busy = false
	if ok then return true end
	return false, tostring(err)
end
function Music.kill()
	if Music.sound then
		pcall(function()
			Music.sound:Stop()
			Music.sound:Destroy()
		end)
		Music.sound = nil
	end
end
-- Stop button: pauses where you are, so Play continues from the same spot
function Music.pause()
	local s = Music.sound
	if s and s.Parent and s.IsPlaying then
		s:Pause()
		return true
	end
	return false
end
function Music.play()
	local current = Music.sound
	if current and current.Parent then
		if current.IsPlaying then return end
		if current.IsPaused then
			current:Resume()
			notify("Resumed")
			return
		end
	end
	if not Music.downloaded() then
		notify("Downloading MP3...")
		local ok, why = Music.download()
		if not ok then
			notify("Download failed: " .. tostring(why):sub(1, 70))
			return
		end
		notify("MP3 downloaded")
	end
	local assetFunction = getcustomasset or getsynasset
	if not assetFunction then
		notify("Local audio is not supported by this executor")
		return
	end
	local ok, asset = pcall(assetFunction, Music.file)
	if not ok or not asset then
		notify("Could not load the local MP3")
		return
	end
	Music.kill()
	local sound = Instance.new("Sound")
	sound.Name = "MT4Music" .. SUFFIX
	sound.SoundId = asset
	sound.Volume = Music.volume
	sound.Looped = false
	sound.Parent = game:GetService("SoundService")
	Music.sound = sound
	sound:Play()
	local started = os.clock()
	while not sound.IsLoaded and os.clock() - started < 20 do task.wait(0.1) end
	if Music.sound ~= sound then return end -- stopped while loading
	if sound.IsLoaded then notify("Playing audio") else notify("Audio failed to load") end
end
Window._onMusicVolume = function(v)
	Music.volume = v
	if Music.sound then Music.sound.Volume = v end
end
Window._musicDownload.Activated:Connect(function()
	notify("Downloading MP3...")
	task.spawn(function()
		local ok, why = Music.download()
		notify(ok and "MP3 downloaded" or ("Download failed: " .. tostring(why):sub(1, 70)))
	end)
end)
Window._musicPlay.Activated:Connect(function() task.spawn(Music.play) end)
Window._musicStop.Activated:Connect(function()
	if Music.pause() then notify("Stopped") end
end)

-- Info (was the Info tab): shown inside the window, in the same area as the buttons/toggles, when the script is first opened
local uiText = THEME.Text
local textTargets = nil
local function showInfoPopup()
	if infoPopupGui and infoPopupGui.Parent then infoPopupGui:Destroy() end
	local box = make("Frame", {
		Name = "InfoPanel",
		Position = UDim2.new(0, 148, 0, 4),
		Size = UDim2.new(1, -156, 1, -12),
		BackgroundColor3 = Color3.fromRGB(20, 21, 34),
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = Window._scroll.Parent,
	})
	infoPopupGui = box
	round(box, 10)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 12), UDim.new(0, 12)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 14), UDim.new(0, 14)
	pad.Parent = box
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = box
	local function line(order, txt, color, height)
		return make("TextLabel", {
			LayoutOrder = order,
			Text = txt,
			Font = Enum.Font.GothamMedium,
			TextSize = 15,
			TextColor3 = color,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, height),
			ZIndex = 6,
			Parent = box,
		})
	end
	local title = line(1, "Info", uiText, 26)
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 20
	line(2, "DISCLAIMER: If anything happens I do not take accountability.", Color3.fromRGB(255, 70, 70), 56)
	line(3, "Update: move some hacks to misc", uiText, 24)
	local discord = make("TextButton", {
		LayoutOrder = 4,
		Text = "Discord: https://discord.gg/mtmodding",
		Font = Enum.Font.GothamMedium,
		TextSize = 14,
		TextColor3 = uiText,
		AutoButtonColor = false,
		BackgroundColor3 = THEME.Panel,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 44),
		ZIndex = 6,
		Parent = box,
	})
	round(discord, 8)
	discord.MouseButton1Click:Connect(function() copy("https://discord.gg/mtmodding") end)
	local okBtn = make("TextButton", {
		LayoutOrder = 5,
		Text = "OK",
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = Color3.new(1, 1, 1),
		AutoButtonColor = false,
		BackgroundColor3 = THEME.Accent,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 44),
		ZIndex = 6,
		Parent = box,
	})
	round(okBtn, 8)
	okBtn.MouseButton1Click:Connect(function() box:Destroy() end)
	textTargets = nil -- re-collect text so the new panel follows the text color setting
end
showInfoPopup()

-- Settings (last tab)
local Settings = Window:AddTab("Settings")
local COLOR_OPTIONS = {
	{ "Red", Color3.fromRGB(255, 60, 60) },
	{ "Orange", Color3.fromRGB(255, 150, 0) },
	{ "Yellow", Color3.fromRGB(255, 235, 0) },
	{ "Green", Color3.fromRGB(60, 220, 60) },
	{ "Cyan", Color3.fromRGB(0, 220, 255) },
	{ "Blue", Color3.fromRGB(50, 110, 255) },
	{ "Purple", Color3.fromRGB(160, 80, 255) },
	{ "Pink", Color3.fromRGB(255, 90, 200) },
	{ "White", Color3.fromRGB(255, 255, 255) },
	{ "Rainbow", nil },
}
local rainbowOn = { border = false, text = false }

local function setBorderColor(c)
	for _, s in ipairs(Window._strokes) do
		if s.Parent then s.Color = c end
	end
end
local function collectText()
	textTargets = {}
	for _, d in ipairs(Window.Gui:GetDescendants()) do
		if (d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox")) and d ~= Window._logo
			and not d:FindFirstChildOfClass("UIGradient") then
			local c = d.TextColor3
			if d:GetAttribute("MT4Text") or c == THEME.Text or c == Color3.new(1, 1, 1) then
				d:SetAttribute("MT4Text", true)
				table.insert(textTargets, d)
			end
		end
	end
end
local function setTextColor(c)
	uiText = c
	if not textTargets then collectText() end
	for _, d in ipairs(textTargets) do
		if d.Parent then d.TextColor3 = c end
	end
end

local savedSet = Config.data.settings
local sliderBorder = Settings:AddColorSlider("Border Color", COLOR_OPTIONS, savedSet.border or 7, function(_, color)
	rainbowOn.border = (color == nil)
	if color then setBorderColor(color) end
end)
local sliderText = Settings:AddColorSlider("Text Color", COLOR_OPTIONS, savedSet.text or 9, function(_, color)
	rainbowOn.text = (color == nil)
	if color then setTextColor(color) end
end)
local sliderLogo = Settings:AddColorSlider("MT4 Text Color", COLOR_OPTIONS, savedSet.logo or 10, function(_, color)
	if color then
		Window._logoGradient.Color = ColorSequence.new(color)
	else
		Window._logoGradient.Color = Window._logoSeq -- the original rainbow
	end
end)
Window:_track(RunService.RenderStepped:Connect(function()
	if not (rainbowOn.border or rainbowOn.text) then return end
	local c = Color3.fromHSV((os.clock() * 0.25) % 1, 1, 1)
	if rainbowOn.border then setBorderColor(c) end
	if rainbowOn.text then setTextColor(c) end
end))

-- Load the saved look and window layout
if savedSet.border then sliderBorder.Set(savedSet.border) end
if savedSet.text then sliderText.Set(savedSet.text) end
if savedSet.logo then sliderLogo.Set(savedSet.logo) end
if Config.data.window then
	pcall(function()
		Window._setLayout(Config.fromTable(Config.data.window.pos), Config.fromTable(Config.data.window.size))
	end)
end

-- Config snapshots (used by Save / Undo Configuration)
local HttpService = game:GetService("HttpService")
local DEFAULT_COLORS = { border = 7, text = 9, logo = 10 }
local HISTORY_MAX = 20

-- Offset extra windows a little so a summoned GUI doesn't hide the one under it
if id > 1 then
	pcall(function()
		local pos, size = Window._getLayout()
		local n = ((id - 2) % 6 + 1) * 28
		Window._setLayout(UDim2.new(pos.X.Scale, pos.X.Offset + n, pos.Y.Scale, pos.Y.Offset + n), size)
	end)
end

-- Reads the current live state (colors, window layout, GUI positions) on top of what was loaded/saved
local function captureData()
	Config.recover(false) -- anything pushed off screen comes back to the middle before it can be saved
	local d = HttpService:JSONDecode(HttpService:JSONEncode(Config.data))
	d.pos = d.pos or {}
	for key, frame in pairs(Config.frames) do
		if frame and frame.Parent then d.pos[key] = Config.udim(frame.Position) end
	end
	local pos, size, collapsed = Window._getLayout()
	if not collapsed then d.window = { pos = Config.udim(pos), size = Config.udim(size) } end
	d.settings = { border = sliderBorder.Index(), text = sliderText.Index(), logo = sliderLogo.Index() }
	return d
end
-- Order-independent text form of a table, so two states can be compared reliably
local function stable(v)
	if type(v) ~= "table" then return tostring(v) end
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = tostring(k) end
	table.sort(keys)
	local out = {}
	for _, k in ipairs(keys) do
		local val = v[k]
		if val == nil then val = v[tonumber(k)] end
		out[#out + 1] = k .. "=" .. stable(val)
	end
	return "{" .. table.concat(out, ",") .. "}"
end
local history = { stable(captureData()) }
local historyData = { captureData() }

-- Puts a snapshot back on screen: colors, window size/position and the other GUI positions
local function applyData(d)
	Config.data = d
	d.pos = d.pos or {}
	d.settings = d.settings or {}
	sliderBorder.Set(d.settings.border or DEFAULT_COLORS.border)
	sliderText.Set(d.settings.text or DEFAULT_COLORS.text)
	sliderLogo.Set(d.settings.logo or DEFAULT_COLORS.logo)
	if d.window then
		pcall(function()
			Window._setLayout(Config.fromTable(d.window.pos), Config.fromTable(d.window.size))
		end)
	end
	for key, frame in pairs(Config.frames) do
		local saved = d.pos[key]
		if saved and frame and frame.Parent then
			pcall(function() frame.Position = Config.fromTable(saved) end)
		end
	end
	Config.recover(false)
end

local function flash(row, text, msg)
	print("[MT4] " .. msg)
	notify(msg)
	if row then
		row.Text = msg
		task.delay(2.5, function()
			if row and row.Parent then row.Text = text end
		end)
	end
end

local saveRow, undoRow
saveRow = Settings:AddButton("Save Configuration", function()
	local okAll, errAll = pcall(function()
		local d = captureData()
		local json = HttpService:JSONEncode(d)
		local written, why = Config.write(json)
		if written then
			Config.data = d
			local snap = stable(d)
			if snap ~= history[#history] then
				table.insert(history, snap)
				table.insert(historyData, d)
				if #history > HISTORY_MAX then
					table.remove(history, 1)
					table.remove(historyData, 1)
				end
			end
			flash(saveRow, "Save Configuration", "Configuration saved")
		else
			if setclipboard then pcall(setclipboard, json) end
			flash(saveRow, "Save Configuration", "Couldn't save: " .. tostring(why):sub(1, 60))
		end
	end)
	if not okAll then
		warn("[MT4] save error: " .. tostring(errAll))
		flash(saveRow, "Save Configuration", "Save error: " .. tostring(errAll):sub(1, 60))
	end
end)

-- Undo Configuration: 1st press drops unsaved changes (back to the last save),
-- each press after that steps back one save and rewrites the file.
undoRow = Settings:AddButton("Undo Configuration", function()
	local okAll, errAll = pcall(function()
		local top = #history
		if stable(captureData()) ~= history[top] then
			applyData(HttpService:JSONDecode(HttpService:JSONEncode(historyData[top])))
			flash(undoRow, "Undo Configuration", "Reverted to last saved configuration")
		elseif top > 1 then
			table.remove(history)
			table.remove(historyData)
			local d = HttpService:JSONDecode(HttpService:JSONEncode(historyData[#historyData]))
			applyData(d)
			local written, why = Config.write(HttpService:JSONEncode(d))
			if written then
				flash(undoRow, "Undo Configuration", "Undid last save (" .. (#history - 1) .. " more)")
			else
				flash(undoRow, "Undo Configuration", "Undone, but couldn't write file: " .. tostring(why):sub(1, 40))
			end
		else
			flash(undoRow, "Undo Configuration", "Nothing to undo")
		end
	end)
	if not okAll then
		warn("[MT4] undo error: " .. tostring(errAll))
		flash(undoRow, "Undo Configuration", "Undo error: " .. tostring(errAll):sub(1, 60))
	end
end)

-- Brings every open GUI (Mini Menu, Spectate/Freecam, Fly, Aimbot, Waypoints) back to the middle of the screen
Settings:AddButton("Reset GUI Positions", function()
	local n = Config.recover(true)
	notify(n > 0 and ("Moved " .. n .. " GUI(s) to the center") or "No other GUIs are open")
end)

Settings:AddButton("Show Info", showInfoPopup)

print("[MT4] window created")
end -- MT4Instance

function launch()
	local existing = ENV.MT4_ACTIVE_GUI
	if existing and existing.Parent then
		notify("MT4 is already open")
		return
	end
	ENV.MT4_ACTIVE_GUI = nil
	local ok, err = pcall(MT4Instance, 1)
	if not ok then
		warn("[MT4] error: " .. tostring(err))
	end
end
launch()
