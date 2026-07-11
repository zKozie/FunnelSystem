--!strict

--[[
	Creates (server) or resolves (client) the single RemoteEvent FunnelSystem uses.

	Client -> server only. A step is fire-and-forget and nothing is ever pushed down, so
	there is no RemoteFunction and no second instance.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local REMOTE_NAME = "FunnelStep"

local Net = {}

-- Creates the RemoteEvent. Server only, called once from Server.Init.
function Net.Create(): RemoteEvent
	local existing = ReplicatedStorage:FindFirstChild(REMOTE_NAME)
	if existing then
		return existing :: RemoteEvent
	end

	local remote = Instance.new("RemoteEvent")
	remote.Name = REMOTE_NAME
	remote.Parent = ReplicatedStorage
	return remote
end

-- Yields until the server has created the RemoteEvent. Client only.
function Net.Wait(): RemoteEvent
	return ReplicatedStorage:WaitForChild(REMOTE_NAME) :: RemoteEvent
end

return Net
