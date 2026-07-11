--!strict

--[[
	Validates FunnelIndex at boot and compiles the lookups the server needs at runtime.

	Roblox enforces these rules silently -- a malformed funnel produces a quietly wrong
	dashboard rather than an error. They are asserted here instead, so a bad definition
	fails loudly on Init.
]]

local Types = require(script.Parent.Parent.Shared.Types)

local MAX_CUSTOM_FIELDS = 3

-- A validated funnel with its step names inverted into the step numbers Roblox records,
-- so dispatching a step is a single table lookup rather than a scan.
export type CompiledFunnel = {
	Definition: Types.FunnelDefinition,
	StepNumbers: { [string]: number }, -- stepName -> its 1-based index in Definition.Steps
}

local Registry = {}

local compiledFunnels: { [string]: CompiledFunnel } = {}

-- Validates every funnel in the index and compiles its step lookup. Asserts on any violation.
function Registry.Build(index: { [string]: Types.FunnelDefinition }): ()
	local onboardingFunnel: string? = nil

	for funnelName, definition in index do
		assert(#definition.Steps > 0, `[FunnelSystem] Funnel "{funnelName}" declares no Steps.`)

		if definition.Kind == "Onboarding" then
			assert(
				onboardingFunnel == nil,
				`[FunnelSystem] Roblox allows one Onboarding funnel per experience. "{funnelName}" is a second one.`
			)
			onboardingFunnel = funnelName
		end

		local declaredFields = if definition.CustomFields then #definition.CustomFields else 0
		assert(
			declaredFields <= MAX_CUSTOM_FIELDS,
			`[FunnelSystem] Funnel "{funnelName}" declares {declaredFields} CustomFields. Roblox allows {MAX_CUSTOM_FIELDS}.`
		)

		local stepNumbers: { [string]: number } = {}
		for stepNumber, stepName in definition.Steps do
			assert(stepNumbers[stepName] == nil, `[FunnelSystem] Funnel "{funnelName}" lists step "{stepName}" twice.`)
			stepNumbers[stepName] = stepNumber
		end

		compiledFunnels[funnelName] = { Definition = definition, StepNumbers = stepNumbers }
	end
end

-- Returns the compiled funnel, or nil if no funnel of that name is declared.
function Registry.Get(funnelName: string): CompiledFunnel?
	return compiledFunnels[funnelName]
end

return Registry
