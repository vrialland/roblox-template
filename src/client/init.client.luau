--!strict
-- Client entry point

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Strings = require(Shared:WaitForChild("Config"):WaitForChild("Strings"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))

local localPlayer = Players.LocalPlayer
Strings.initFromLocaleId(localPlayer.LocaleId)

local _remotes = Remotes.getClient()

print("[Client] Initialized")
