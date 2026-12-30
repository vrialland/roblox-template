--!strict
-- Lightweight Lune unit test runner and virtual Roblox DataModel harness

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local harness = {}
harness.Enum = roblox.Enum

type TestCase = {
	name: string,
	fn: () -> (),
}

local suites: { { name: string, tests: { TestCase } } } = {}
local currentSuite: { name: string, tests: { TestCase } }? = nil

function harness.reset()
	suites = {}
	currentSuite = nil
end

function harness.describe(name: string, fn: () -> ())
	local suite = { name = name, tests = {} :: { TestCase } }
	table.insert(suites, suite)
	local prev = currentSuite
	currentSuite = suite
	local ok, err = pcall(fn)
	currentSuite = prev
	if not ok then
		table.insert(suite.tests, {
			name = "(suite setup)",
			fn = function()
				error(err, 0)
			end,
		})
	end
end

function harness.it(name: string, fn: () -> ())
	if not currentSuite then
		harness.describe("default", function()
			table.insert((currentSuite :: any).tests, { name = name, fn = fn })
		end)
		return
	end
	table.insert(currentSuite.tests, { name = name, fn = fn })
end

local function deepEqual(a: any, b: any): boolean
	if a == b then
		return true
	end
	if type(a) ~= type(b) or type(a) ~= "table" then
		return false
	end
	for k, v in pairs(a) do
		if not deepEqual(v, b[k]) then
			return false
		end
	end
	for k in pairs(b) do
		if a[k] == nil then
			return false
		end
	end
	return true
end

function harness.expect(actual: any)
	local api = {}

	function api.toBe(expected: any)
		if actual ~= expected then
			error(string.format("expected %s, got %s", tostring(expected), tostring(actual)), 2)
		end
	end

	function api.toEqual(expected: any)
		if not deepEqual(actual, expected) then
			error(string.format("expected deep equal to %s, got %s", tostring(expected), tostring(actual)), 2)
		end
	end

	function api.toBeNil()
		if actual ~= nil then
			error(string.format("expected nil, got %s", tostring(actual)), 2)
		end
	end

	function api.toBeTruthy()
		if not actual then
			error(string.format("expected truthy value, got %s", tostring(actual)), 2)
		end
	end

	function api.toBeFalsy()
		if actual then
			error(string.format("expected falsy value, got %s", tostring(actual)), 2)
		end
	end

	function api.toContain(needle: any)
		if type(actual) == "string" then
			if not string.find(actual, tostring(needle), 1, true) then
				error(string.format("expected string %q to contain %q", actual, tostring(needle)), 2)
			end
			return
		end
		if type(actual) == "table" then
			for _, v in ipairs(actual) do
				if deepEqual(v, needle) then
					return
				end
			end
			error(string.format("expected table to contain %s", tostring(needle)), 2)
		end
		error(string.format("toContain unsupported for type %s", type(actual)), 2)
	end

	function api.toBeCloseTo(expected: number, precision: number?)
		local tol = 10 ^ (-(precision or 2))
		if type(actual) ~= "number" or math.abs(actual - expected) > tol then
			error(string.format("expected %s to be within %g of %s", tostring(actual), tol, tostring(expected)), 2)
		end
	end

	function api.toThrow(pattern: string?)
		if type(actual) ~= "function" then
			error("expect(fn).toThrow() requires a function", 2)
		end
		local ok, err = pcall(actual)
		if ok then
			error("expected function to throw, but it succeeded", 2)
		end
		if pattern and not string.find(tostring(err), pattern, 1, true) then
			error(string.format("expected error %q to contain %q", tostring(err), pattern), 2)
		end
	end

	return api
end

function harness.runAll(): (number, number)
	local passed = 0
	local failed = 0
	for _, suite in ipairs(suites) do
		print(string.format("\n%s", suite.name))
		for _, tc in ipairs(suite.tests) do
			local ok, err = pcall(tc.fn)
			if ok then
				passed += 1
				print(string.format("  [PASS] %s", tc.name))
			else
				failed += 1
				print(string.format("  [FAIL] %s\n         %s", tc.name, tostring(err)))
			end
		end
	end
	return passed, failed
end

-- Deterministic LCG-based Random shim matching Roblox's Random interface
local function makeRandom(seed: number?)
	local state = math.floor(seed or 123456789) % 2147483647
	if state <= 0 then
		state = 123456789
	end
	local function nextFloat(): number
		state = (state * 48271) % 2147483647
		return (state - 1) / 2147483646
	end
	return {
		NextNumber = function(_self: any, minVal: number?, maxVal: number?): number
			local r = nextFloat()
			if minVal ~= nil and maxVal ~= nil then
				return minVal + r * (maxVal - minVal)
			end
			return r
		end,
		NextInteger = function(_self: any, minVal: number, maxVal: number): number
			local r = nextFloat()
			return minVal + math.floor(r * (maxVal - minVal + 1))
		end,
	}
end

