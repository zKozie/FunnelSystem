--!strict

--[[
	The only module that touches AnalyticsService.

	Maps a funnel's declared CustomFields onto Enum.AnalyticsCustomFieldKeys, then sends the
	step through the method its Kind selects. Roblox drops funnel events in Studio and in
	unpublished places, so there the call is skipped and the step is warned instead -- that
	way a miswired funnel is visible before you publish, not three days after.
]]

local AnalyticsService = game:GetService("AnalyticsService")
local RunService = game:GetService("RunService")

local Types = require(script.Parent.Parent.Shared.Types)

-- A funnel's CustomFields map onto these positionally: the first declared name becomes
-- CustomField01, the second CustomField02, and so on.
local FIELD_KEYS = {
	Enum.AnalyticsCustomFieldKeys.CustomField01,
	Enum.AnalyticsCustomFieldKeys.CustomField02,
	Enum.AnalyticsCustomFieldKeys.CustomField03,
}

-- Prints every step this server successfully hands to Roblox. AnalyticsService acknowledges
-- nothing and the dashboard is a day behind, so without this there is no way to confirm a live
-- server is firing steps until tomorrow. Read the F9 developer console (Server tab) in a
-- published place. Costs one print per step per player, so leave it off unless investigating.
local VERBOSE = false

local Dispatcher = {}

-- Sends one funnel step to Roblox and reports which of the three outcomes occurred. Note that
-- "Sent" means Roblox took the call without erroring -- it cannot mean "counted", because
-- AnalyticsService returns nothing. See Types.DispatchStatus.
function Dispatcher.Send(
	player: Player,
	funnelName: string,
	definition: Types.FunnelDefinition,
	sessionId: string,
	stepNumber: number,
	stepName: string,
	customFields: Types.CustomFieldValues?
): Types.DispatchStatus
	local analyticsFields: { [Enum.AnalyticsCustomFieldKeys]: string }? = nil
	local declaredFields = definition.CustomFields

	if declaredFields and customFields then
		local mappedFields: { [Enum.AnalyticsCustomFieldKeys]: string } = {}
		for fieldIndex, fieldName in declaredFields do
			-- A name the funnel declared but the caller omitted assigns nil, which is a no-op.
			mappedFields[FIELD_KEYS[fieldIndex]] = customFields[fieldName]
		end
		analyticsFields = mappedFields
	end

	if RunService:IsStudio() then
		warn(
			`[FunnelSystem] {funnelName} | step {stepNumber}/{#definition.Steps} "{stepName}" | session {sessionId} | SKIPPED (Studio drops funnel events)`
		)
		return "Skipped"
	end

	-- Onboarding funnels carry neither a name nor a session id -- Roblox tracks the single
	-- onboarding funnel implicitly, so both are dropped here.
	local ok: boolean, err: any
	if definition.Kind == "Onboarding" then
		ok, err = pcall(function()
			AnalyticsService:LogOnboardingFunnelStepEvent(player, stepNumber, stepName, analyticsFields)
		end)
	else
		ok, err = pcall(function()
			AnalyticsService:LogFunnelStepEvent(player, funnelName, sessionId, stepNumber, stepName, analyticsFields)
		end)
	end

	-- A rejected step is the one failure mode that silently produces a wrong dashboard, so it
	-- is surfaced rather than swallowed. Analytics must never break gameplay, hence the pcall.
	if not ok then
		warn(`[FunnelSystem] {funnelName} | step {stepNumber}/{#definition.Steps} "{stepName}" | REJECTED: {err}`)
		return "Rejected"
	end

	if VERBOSE then
		print(`[FunnelSystem] {funnelName} | step {stepNumber}/{#definition.Steps} "{stepName}" | SENT (accepted only if it appears on the dashboard)`)
	end

	return "Sent"
end

return Dispatcher
