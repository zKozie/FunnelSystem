--!strict

--[[
	FunnelSystem server authority. The only side that dispatches a funnel step.

	init.luau root of Server: required as require(script.Server), never script.Server.init.
]]

local Players = game:GetService("Players")

local FunnelIndex = require(script.Parent.Shared.FunnelIndex)
local Net = require(script.Parent.Shared.Net)
local Types = require(script.Parent.Shared.Types)
local Dispatcher = require(script.Dispatcher)
local Registry = require(script.Registry)
local Sessions = require(script.Sessions)

-- Caps how many steps one client may push before the rest of its window is ignored. Steps
-- are UI-driven and sparse, so anything above this is a bug or an attempt to poison the
-- dashboard with junk.
local CLIENT_STEPS_PER_WINDOW = 60
local RATE_WINDOW_SECONDS = 60

-- Echoes each recorded step back to the player it was recorded for, so it prints in their own
-- client console. This exists for testing on alt accounts in a published place: the F9 Server
-- tab is visible only to the place owner, so a server-side print proves nothing on someone
-- else's screen. The echo is the only funnel feedback an alt can actually see.
--
-- It reports that the step was DISPATCHED, not that Roblox accepted it -- AnalyticsService
-- acknowledges nothing, so no layer can honestly claim more than this.
--
-- TURN THIS OFF BEFORE RELEASE. It is a debug channel that hands every client a running
-- description of your funnel.
local DEBUG_ECHO_TO_CLIENT = false

type RateWindow = {
	Count: number,
	StartedAt: number,
}

local FunnelServer = {}

local clientRates: { [Player]: RateWindow } = {}
local stepRemote: RemoteEvent? = nil

-- Sends one step of a funnel for a player. Unknown funnels and unknown step names warn and
-- do nothing. A step already sent in this player's current session is dropped rather than
-- re-sent: Roblox would discard it but still charge it against the rate limit.
function FunnelServer.Step(
	player: Player,
	funnelName: string,
	stepName: string,
	customFields: Types.CustomFieldValues?
): ()
	local funnel = Registry.Get(funnelName)
	if not funnel then
		warn(`[FunnelSystem] No funnel named "{funnelName}".`)
		return
	end

	local stepNumber = funnel.StepNumbers[stepName]
	if not stepNumber then
		warn(`[FunnelSystem] Funnel "{funnelName}" has no step "{stepName}".`)
		return
	end

	if Sessions.HasFired(player, funnelName, stepNumber) then
		return
	end

	-- Onboarding sends no session id, but it is still once-per-user, so it is pinned to the
	-- player rather than handed a GUID nothing will ever read.
	local sessionKey: Types.SessionKey = funnel.Definition.SessionKey or "Attempt"
	if funnel.Definition.Kind == "Onboarding" then
		sessionKey = "Player"
	end

	local sessionId = Sessions.Resolve(player, funnelName, sessionKey)

	local status =
		Dispatcher.Send(player, funnelName, funnel.Definition, sessionId, stepNumber, stepName, customFields)

	-- Marked regardless of status. A rejected step is not worth retrying -- Roblox rejects on
	-- malformed input, which a retry reproduces exactly -- and re-sending would only burn the
	-- rate limit. The status is surfaced instead, so a rejection is something you fix.
	Sessions.MarkFired(player, funnelName, stepNumber)

	-- Deduped above, so this echoes once per step per session -- the same steps the dashboard
	-- will show tomorrow, visible in the player's own console today.
	local remote = stepRemote
	if DEBUG_ECHO_TO_CLIENT and remote then
		remote:FireClient(player, funnelName, stepName, stepNumber, #funnel.Definition.Steps, status)
	end
end

-- Opens a fresh session for a funnel, discarding one already in progress. Use when a player
-- restarts a flow, so the new run is measured as a separate funnel rather than folded into
-- the abandoned one.
function FunnelServer.StartSession(player: Player, funnelName: string): ()
	local funnel = Registry.Get(funnelName)
	if not funnel then
		warn(`[FunnelSystem] No funnel named "{funnelName}".`)
		return
	end

	Sessions.Start(player, funnelName, funnel.Definition.SessionKey or "Attempt")
end

-- Closes a funnel's session. The player's next step on it opens a new one.
function FunnelServer.EndSession(player: Player, funnelName: string): ()
	Sessions.End(player, funnelName)
end

-- Validates the funnel index, opens the remote, and starts listening. Call once from a
-- Server Script.
function FunnelServer.Init(): ()
	Registry.Build(FunnelIndex)
	Sessions.Init()

	Players.PlayerRemoving:Connect(function(player: Player)
		clientRates[player] = nil
	end)

	local remote = Net.Create()
	stepRemote = remote

	remote.OnServerEvent:Connect(
		function(player: Player, funnelName: unknown, stepName: unknown, customFields: unknown)
			if type(funnelName) ~= "string" or type(stepName) ~= "string" then
				return
			end

			-- A funnel must opt in before a client may touch it, so an exploiter cannot fire
			-- steps on funnels that are meant to be server-driven.
			local funnel = Registry.Get(funnelName)
			if not funnel or not funnel.Definition.AllowClientSteps then
				return
			end

			local now = os.clock()
			local previousWindow = clientRates[player]
			local window: RateWindow = if previousWindow and now - previousWindow.StartedAt < RATE_WINDOW_SECONDS
				then previousWindow
				else { Count = 0, StartedAt = now }

			window.Count += 1
			clientRates[player] = window

			if window.Count > CLIENT_STEPS_PER_WINDOW then
				return
			end

			-- The invoking player is used, never a client-supplied identity, and Step
			-- revalidates the step name against the registry.
			local fields = if type(customFields) == "table" then customFields :: Types.CustomFieldValues else nil
			FunnelServer.Step(player, funnelName, stepName, fields)
		end
	)
end

return FunnelServer
