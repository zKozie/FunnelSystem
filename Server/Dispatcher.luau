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

local Dispatcher = {}

-- Sends one funnel step to Roblox. Skipped in Studio, where funnel events are dropped anyway.
function Dispatcher.Send(
	player: Player,
	funnelName: string,
	definition: Types.FunnelDefinition,
	sessionId: string,
	stepNumber: number,
	stepName: string,
	customFields: Types.CustomFieldValues?
): ()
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
			`[FunnelSystem] {funnelName} | step {stepNumber}/{#definition.Steps} "{stepName}" | session {sessionId} | not sent (Studio)`
		)
		return
	end

	-- Onboarding funnels carry neither a name nor a session id -- Roblox tracks the single
	-- onboarding funnel implicitly, so both are dropped here.
	if definition.Kind == "Onboarding" then
		pcall(function()
			AnalyticsService:LogOnboardingFunnelStepEvent(player, stepNumber, stepName, analyticsFields)
		end)
		return
	end

	pcall(function()
		AnalyticsService:LogFunnelStepEvent(player, funnelName, sessionId, stepNumber, stepName, analyticsFields)
	end)
end

return Dispatcher
