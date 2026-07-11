--!strict

--[[
	FunnelSystem client requester. Sends a step to the server, which revalidates it and is the
	only side that talks to AnalyticsService -- Roblox rejects analytics sent from a client.

	init.luau root of Client: required as require(script.Client), never script.Client.init.
]]

local FunnelIndex = require(script.Parent.Shared.FunnelIndex)
local Net = require(script.Parent.Shared.Net)
local Types = require(script.Parent.Shared.Types)

local FunnelClient = {}

local stepRemote: RemoteEvent? = nil

-- Resolves the remote. Call once from a LocalScript.
function FunnelClient.Init(): ()
	stepRemote = Net.Wait()
end

-- Sends one step of a funnel. The funnel must declare AllowClientSteps or the server rejects
-- it. The checks here only fail fast during development and save a wasted round trip -- they
-- are not a security boundary, and the server trusts none of these arguments.
function FunnelClient.Step(funnelName: string, stepName: string, customFields: Types.CustomFieldValues?): ()
	local remote = stepRemote
	assert(remote, "[FunnelSystem] Step called before InitClient.")

	local definition = FunnelIndex[funnelName]
	if not definition then
		warn(`[FunnelSystem] No funnel named "{funnelName}".`)
		return
	end

	if not table.find(definition.Steps, stepName) then
		warn(`[FunnelSystem] Funnel "{funnelName}" has no step "{stepName}".`)
		return
	end

	remote:FireServer(funnelName, stepName, customFields)
end

return FunnelClient
