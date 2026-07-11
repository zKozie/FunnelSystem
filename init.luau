--!strict

-- FunnelSystem facade. Routes to the server authority or the client requester so neither
-- context loads the other's code. init.luau root of FunnelSystem.

local FunnelSystem = {}

-- Static-only type queries: these do not require the modules at runtime, so the client never
-- loads server code and vice versa.
type ServerApi = typeof(require(script.Server))
type ClientApi = typeof(require(script.Client))

-- Initialises and returns the server authority. Call once from a Server Script.
function FunnelSystem.InitServer(): ServerApi
	local FunnelServer = require(script.Server)
	FunnelServer.Init()
	return FunnelServer
end

-- Initialises and returns the client requester. Call once from a LocalScript.
function FunnelSystem.InitClient(): ClientApi
	local FunnelClient = require(script.Client)
	FunnelClient.Init()
	return FunnelClient
end

return FunnelSystem
