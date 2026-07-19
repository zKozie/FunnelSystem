--!strict

--[[
	Creates (server) or resolves (client) the single RemoteEvent FunnelSystem uses.

	Carries two fire-and-forget flows, so there is no RemoteFunction and no second instance:
	  client -> server   a step the client is asking to record (see Client.Step)
	  server -> client   an optional debug echo of a recorded step, printed by the client
	                     console (see the Server's DEBUG_ECHO_TO_CLIENT)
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
