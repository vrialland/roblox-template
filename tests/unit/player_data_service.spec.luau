--!nonstrict
-- Unit tests for src/server/PlayerDataService.luau

describe("PlayerDataService", function()
	it("creates clean default profiles and falls back to in-memory storage", function()
		local env = harness.createTestEnv()
		local PlayerDataService = env.require(env.Server.PlayerDataService)

		local defaults = PlayerDataService.createDefaultProfile()
		expect(defaults.version).toBe(1)
		expect(defaults.processedReceipts).toEqual({})

		local player = env.makePlayer(101, "Alice")
		local loaded = PlayerDataService.loadPlayer(player)
		expect(loaded.version).toBe(1)
		expect(PlayerDataService.isSaveBlocked(player)).toBe(false)
		expect(PlayerDataService.savePlayer(player, true)).toBe(true)
		expect(#env.warnings > 0).toBeTruthy()
		PlayerDataService.clearPlayer(player)
	end)

	it("sanitizes corrupted data and guards non-finite numbers", function()
		local env = harness.createTestEnv()
		local PlayerDataService = env.require(env.Server.PlayerDataService)

		local sanitized = PlayerDataService.sanitizeProfile({
			version = 0 / 0,
			processedReceipts = {
				good_1 = 100.9,
				bad_nan = 0 / 0,
				bad_inf = math.huge,
				bad_neg = -5,
				[""] = 10,
			},
		})

		expect(sanitized.version).toBe(1)
		expect(sanitized.processedReceipts.good_1).toBe(100)
		expect(sanitized.processedReceipts.bad_nan).toBeNil()
		expect(sanitized.processedReceipts.bad_inf).toBeNil()
		expect(sanitized.processedReceipts.bad_neg).toBeNil()
	end)

	it("acquires session lock, retries transient errors, saves, and releases on leave", function()
		local store = harness.makeFakeDataStore()
		store.failGets = 1
		store.failUpdates = 1
		local env = harness.createTestEnv({ dataStore = store })
		local PlayerDataService = env.require(env.Server.PlayerDataService)

		local player = env.makePlayer(202, "Bob")
		local profile = PlayerDataService.loadPlayer(player)
		expect(PlayerDataService.isSaveBlocked(player)).toBe(false)

		PlayerDataService.recordProcessedReceipt(profile, "rcpt_1", 1000)
		expect(PlayerDataService.hasProcessedReceipt(profile, "rcpt_1")).toBe(true)
		expect(PlayerDataService.savePlayer(player, false)).toBe(true)
		expect(store.data["player_202"].processedReceipts.rcpt_1).toBe(1000)
		expect(store.data["player_202_lock"].expiresAt > 0).toBe(true)

		expect(PlayerDataService.savePlayer(player, true)).toBe(true)
		expect(store.data["player_202_lock"].expiresAt).toBe(0)
		PlayerDataService.clearPlayer(player)
	end)

	it("stays read-only when GetAsync fails so defaults never overwrite cloud state", function()
		local store = harness.makeFakeDataStore()
		store.data["player_303"] = {
			version = 1,
			processedReceipts = { existing = 500 },
		}
		store.failGets = 10
		local env = harness.createTestEnv({ dataStore = store })
		local PlayerDataService = env.require(env.Server.PlayerDataService)

		local player = env.makePlayer(303, "Carol")
		PlayerDataService.loadPlayer(player)
		expect(PlayerDataService.isSaveBlocked(player)).toBe(true)
		expect(PlayerDataService.savePlayer(player, true)).toBe(false)
		expect(store.data["player_303"].processedReceipts.existing).toBe(500)
		PlayerDataService.clearPlayer(player)
	end)

	it("stays read-only when another live session holds the lock", function()
		local store = harness.makeFakeDataStore()
		store.data["player_404_lock"] = {
			sessionId = "foreign_server_session",
			expiresAt = os.time() + 120,
		}
		store.data["player_404"] = {
			version = 1,
			processedReceipts = { remote = 777 },
		}
		local env = harness.createTestEnv({ dataStore = store })
		local PlayerDataService = env.require(env.Server.PlayerDataService)

		local player = env.makePlayer(404, "Dave")
		local profile = PlayerDataService.loadPlayer(player)
		expect(PlayerDataService.isSaveBlocked(player)).toBe(true)
		expect(profile.processedReceipts.remote).toBe(777)
		expect(PlayerDataService.savePlayer(player, true)).toBe(false)
		expect(store.data["player_404_lock"].sessionId).toBe("foreign_server_session")
		PlayerDataService.clearPlayer(player)
	end)

	it("caps processedReceipts at 60 keeping the most recent entries", function()
		local env = harness.createTestEnv()
		local PlayerDataService = env.require(env.Server.PlayerDataService)

		local profile = PlayerDataService.createDefaultProfile()
		for i = 1, 70 do
			PlayerDataService.recordProcessedReceipt(profile, "rcpt_" .. tostring(i), i)
		end

		local count = 0
		for _ in pairs(profile.processedReceipts) do
			count += 1
		end
		expect(count).toBe(60)
		expect(PlayerDataService.hasProcessedReceipt(profile, "rcpt_70")).toBe(true)
		expect(PlayerDataService.hasProcessedReceipt(profile, "rcpt_1")).toBe(false)
	end)
end)
