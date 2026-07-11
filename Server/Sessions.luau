--!strict

--[[
	Tracks, per player and per funnel, the active funnelSessionId and which steps have already
	been sent.

	Roblox ignores a repeated step but still counts it against the rate limit, so a step that
	would be a no-op is dropped here rather than sent. Roblox also auto-completes earlier
	steps, so firing step N marks steps 1..N as sent -- a later out-of-order call for a lower
	step is then correctly treated as already covered.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local Types = require(script.Parent.Parent.Shared.Types)

type FunnelSession = {
	Id: string,
	FiredSteps: { [number]: boolean },
}

local Sessions = {}

local activeSessions: { [Player]: { [string]: FunnelSession } } = {}

-- Returns the funnel's live session, or nil if the player has none in progress.
local function getSession(player: Player, funnelName: string): FunnelSession?
	local playerSessions = activeSessions[player]
	if not playerSessions then
		return nil
	end
	return playerSessions[funnelName]
end

-- Drops every session a player holds when they leave.
function Sessions.Init(): ()
	Players.PlayerRemoving:Connect(function(player: Player)
		activeSessions[player] = nil
	end)
end

-- Opens a fresh session for a funnel, discarding one already in progress. Returns its id.
function Sessions.Start(player: Player, funnelName: string, sessionKey: Types.SessionKey): string
	local playerSessions = activeSessions[player] or {}
	activeSessions[player] = playerSessions

	local sessionId = if sessionKey == "Player" then tostring(player.UserId) else HttpService:GenerateGUID(false)

	playerSessions[funnelName] = { Id = sessionId, FiredSteps = {} }
	return sessionId
end

-- Returns the funnel's session id, opening a session if the player has none in progress.
function Sessions.Resolve(player: Player, funnelName: string, sessionKey: Types.SessionKey): string
	local session = getSession(player, funnelName)
	if session then
		return session.Id
	end
	return Sessions.Start(player, funnelName, sessionKey)
end

-- True if this step was already sent in the player's current session for this funnel.
function Sessions.HasFired(player: Player, funnelName: string, stepNumber: number): boolean
	local session = getSession(player, funnelName)
	if not session then
		return false
	end
	return session.FiredSteps[stepNumber] == true
end

-- Marks steps 1..stepNumber as sent, matching Roblox's auto-completion of earlier steps.
function Sessions.MarkFired(player: Player, funnelName: string, stepNumber: number): ()
	local session = getSession(player, funnelName)
	if not session then
		return
	end

	for earlierStep = 1, stepNumber do
		session.FiredSteps[earlierStep] = true
	end
end

-- Closes a funnel's session. The player's next step on it opens a new one.
function Sessions.End(player: Player, funnelName: string): ()
	local playerSessions = activeSessions[player]
	if not playerSessions then
		return
	end
	playerSessions[funnelName] = nil
end

return Sessions
