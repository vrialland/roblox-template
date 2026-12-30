--!strict
-- Jest-Lua runner for Roblox Studio and run-in-roblox

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevPackages = ReplicatedStorage:WaitForChild("DevPackages")
local TestsFolder = ReplicatedStorage:WaitForChild("Tests")
local runCLI = require(DevPackages:WaitForChild("Jest")).runCLI

local processServiceExists, ProcessService = pcall(function()
	return game:GetService("ProcessService")
end)

local status, result = runCLI(TestsFolder, {
	verbose = true,
	ci = false,
}, { TestsFolder }):awaitStatus()

if status == "Rejected" then
	warn("[Jest] Test run rejected:", result)
	if processServiceExists then
		ProcessService:ExitAsync(1)
	end
	return nil
end

local passed = status == "Resolved"
	and result.results.numFailedTestSuites == 0
	and result.results.numFailedTests == 0

print(
	string.format(
		"[Jest] %s (%d passed, %d failed)",
		if passed then "PASSED" else "FAILED",
		result.results.numPassedTests,
		result.results.numFailedTests
	)
)

if processServiceExists then
	ProcessService:ExitAsync(if passed then 0 else 1)
end

return nil