local function makeSignal()
	local listeners: { (...any) -> () } = {}
	return {
		Connect = function(_self: any, fn: (...any) -> ())
			table.insert(listeners, fn)
			return {
				Disconnect = function()
					for idx, l in ipairs(listeners) do
						if l == fn then
							table.remove(listeners, idx)
							break
						end
					end
				end,
			}
		end,
		Fire = function(_self: any, ...: any)
			for _, fn in ipairs(listeners) do
				fn(...)
			end
		end,
	}
end

-- Mock Instance tree node
local NodeMT = {}
NodeMT.__index = function(self: any, key: any)
	local method = rawget(NodeMT, key)
	if method ~= nil then
		return method
	end
	local children = rawget(self, "_children")
	if children then
		return children[key]
	end
	return nil
end

function NodeMT.FindFirstChild(self: any, name: string): any
	return self._children[name]
end

function NodeMT.WaitForChild(self: any, name: string): any
	local child = self._children[name]
	if not child then
		error(string.format("WaitForChild('%s') missing under '%s'", name, self.Name), 2)
	end
	return child
end

function NodeMT.GetChildren(self: any): { any }
	local out = {}
	for _, name in ipairs(self._childOrder) do
		table.insert(out, self._children[name])
	end
	return out
end

function NodeMT.IsA(self: any, className: string): boolean
	if self.ClassName == className then
		return true
	end
	return className == "Instance"
end

local function newNode(name: string, className: string, parent: any?): any
	local node = setmetatable({
		Name = name,
		ClassName = className,
		Parent = parent,
		_children = {},
		_childOrder = {},
		_source = nil :: string?,
		_jsonData = nil :: any,
		_loader = nil :: (() -> any)?,
	}, NodeMT)
	if parent then
		if not parent._children[name] then
			table.insert(parent._childOrder, name)
		end
		parent._children[name] = node
	end
	return node
end

local function mountDirectory(fsPath: string, parentNode: any)
	if not fs.isDir(fsPath) then
		return
	end
	local entries = fs.readDir(fsPath)
	table.sort(entries)
	for _, entry in ipairs(entries) do
		local fullPath = fsPath .. "/" .. entry
		if fs.isDir(fullPath) then
			local initFile = fullPath .. "/init.luau"
			if fs.isFile(initFile) then
				local mod = newNode(entry, "ModuleScript", parentNode)
				mod._source = fs.readFile(initFile)
				mod._fsPath = initFile
				mountDirectory(fullPath, mod)
			else
				local folder = newNode(entry, "Folder", parentNode)
				mountDirectory(fullPath, folder)
			end
		elseif string.sub(entry, -5) == ".luau" then
			local baseName = string.sub(entry, 1, -6)
			if baseName ~= "init" then
				local mod = newNode(baseName, "ModuleScript", parentNode)
				mod._source = fs.readFile(fullPath)
				mod._fsPath = fullPath
			end
		elseif string.sub(entry, -5) == ".json" then
			if not string.match(entry, "%.model%.json$")
				and not string.match(entry, "%.project%.json$")
				and not string.match(entry, "%.meta%.json$")
			then
				local baseName = string.sub(entry, 1, -6)
				local mod = newNode(baseName, "ModuleScript", parentNode)
				mod._jsonData = serde.decode("json", fs.readFile(fullPath))
				mod._fsPath = fullPath
			end
		end
	end
end

function harness.makeFakeDataStore()
	local store: any = {
		data = {},
		getCalls = 0,
		updateCalls = 0,
		failGets = 0,
		failUpdates = 0,
		updateKeys = {},
	}
	function store:GetAsync(key: string)
		self.getCalls += 1
		if self.failGets > 0 then
			self.failGets -= 1
			error("simulated GetAsync failure", 0)
		end
		return self.data[key]
	end
	function store:UpdateAsync(key: string, transform: (any) -> any)
		self.updateCalls += 1
		table.insert(self.updateKeys, key)
		if self.failUpdates > 0 then
			self.failUpdates -= 1
			error("simulated UpdateAsync failure", 0)
		end
		local newValue = transform(self.data[key])
		if newValue ~= nil then
			self.data[key] = newValue
		end
		return newValue
	end
	return store
end

