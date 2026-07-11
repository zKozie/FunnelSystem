--!strict

--[[
	Every funnel this experience reports. The key IS the funnel name.
	Add a funnel by adding an entry here -- nothing else needs to change.

	APPEND-ONLY. A step's position in `Steps` is the step number Roblox stores. Adding to the
	end of a `Steps` list is safe. Inserting or reordering renumbers every step after it and
	silently changes the meaning of data you have already collected. Add a new funnel instead.

	Roblox renders at most 10 funnels on the dashboard, one of which is the onboarding funnel.
]]

local Types = require(script.Parent.Types)

local FunnelIndex: { [string]: Types.FunnelDefinition } = {
	-- The onboarding funnel. Roblox allows exactly one per experience, once per user.
	-- Each step implies the ones before it: you cannot finish race 5 without finishing race 1,
	-- and racing is gated behind the tutorial. That is what makes this a single valid funnel.
	Onboarding = {
		Kind = "Onboarding",
		Steps = {
			"StartedTutorial",
			"MidTutorial", -- rename: a funnel step should name the concrete action taken
			"FinishedTutorial",
			"FinishedRace1",
			"FinishedRace5",
			"FinishedRace10",
		},
		CustomFields = { "Platform" },
	},

	-- Lifetime progression. SessionKey "Player" pins the session id to the UserId, so every
	-- milestone a player ever hits lands in one funnel that never resets -- across servers,
	-- across days. Answers "do players who roll 10 times ever reach 100?".
	RollDepth = {
		Kind = "Recurring",
		SessionKey = "Player",
		Steps = { "Rolled1", "Rolled10", "Rolled100", "Rolled1000" },
	},

	-- A flow the player repeats. SessionKey "Attempt" gives each checkout its own session id,
	-- so a player who abandons a cart and comes back is measured as two separate runs.
	ShopPurchase = {
		Kind = "Recurring",
		SessionKey = "Attempt",
		AllowClientSteps = true,
		Steps = { "OpenedShop", "ViewedItem", "OpenedCart", "Purchased" },
		CustomFields = { "Platform", "PaymentMethod" },
	},
}

return FunnelIndex
