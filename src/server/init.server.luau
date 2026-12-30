--!strict
-- Server entry point

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local PlayerDataService = require(script:WaitForChild("PlayerDataService"))

local remotes = Remotes.initServer()
PlayerDataService.init()

remotes.GetState.OnServerInvoke = function(player: Player)
	return PlayerDataService.getProfile(player)
end

print("[Server] Initialized")
