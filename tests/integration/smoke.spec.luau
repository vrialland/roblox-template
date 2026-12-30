--!strict
-- Starter Jest-Lua integration test verifying the project tree and core modules load inside Roblox Studio

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevPackages = ReplicatedStorage:WaitForChild("DevPackages")
local JestGlobals = require(DevPackages:WaitForChild("JestGlobals"))
local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("Project smoke test", function()
	it("mounts ReplicatedStorage.Shared with core starter modules", function()
		local shared = ReplicatedStorage:WaitForChild("Shared")
		local Strings = require(shared:WaitForChild("Config"):WaitForChild("Strings"))
		local Remotes = require(shared:WaitForChild("Net"):WaitForChild("Remotes"))
		expect(Strings.t("ui.close")).toBe("Close")
		expect(Remotes.initServer).never.toBeNil()
	end)
end)
