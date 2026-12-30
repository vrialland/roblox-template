--!strict
-- Starter Jest-Lua integration test verifying the project tree loads inside Roblox Studio

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevPackages = ReplicatedStorage:WaitForChild("DevPackages")
local JestGlobals = require(DevPackages:WaitForChild("JestGlobals"))
local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("Project smoke test", function()
	it("mounts ReplicatedStorage.Shared", function()
		local shared = ReplicatedStorage:WaitForChild("Shared")
		expect(shared).never.toBeNil()
	end)
end)
