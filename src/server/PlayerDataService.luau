--!strict
-- Starter server-authoritative player profile persistence with session locking,
-- retries, read-only load failure protection, receipt deduplication, and in-memory fallback.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

export type PlayerProfile = {
	version: number,
	processedReceipts: { [string]: number },
}

local DATASTORE_NAME = "PlayerData_V1"
local PROFILE_VERSION = 1
local SAVE_INTERVAL_SECONDS = 60
local DATASTORE_RETRIES = 3
local DATASTORE_RETRY_DELAY = 0.2
local SESSION_LOCK_TTL = 180
local MAX_PROCESSED_RECEIPTS = 60

local PlayerDataService = {}

local dataStore: DataStore? = nil
local warnedUnavailable = false
local serverSessionId = string.format(
	"%s_%d_%d",
	tostring(game.JobId or "local"),
	os.time(),
	math.random(100000, 999999)
)

local sessions: { [Player]: PlayerProfile } = {}
local lockOwned: { [Player]: boolean } = {}
local saveBlocked: { [Player]: boolean } = {}
local initialized = false

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function getStore(): DataStore?
	if dataStore then
		return dataStore
	end
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok and result then
		dataStore = result
		return result
	end
	if not warnedUnavailable then
		warnedUnavailable = true
		warn("[PlayerDataService] DataStore unavailable; running with in-memory session data.")
	end
	return nil
end

local function retryDataStore(label: string, fn: () -> any): (boolean, any)
	local lastResult: any = nil
	for attempt = 1, DATASTORE_RETRIES do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastResult = result
		if attempt < DATASTORE_RETRIES then
			task.wait(DATASTORE_RETRY_DELAY * attempt)
		end
	end
	warn(
		string.format(
			"[PlayerDataService] %s failed after %d attempts: %s",
			label,
			DATASTORE_RETRIES,
			tostring(lastResult)
		)
	)
	return false, lastResult
end

local function playerKey(player: Player): string
	return "player_" .. tostring(player.UserId)
end

local function lockKey(player: Player): string
	return playerKey(player) .. "_lock"
end