function harness.createTestEnv(options: { [string]: any }?)
	options = options or {}
	local warnings: { string } = {}
	local playersList: { any } = {}
	local bindToCloseFns: { () -> () } = {}

	local dataModel = newNode("Game", "DataModel", nil)
	local replicatedStorage = newNode("ReplicatedStorage", "ReplicatedStorage", dataModel)
	local sharedFolder = newNode("Shared", "Folder", replicatedStorage)
	mountDirectory("src/shared", sharedFolder)

	local serverScriptService = newNode("ServerScriptService", "ServerScriptService", dataModel)
	local serverFolder = newNode("Server", "Folder", serverScriptService)
	mountDirectory("src/server", serverFolder)

	local httpService = {
		JSONDecode = function(_self: any, text: string)
			return serde.decode("json", text)
		end,
		JSONEncode = function(_self: any, value: any)
			return serde.encode("json", value)
		end,
	}

	local dataStoreService = {
		GetDataStore = function(_self: any, _name: string)
			if options.dataStore then
				return options.dataStore
			end
			error("DataStoreService unavailable in Lune unit tests")
		end,
	}

	local runService = {
		IsStudio = function(_self: any): boolean
			return options.isStudio ~= false
		end,
		IsServer = function(_self: any): boolean
			return true
		end,
		IsClient = function(_self: any): boolean
			return false
		end,
	}

	local playersService = {
		PlayerAdded = makeSignal(),
		PlayerRemoving = makeSignal(),
		GetPlayers = function(_self: any)
			return playersList
		end,
		GetPlayerByUserId = function(_self: any, userId: number)
			for _, p in ipairs(playersList) do
				if p.UserId == userId then
					return p
				end
			end
			return nil
		end,
	}

	local marketplaceService = options.marketplaceService or {
		ProcessReceipt = nil :: any,
	}

	local services: { [string]: any } = {
		ReplicatedStorage = replicatedStorage,
		ServerScriptService = serverScriptService,
		HttpService = httpService,
		DataStoreService = dataStoreService,
		MarketplaceService = marketplaceService,
		RunService = runService,
		Players = playersService,
	}

	local fakeGame = {
		JobId = "lune-test",
		CreatorId = if options.creatorId ~= nil then options.creatorId else 1,
		CreatorType = options.creatorType or roblox.Enum.CreatorType.User,
		GetService = function(_self: any, name: string)
			local svc = services[name]
			if not svc then
				error(string.format("Service '%s' is not mocked in Lune harness", name), 2)
			end
			return svc
		end,
		BindToClose = function(_self: any, fn: () -> ())
			table.insert(bindToCloseFns, fn)
		end,
	}

	local fakeTask = {
		spawn = function(fn: () -> ())
			if options.immediateTasks then
				fn()
			end
			-- No-op by default in unit tests so infinite tick/save loops never hang
		end,
		wait = function(_secs: number?)
			return 0
		end,
		delay = function(_secs: number, _fn: () -> ())
			return nil
		end,
	}

	local moduleCache: { [any]: any } = {}
	local loading: { [any]: boolean } = {}

	local function requireNode(node: any): any
		if type(node) ~= "table" or not node.IsA or not node:IsA("ModuleScript") then
			error("require() expected a mock ModuleScript node, got " .. tostring(node), 2)
		end
		if moduleCache[node] ~= nil then
			return moduleCache[node]
		end
		if node._jsonData ~= nil then
			moduleCache[node] = node._jsonData
			return node._jsonData
		end
		if node._loader ~= nil then
			local value = node._loader()
			moduleCache[node] = value
			return value
		end
		if loading[node] then
			error("Circular require detected for " .. tostring(node.Name), 2)
		end
		loading[node] = true

		local env = {
			game = fakeGame,
			script = node,
			Color3 = roblox.Color3,
			Vector3 = roblox.Vector3,
			CFrame = roblox.CFrame,
			Enum = roblox.Enum,
			Random = { new = makeRandom },
			task = fakeTask,
			warn = function(...: any)
				local parts = {}
				for i = 1, select("#", ...) do
					table.insert(parts, tostring(select(i, ...)))
				end
				table.insert(warnings, table.concat(parts, " "))
			end,
			require = requireNode,
		}

		local chunk = luau.load(node._source :: string, {
			debugName = node._fsPath or node.Name,
			environment = env,
			injectGlobals = true,
		})
		local ok, result = pcall(chunk)
		loading[node] = nil
		if not ok then
			error(result, 0)
		end
		moduleCache[node] = result
		return result
	end

	return {
		game = fakeGame,
		ReplicatedStorage = replicatedStorage,
		Shared = sharedFolder,
		Server = serverFolder,
		Players = playersService,
		warnings = warnings,
		bindToCloseFns = bindToCloseFns,
		runBindToClose = function()
			for _, fn in ipairs(bindToCloseFns) do
				fn()
			end
		end,
		newNode = newNode,
		require = requireNode,
		makeMockFolder = function(name: string)
			return newNode(name, "Folder", nil)
		end,
		makeMockModule = function(name: string, parent: any, valueOrLoader: any)
			local mod = newNode(name, "ModuleScript", parent)
			if type(valueOrLoader) == "function" then
				mod._loader = valueOrLoader
			else
				mod._jsonData = valueOrLoader
			end
			return mod
		end,
		makePlayer = function(userId: number, name: string?)
			local p = { UserId = userId, Name = name or ("Player" .. tostring(userId)) }
			table.insert(playersList, p)
			return p
		end,
		Color3 = roblox.Color3,
		Vector3 = roblox.Vector3,
		CFrame = roblox.CFrame,
		Enum = roblox.Enum,
		Random = { new = makeRandom },
	}
end

return harness
