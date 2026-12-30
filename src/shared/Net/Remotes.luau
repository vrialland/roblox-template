--!strict
-- Centralized RemoteFunction and RemoteEvent registry shared by server and client

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FOLDER_NAME = "Remotes"

local FUNCTION_NAMES: { string } = {
	"GetState",
}

local EVENT_NAMES: { string } = {
	"StateSync",
}

export type RemotesBundle = {
	Folder: Folder,
	GetState: RemoteFunction,
	StateSync: RemoteEvent,
}

local Remotes = {}

local cached: RemotesBundle? = nil

function Remotes.initServer(): RemotesBundle
	if cached then
		return cached
	end

	local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	local folder: Folder
	if existing and existing:IsA("Folder") then
		folder = existing
	else
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end

	local map: { [string]: Instance } = { Folder = folder }

	for _, name in ipairs(FUNCTION_NAMES) do
		local found = folder:FindFirstChild(name)
		if found and found:IsA("RemoteFunction") then
			map[name] = found
		else
			local rf = Instance.new("RemoteFunction")
			rf.Name = name
			rf.Parent = folder
			map[name] = rf
		end
	end

	for _, name in ipairs(EVENT_NAMES) do
		local found = folder:FindFirstChild(name)
		if found and found:IsA("RemoteEvent") then
			map[name] = found
		else
			local re = Instance.new("RemoteEvent")
			re.Name = name
			re.Parent = folder
			map[name] = re
		end
	end

	local bundle = (map :: any) :: RemotesBundle
	cached = bundle
	return bundle
end

function Remotes.getClient(): RemotesBundle
	if cached then
		return cached
	end

	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
	local map: { [string]: Instance } = { Folder = folder }

	for _, name in ipairs(FUNCTION_NAMES) do
		map[name] = folder:WaitForChild(name)
	end

	for _, name in ipairs(EVENT_NAMES) do
		map[name] = folder:WaitForChild(name)
	end

	local bundle = (map :: any) :: RemotesBundle
	cached = bundle
	return bundle
end

return Remotes