local function pruneReceipts(receipts: { [string]: number }): { [string]: number }
	local entries: { { id: string, ts: number } } = {}
	for id, ts in pairs(receipts) do
		if type(id) == "string" and id ~= "" and isFiniteNumber(ts) and ts >= 0 then
			table.insert(entries, { id = id, ts = math.floor(ts) })
		end
	end
	table.sort(entries, function(a, b)
		return a.ts > b.ts
	end)
	local out: { [string]: number } = {}
	local limit = math.min(#entries, MAX_PROCESSED_RECEIPTS)
	for i = 1, limit do
		out[entries[i].id] = entries[i].ts
	end
	return out
end

function PlayerDataService.createDefaultProfile(): PlayerProfile
	return {
		version = PROFILE_VERSION,
		processedReceipts = {},
	}
end

function PlayerDataService.sanitizeProfile(raw: any): PlayerProfile
	local profile = PlayerDataService.createDefaultProfile()
	if type(raw) ~= "table" then
		return profile
	end

	if isFiniteNumber(raw.version) and raw.version >= 1 then
		profile.version = math.floor(raw.version)
	end

	if type(raw.processedReceipts) == "table" then
		profile.processedReceipts = pruneReceipts(raw.processedReceipts)
	end

	return profile
end

function PlayerDataService.hasProcessedReceipt(profile: PlayerProfile, purchaseId: string): boolean
	if type(purchaseId) ~= "string" or purchaseId == "" then
		return false
	end
	return profile.processedReceipts[purchaseId] ~= nil
end

function PlayerDataService.recordProcessedReceipt(
	profile: PlayerProfile,
	purchaseId: string,
	nowUnix: number?
)
	if type(purchaseId) ~= "string" or purchaseId == "" then
		return
	end
	local ts = if isFiniteNumber(nowUnix) then math.floor(nowUnix :: number) else os.time()
	profile.processedReceipts[purchaseId] = ts
	profile.processedReceipts = pruneReceipts(profile.processedReceipts)
end

local function acquireLock(player: Player, store: DataStore): boolean
	local now = os.time()
	local ok, result = retryDataStore("AcquireSessionLock", function()
		return store:UpdateAsync(lockKey(player), function(old: any)
			if type(old) == "table" and old.sessionId ~= serverSessionId then
				local expiresAt = old.expiresAt
				if isFiniteNumber(expiresAt) and expiresAt > now then
					return nil
				end
			end
			return {
				sessionId = serverSessionId,
				expiresAt = now + SESSION_LOCK_TTL,
			}
		end)
	end)
	if ok and type(result) == "table" and result.sessionId == serverSessionId then
		lockOwned[player] = true
		return true
	end
	return false
end

local function releaseLock(player: Player, store: DataStore)
	if not lockOwned[player] then
		return
	end
	lockOwned[player] = nil
	retryDataStore("ReleaseSessionLock", function()
		return store:UpdateAsync(lockKey(player), function(old: any)
			if type(old) == "table" and old.sessionId == serverSessionId then
				return {
					sessionId = "",
					expiresAt = 0,
				}
			end
			return nil
		end)
	end)
end

function PlayerDataService.getProfile(player: Player): PlayerProfile?
	return sessions[player]
end

function PlayerDataService.isSaveBlocked(player: Player): boolean
	return saveBlocked[player] == true
end

function PlayerDataService.loadPlayer(player: Player): PlayerProfile
	local store = getStore()
	if not store then
		local profile = PlayerDataService.createDefaultProfile()
		sessions[player] = profile
		saveBlocked[player] = false
		return profile
	end

	local gotLock = acquireLock(player, store)
	if not gotLock then
		warn(
			string.format(
				"[PlayerDataService] Could not acquire session lock for %s; loading read-only.",
				player.Name
			)
		)
	end

	local ok, raw = retryDataStore("LoadProfile", function()
		return store:GetAsync(playerKey(player))
	end)

	local profile: PlayerProfile
	if ok then
		profile = PlayerDataService.sanitizeProfile(raw)
		saveBlocked[player] = not gotLock
	else
		-- Never overwrite cloud data with defaults when GetAsync fails.
		profile = PlayerDataService.createDefaultProfile()
		saveBlocked[player] = true
		if gotLock then
			releaseLock(player, store)
		end
		warn(
			string.format(
				"[PlayerDataService] Load failed for %s; session is read-only to prevent data loss.",
				player.Name
			)
		)
	end

	sessions[player] = profile
	return profile
end

function PlayerDataService.savePlayer(player: Player, shouldReleaseLock: boolean?): boolean
	local profile = sessions[player]
	if not profile then
		return false
	end
	local store = getStore()
	if not store then
		return true
	end
	if saveBlocked[player] then
		return false
	end

	if not acquireLock(player, store) then
		saveBlocked[player] = true
		warn(
			string.format(
				"[PlayerDataService] Lost session lock for %s; skipping save to prevent overwrite.",
				player.Name
			)
		)
		return false
	end

	local snapshot = PlayerDataService.sanitizeProfile(profile)
	local ok = retryDataStore("SaveProfile", function()
		return store:UpdateAsync(playerKey(player), function()
			return snapshot
		end)
	end)

	if shouldReleaseLock then
		releaseLock(player, store)
	end

	return ok
end

function PlayerDataService.clearPlayer(player: Player)
	sessions[player] = nil
	lockOwned[player] = nil
	saveBlocked[player] = nil
end

function PlayerDataService.init()
	if initialized then
		return
	end
	initialized = true

	Players.PlayerAdded:Connect(function(player)
		PlayerDataService.loadPlayer(player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		PlayerDataService.savePlayer(player, true)
		PlayerDataService.clearPlayer(player)
	end)

	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(function()
			PlayerDataService.loadPlayer(player)
		end)
	end

	task.spawn(function()
		while true do
			task.wait(SAVE_INTERVAL_SECONDS)
			for _, player in ipairs(Players:GetPlayers()) do
				if sessions[player] then
					PlayerDataService.savePlayer(player, false)
				end
			end
		end
	end)

	game:BindToClose(function()
		for _, player in ipairs(Players:GetPlayers()) do
			if sessions[player] then
				PlayerDataService.savePlayer(player, true)
			end
		end
	end)
end

return PlayerDataService
