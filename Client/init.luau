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

-- Resolves the remote. Call once from a LocalScript. Step resolves it lazily anyway, so no
-- caller has to wait on this.
function FunnelClient.Init(): ()
	local remote = Net.Wait()
	stepRemote = remote

	-- Prints each step the server recorded for THIS player, in this player's own console.
	-- Nothing arrives unless the server has DEBUG_ECHO_TO_CLIENT on, so there is no flag to
	-- keep in sync here -- the server decides, and this just reports what it is told.
	--
	-- "Sent" is deliberately not phrased as accepted: Roblox acknowledges nothing, so only the
	-- dashboard can confirm a step was counted. The two outcomes that mean the step definitely
	-- did NOT reach Roblox are warned, so they stand out.
	remote.OnClientEvent:Connect(
		function(
			funnelName: unknown,
			stepName: unknown,
			stepNumber: unknown,
			totalSteps: unknown,
			status: unknown
		)
			if type(funnelName) ~= "string" or type(stepName) ~= "string" or type(status) ~= "string" then
				return
			end
			if type(stepNumber) ~= "number" or type(totalSteps) ~= "number" then
				return
			end

			local step = `[FunnelSystem] {funnelName} | step {stepNumber}/{totalSteps} "{stepName}"`

			if status == "Sent" then
				print(`{step} | SENT to Roblox (confirm on the dashboard tomorrow)`)
			elseif status == "Skipped" then
				warn(`{step} | SKIPPED -- Studio and unpublished places drop funnel events`)
			elseif status == "Rejected" then
				warn(`{step} | REJECTED by Roblox -- see the server log for the error`)
			end
		end
	)
end

-- Sends one step of a funnel. The funnel must declare AllowClientSteps or the server rejects
-- it. The checks here only fail fast during development and save a wasted round trip -- they
-- are not a security boundary, and the server trusts none of these arguments.
-- Yields on the first call if Init has not finished. A caller may be a different LocalScript
-- with no ordering guarantee against the one that runs Init, so this must not depend on Init
-- having run -- it resolves the remote lazily rather than asserting.
function FunnelClient.Step(funnelName: string, stepName: string, customFields: Types.CustomFieldValues?): ()
	local definition = FunnelIndex[funnelName]
	if not definition then
		warn(`[FunnelSystem] No funnel named "{funnelName}".`)
		return
	end

	if not table.find(definition.Steps, stepName) then
		warn(`[FunnelSystem] Funnel "{funnelName}" has no step "{stepName}".`)
		return
	end

	local remote = stepRemote or Net.Wait()
	stepRemote = remote

	remote:FireServer(funnelName, stepName, customFields)
end

return FunnelClient
