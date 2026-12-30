--!strict
-- Reusable UI helpers: palette, responsive scaling, scroll restore, and scrollbar-safe responsive grids

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Theme = {}

local scrollRestoreTokens: { [ScrollingFrame]: number } = {}

Theme.SCROLLBAR_COLOR = Color3.fromRGB(132, 142, 170)
Theme.SCROLLBAR_THICKNESS = 8

Theme.COLORS = {
	CardBg = Color3.fromRGB(255, 255, 255),
	SubtleBg = Color3.fromRGB(242, 244, 250),
	Border = Color3.fromRGB(218, 224, 238),
	TextDark = Color3.fromRGB(48, 54, 74),
	TextMuted = Color3.fromRGB(112, 120, 142),
	Accent = Color3.fromRGB(98, 178, 255),
	Success = Color3.fromRGB(84, 206, 168),
	Warning = Color3.fromRGB(255, 198, 62),
	Danger = Color3.fromRGB(255, 108, 124),
}

function Theme.isTouchDevice(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

function Theme.getViewportSize(): Vector2
	local cam = Workspace.CurrentCamera
	if cam then
		return cam.ViewportSize
	end
	return Vector2.new(1280, 720)
end

function Theme.computeResponsiveScale(vp: Vector2?): number
	local size = vp or Theme.getViewportSize()
	if size.X <= 0 or size.Y <= 0 then
		return 1
	end
	return math.clamp(math.min(size.X / 1060, size.Y / 580), 0.65, 1.0)
end

function Theme.attachResponsiveScale(target: GuiObject): UIScale
	local existing = target:FindFirstChild("ResponsiveScale") :: UIScale?
	local uiScale = existing or Instance.new("UIScale")
	uiScale.Name = "ResponsiveScale"
	uiScale.Parent = target

	local sizeConn: RBXScriptConnection? = nil
	local function apply()
		uiScale.Scale = Theme.computeResponsiveScale()
	end
	local function bindCamera()
		if sizeConn then
			sizeConn:Disconnect()
			sizeConn = nil
		end
		local cam = Workspace.CurrentCamera
		if cam then
			sizeConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(apply)
		end
		apply()
	end

	bindCamera()
	local camConn = Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCamera)
	target.Destroying:Connect(function()
		camConn:Disconnect()
		if sizeConn then
			sizeConn:Disconnect()
		end
	end)

	return uiScale
end

function Theme.addCorner(inst: GuiObject, radius: number): UICorner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = inst
	return corner
end

function Theme.addStroke(inst: GuiObject, color: Color3, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = inst
	return stroke
end

function Theme.addPadding(inst: GuiObject, px: number, py: number?): UIPadding
	local pad = Instance.new("UIPadding")
	local y = py or px
	pad.PaddingLeft = UDim.new(0, px)
	pad.PaddingRight = UDim.new(0, px)
	pad.PaddingTop = UDim.new(0, y)
	pad.PaddingBottom = UDim.new(0, y)
	pad.Parent = inst
	return pad
end

function Theme.styleScrollbar(scroll: ScrollingFrame): ()
	scroll.ScrollBarThickness = Theme.SCROLLBAR_THICKNESS
	scroll.ScrollBarImageColor3 = Theme.SCROLLBAR_COLOR
	scroll.ScrollBarImageTransparency = 0
	scroll.VerticalScrollBarInset = Enum.ScrollBarInset.Always
end

-- Returns the vertical scrollbar width that overlaps a child's scaled width inside a ScrollingFrame.
-- Child scale sizing ignores VerticalScrollBarInset, so responsive grids must subtract it.
local function getAncestorScrollbarWidth(frame: GuiObject): number
	local node: Instance? = frame.Parent
	while node do
		if node:IsA("ScrollingFrame") then
			local isVertical = node.ScrollingDirection ~= Enum.ScrollingDirection.X
			if isVertical and node.ScrollBarThickness > 0 and node.VerticalScrollBarInset ~= Enum.ScrollBarInset.None then
				return node.ScrollBarThickness
			end
			return 0
		end
		node = node.Parent
	end
	return 0
end

-- Captures a ScrollingFrame's CanvasPosition and returns a restore callback to invoke after rebuilding children.
-- AutomaticCanvasSize recomputes on the next layout frame, so waiting two frames prevents clamping back to 0.
function Theme.captureScrollRestore(scroll: ScrollingFrame): () -> ()
	local saved = scroll.CanvasPosition
	local token = (scrollRestoreTokens[scroll] or 0) + 1
	scrollRestoreTokens[scroll] = token
	return function()
		if saved.Y <= 0 then
			return
		end
		scroll.CanvasPosition = saved
		task.spawn(function()
			RunService.RenderStepped:Wait()
			RunService.RenderStepped:Wait()
			if scrollRestoreTokens[scroll] ~= token or scroll.Parent == nil then
				return
			end
			scroll.CanvasPosition = saved
		end)
	end
end

-- Jumps a ScrollingFrame back to the top and cancels any pending scroll restore.
function Theme.resetScroll(scroll: ScrollingFrame): ()
	scrollRestoreTokens[scroll] = (scrollRestoreTokens[scroll] or 0) + 1
	scroll.CanvasPosition = Vector2.zero
end

-- Grid whose cells stretch to fill the available width with as many columns as fit.
function Theme.addResponsiveGrid(parentFrame: Frame, minCellW: number, cellH: number, padX: number): ()
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding = UDim2.fromOffset(padX, 10)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = parentFrame

	local function resizeGrid()
		local availW = parentFrame.AbsoluteSize.X - getAncestorScrollbarWidth(parentFrame)
		if availW <= 0 then
			availW = 640
		end
		local cols = math.max(1, math.floor((availW + padX) / (minCellW + padX)))
		local cellW = math.max(minCellW, math.floor((availW - padX * (cols - 1)) / cols))
		grid.CellSize = UDim2.fromOffset(cellW, cellH)
	end

	resizeGrid()
	parentFrame:GetPropertyChangedSignal("AbsoluteSize"):Connect(resizeGrid)
end

return Theme
