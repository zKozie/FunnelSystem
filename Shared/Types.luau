--!strict

--[[
	Shared type definitions for FunnelSystem.
	Owned by FunnelSystem. Required by both the server authority and the client requester.
]]

-- Which AnalyticsService method a funnel dispatches to.
-- "Onboarding" -> LogOnboardingFunnelStepEvent. Takes no funnel name and no session id.
--                 Roblox allows exactly one of these per experience.
-- "Recurring"  -> LogFunnelStepEvent. Named, and requires a funnelSessionId.
export type FunnelKind = "Onboarding" | "Recurring"

-- How a funnel derives its funnelSessionId.
-- "Attempt" -> a fresh GUID each time a session opens, so every run is measured as a
--              separate funnel. Use for flows a player repeats, like a shop checkout.
-- "Player"  -> the player's UserId, so every step they ever fire joins one funnel that
--              never resets. Use for lifetime progression, like roll-count milestones.
export type SessionKey = "Attempt" | "Player"

-- One funnel, declared in FunnelIndex. The key it is stored under IS its funnel name.
--
-- `Steps` is order-sensitive and APPEND-ONLY: a step's index is the step number Roblox
-- records, so inserting into the middle renumbers everything after it and silently changes
-- what already-collected dashboard data means.
--
-- Roblox auto-completes earlier steps, so reaching step N must imply passing steps 1..N-1.
-- A branching flow is not one funnel with extra steps -- it is two funnels, or one funnel
-- with the branch recorded as a custom field.
export type FunnelDefinition = {
	Kind: FunnelKind,
	Steps: { string }, -- ordered; a step's index is the step number sent to Roblox
	SessionKey: SessionKey?, -- defaults to "Attempt"; unused by Onboarding funnels
	CustomFields: { string }?, -- max 3; map in declaration order onto CustomField01..03
	AllowClientSteps: boolean?, -- defaults to false; the remote rejects funnels that omit it
}

-- Values attached to a single step, keyed by the names the funnel declared in CustomFields.
-- Names the funnel never declared are ignored rather than sent.
export type CustomFieldValues = { [string]: string }

-- What actually happened to a step we tried to report. This is the whole truth available:
-- AnalyticsService returns void and acknowledges nothing, so there is no "Accepted" here and
-- there cannot be one. Only the dashboard, a day later, confirms a step was counted.
--
-- "Skipped"  -> never sent. Studio and unpublished places drop funnel events, so the call is
--               not made at all. Guaranteed not counted.
-- "Rejected" -> the call threw. Guaranteed not counted, and the error says why.
-- "Sent"     -> the call returned without error. Roblox has the step. The strongest signal
--               that exists -- "handed over", not "counted".
export type DispatchStatus = "Sent" | "Skipped" | "Rejected"

return nil
