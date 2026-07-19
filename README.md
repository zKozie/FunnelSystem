# FunnelSystem

A pluggable wrapper around Roblox's [funnel events](https://create.roblox.com/docs/production/analytics/funnel-events) API.

Declare your funnels in one file. Fire steps by name. The system handles session ids, step
numbers, deduping, and custom fields.

No dependencies.

---

## Layout

```
ReplicatedStorage.Shared.FunnelSystem   (ModuleScript — facade: InitServer / InitClient)
├─ Shared                (Folder)
│  ├─ Types              (public types)
│  ├─ FunnelIndex        (THE file you edit — every funnel is declared here)
│  └─ Net                (the single RemoteEvent, created by the server)
├─ Server                (ModuleScript — the only side that talks to AnalyticsService)
│  ├─ init               (Step / StartSession / EndSession / Init)
│  ├─ Registry           (validates FunnelIndex at boot)
│  ├─ Sessions           (session ids + step dedupe, cleared on leave)
│  └─ Dispatcher         (AnalyticsService calls; skipped in Studio)
└─ Client                (ModuleScript)
   └─ init               (Step — sends to the server, which revalidates)
```

`Server` and `Client` are `init.luau` roots — required as the folder name only:
`require(script.Server)`, never `require(script.Server.init)`.

---

## Setup

```lua
-- Server Script, once
local FunnelSystem = require(ReplicatedStorage.Shared.FunnelSystem)
local server = FunnelSystem.InitServer()
```

```lua
-- LocalScript, once (only if any funnel sets AllowClientSteps)
local FunnelSystem = require(ReplicatedStorage.Shared.FunnelSystem)
local client = FunnelSystem.InitClient()
```

`InitServer` creates the RemoteEvent and validates `FunnelIndex` — a malformed funnel throws
here, at boot, rather than producing a quietly wrong dashboard weeks later.

---

## Adding a funnel

Add an entry to `Shared/FunnelIndex`. The key is the funnel name. Nothing else changes.

```lua
ShopPurchase = {
    Kind = "Recurring",
    SessionKey = "Attempt",
    AllowClientSteps = true,
    Steps = { "OpenedShop", "ViewedItem", "OpenedCart", "Purchased" },
    CustomFields = { "Platform", "PaymentMethod" },
},
```

| Field | | |
|---|---|---|
| `Kind` | `"Onboarding"` | The FTUE funnel. **One per experience.** No session id. |
| | `"Recurring"` | Any other funnel. |
| `SessionKey` | `"Attempt"` *(default)* | Fresh id per session — each run is a separate funnel. Use for repeatable flows. |
| | `"Player"` | Id is the UserId — one lifetime funnel per player that never resets. Use for progression milestones. |
| `Steps` | | Ordered. A step's index **is** its step number. |
| `CustomFields` | | Max 3. Map in order onto `CustomField01`–`03`. |
| `AllowClientSteps` | | Default `false`. Must be `true` before a client may fire this funnel. |

---

## API

```lua
-- Server
server.Step(player, "ShopPurchase", "OpenedCart", { Platform = "Mobile" })
server.StartSession(player, "ShopPurchase")   -- force a fresh run
server.EndSession(player, "ShopPurchase")     -- close the run

-- Client (funnel must set AllowClientSteps)
client.Step("ShopPurchase", "OpenedCart")
```

`Step` is the whole API. Onboarding funnels use the same call — the system picks the right
Roblox method from `Kind`.

A session opens implicitly on the first step and lives until `EndSession` or the player leaves.
Repeat steps are dropped, not re-sent.

---

## Two rules that will bite you

**1. `Steps` is append-only.**

A step's position **is** the step number Roblox stores. Adding to the end is safe. Inserting or
reordering renumbers everything after it and silently changes what your existing data means.
Make a new funnel instead.

**2. A funnel is a staircase, not a checklist.**

Roblox auto-completes earlier steps: fire step 3 and steps 1–2 are counted too. So step N must
*imply* steps 1..N-1.

Branches are therefore not steps. If checkout can go Robux **or** coins, that's two funnels —
or one funnel with the branch as a custom field:

```lua
CustomFields = { "PaymentMethod" },   -- "Robux" | "Coins" — filter the chart by it
```

---

## Knowing whether a step landed

Roblox's analytics methods return nothing and acknowledge nothing, so no code can report that a
step was *counted* — only the dashboard, a day later, confirms that. What the system can tell you
is which of three things happened when it tried, exposed as `Types.DispatchStatus`:

| Status | Meaning |
|---|---|
| `Skipped` | Never sent. Studio and unpublished places drop funnel events. Guaranteed not counted. |
| `Rejected` | The call threw. Guaranteed not counted; the error is `warn`'d server-side. |
| `Sent` | The call returned without error. Roblox has the step — "handed over", not "counted". |

`Server.Step` returns nothing, but two debug flags let you watch steps flow, both **off by default**:

- `VERBOSE` in `Server/Dispatcher` — prints every `Sent` step to the server log (F9 → Server tab).
- `DEBUG_ECHO_TO_CLIENT` in `Server/init` — echoes each recorded step, with its status, back to the
  player it belongs to, so it prints in *their* client console (F9 → Client tab). This is the only
  funnel feedback an alt account can see, since the Server tab is owner-only. **Turn it off before
  release** — it hands every client a running description of your funnel.

---

## Notes

- Funnel events **only fire in published places.** In Studio the call is skipped and the step
  is `warn`'d instead, so you can see your funnel is wired correctly before shipping.
- Roblox renders **10 funnels** on the dashboard, one being the onboarding funnel.
- Dedupe is per server session. A `"Player"` funnel spanning days will re-fire steps on rejoin —
  harmless, since Roblox only counts the first instance of a step.
- Client steps are rate limited per player. The client's local checks are convenience only; the
  server revalidates everything and uses the invoking player, never a client-supplied identity.

---

## Possible expansion: AnalyticsSystem

Funnels answer *"where do people stop?"* They cannot answer *"how often"* or *"how many"* — a
funnel is a drop-off chart over an ordered sequence, not a counter.

`AnalyticsService` has two more methods this system deliberately does not wrap:

- `LogCustomEvent(player, eventName, value, customFields)` — counts and frequency
  (rolls per session, buttons pressed, deaths).
- `LogEconomyEvent(...)` — currency sources and sinks.

Both fit this system's existing shape — one registry, one remote, one Studio guard, one
`Init` — so `FunnelSystem` can be widened into an `AnalyticsSystem` covering all three
without restructuring anything. It was scoped to funnels only to keep it one responsibility.
