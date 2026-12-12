# Claude Usage Tracker (Swift)

A lightweight native macOS menu bar app that displays your Claude, OpenAI Codex, Cursor, and opencode usage limits and reset times.

![macOS](https://img.shields.io/badge/macOS-13.0+-blue)
![Swift](https://img.shields.io/badge/Swift-5.9+-orange)
![Memory](https://img.shields.io/badge/RAM-~50MB-green)

## Features

| Feature | Description |
| ------- | ----------- |
| **Live usage in menu bar** | See your 5-hour session percentage and weekly usage at a glance. |
| **Codex usage** | Tracks your Codex 5-hour and weekly limits alongside Claude, listed under its own heading in the dropdown. |
| **Codex overage estimate** | Once a Codex limit hits 100%, an **Extra** row estimates the credits (and dollars) spent past it this month (or week, or day), from the token counts Codex logs locally. |
| **Cursor usage** | Tracks the two included-usage buckets on your Cursor plan — Cursor Models and Other Models — under its own heading. |
| **Opencode spend** | Shows month-to-date dollars per model, read from opencode's own session database. No API key, no network call. |
| **Follows what you just used** | The menu bar shows the percentage for whichever provider's usage increased most recently. |
| **Surfaces overage spend** | When extra usage credits tick up, the menu bar shows dollars spent instead of a percentage. |
| **Desktop cookies or OAuth** | Choose how to fetch data in Settings — Desktop cookies (recommended) avoid OAuth rate limits; OAuth is the classic option. |
| **Global hotkey** | Press `Cmd+Shift+X` from anywhere to open the menu (customizable in Settings). |
| **In-menu shortcuts** | With the menu open: `c` copy usage, `r` refresh, `g` usage breakdown, `x` close. |
| **Color-coded severity** | Optional projection-based green → yellow → orange → red that answers "will I run out before the window resets?" |
| **Rate Insight** | Optional per-category usage rate (%/hr or %/day) with descriptors: *light*, *steady*, *fast*, *heavy*, *extreme*. |
| **Usage Breakdown** | A floating panel with two parts: a summary of what drove your limits usage over the last 24 hours, above a GitHub-contribution-style 90-day heatmap of your daily peak usage. Press `g` to open. |
| **Spend History** | A floating panel of your Claude, Codex and opencode spend, one week or month at a time: what was billed past your plans (Claude Extra usage, Codex overage, opencode), with a chart of earlier periods and an optional per-model split. Press `h` to open. |
| **5-hour & weekly limits** | Utilization plus countdown to reset for each window. |
| **Per-model weekly limit** | Shows the weekly limit scoped to the model you're using (e.g. Fable), labeled with the name the API reports. |
| **Auto-refresh** | Poll every 1, 5, 30, or 60 minutes. |
| **Open at Login** | Start the app when you log in to your Mac. |
| **Persistent history** | Usage data stored in `~/Library/Application Support/ClaudeUsage/` — survives app updates and reinstalls. |
| **Export Data** | Download your full usage history as JSON for custom analysis (Settings → Export Data). |
| **Debug Mode** | Copy the latest request or response as JSON, or a ready-to-run `curl` (Settings → Debug Mode). |
| **Native Swift** | No Python, no runtime deps — single app, ~50 MB RAM. |

## Screenshot

![Claude Usage Tracker](img/screenshot.png)

### Demos

**Keyboard Shortcuts** — use `Cmd+Shift+X` to open the menu, then `c` to copy, `r` to refresh, and `x` to close. (Default was changed from `Cmd+Shift+C` to avoid conflicting with iTerm2's copy mode and to pair open/close: **X** opens the menu, **x** closes it.)

![Keyboard Shortcuts Demo](img/hover-demo.gif)

**Mouse Navigation** - click the menu bar item to navigate with your mouse:

![Mouse Click Demo](img/click-demo.gif)

**100% limit** - when your session usage reaches 100%, the menu shows reset time and optional alerts:

![100% Limit Demo](img/full.gif)

## Requirements

- macOS 13.0+
- [Claude Code](https://claude.ai/code) installed and logged in (for OAuth usage), **or** [Claude Desktop](https://claude.ai/download) installed and logged in to claude.ai (for Desktop cookie–based usage)
- Claude Pro or Max subscription

## Installation

### Build from Source

```bash
git clone https://github.com/asboyer/claude-usage-swift.git
cd claude-usage-swift
./build.sh
open ClaudeUsage.app
```

To keep the app in your Applications folder (optional):

```bash
cp -r ClaudeUsage.app /Applications/
open /Applications/ClaudeUsage.app
```

## Updating

### From a cloned repo (recommended)

If you cloned this repo (e.g. into `~/Developer/claude-usage-swift`), you can update to the latest version with:

```bash
cd /path/to/claude-usage-swift
git pull
./build.sh
cp -r ClaudeUsage.app /Applications/
open /Applications/ClaudeUsage.app
```

This rebuilds and reinstalls the app into `/Applications`, then opens the new version.

### Using the update script (shortcut)

For quicker local updates during development, you can use the included `update.sh` script from the repo root:

```bash
./update.sh
```

This script:

- Runs `./build.sh`, and stops there if the build fails, leaving the installed app running
- Quits any running `ClaudeUsage` process
- Replaces `/Applications/ClaudeUsage.app` with the new build
- Opens `/Applications/ClaudeUsage.app`

### From the app

If you built the app from a clone, it updates itself. At launch and every 6 hours it asks GitHub for the newest commit on `master` (an unauthenticated request to `api.github.com` that sends nothing about you), and compares it with the commit it was built from. A build that already contains that commit, such as one from a branch ahead of `master`, counts as up to date. **Help → Check for Updates…** checks right away.

When `master` has a newer commit, the menu shows one of:

- **Update available — click to install**: your clone has no uncommitted changes, and its local `master` tracks this repo with no unpushed commits. Clicking runs `git pull --ff-only && ./update.sh` on `master`, which rebuilds, quits, replaces, and relaunches the app.
  - If the clone is on another branch, the app switches it to `master` first and switches it back afterwards, whether or not the update worked. It asks before doing this. The new app is built from `master`, so it won't include commits that are only on your branch; the dialog says how many there are.
- **Update available (clone has local changes)**: your clone has uncommitted changes, so the app can't switch to `master` and back without touching them. Clicking opens the clone in Finder and changes nothing. Commit or stash your changes, then check again.
- **Update available (can't install automatically)**: your local `master` has unpushed commits, is missing, or tracks a fork. Clicking explains which; update the clone yourself, then run `./update.sh`.

The install's output goes to `~/Library/Application Support/ClaudeUsage/update.log`. If it fails, the old app keeps running and the menu shows **Update failed — see log**.

A copy that wasn't built from a git clone (for example, one built from a downloaded zip) can't update itself; use the steps above.

## How It Works

The app can fetch usage in two ways (choose in **Settings → Usage Source**):

### Option 1: Desktop cookies (recommended)

Uses the same approach as [claude-web-usage](https://github.com/skibidiskib/claude-web-usage): Claude Desktop's web session cookies and a separate API so you avoid the OAuth usage API rate limits.

1. Reads the encryption key from Keychain (`Claude Safe Storage`)
2. Decrypts Claude Desktop's Chromium cookies from `~/Library/Application Support/Claude/Cookies` (PBKDF2 + AES-128-CBC)
3. Calls `https://claude.ai/api/organizations/{orgId}/usage` with `sessionKey` and `lastActiveOrg`
4. If that fails (e.g. no Claude Desktop), falls back to the OAuth usage API

**Requires**: Claude Desktop app installed and logged in to claude.ai at least once (cookies can be read even when the app isn't running).

### Option 2: OAuth API

1. Reads token from Keychain (`Claude Code-credentials`)
2. Calls `api.anthropic.com/api/oauth/usage`
3. Displays utilization and reset times

**Rate limit handling**: If the OAuth usage API returns 429, the menu shows a red "Rate limited. Try again later." line above "Updated." You can switch to Desktop cookies in Settings to use a separate rate-limit bucket.

**Requires**: Claude Code installed and logged in.

The usage APIs are metadata-only — no inference tokens are consumed.

### Codex usage

Codex is fetched independently of Claude on the same refresh cycle, and exposes a 5-hour and a weekly limit window:

1. Reads the OAuth access token from `~/.codex/auth.json` (or `$CODEX_HOME/auth.json`)
2. Calls `https://chatgpt.com/backend-api/wham/usage` with `Authorization: Bearer <token>`
3. Selects the five-hour and seven-day windows from the response — plans report them as either the primary or secondary window, so each is matched by window length rather than position. The 5-hour row is hidden on plans that report no session window.
4. If the token is missing or rejected (for example, expired), falls back to the most recent `rate_limits` payload Codex CLI wrote into `~/.codex/sessions/`

The fallback data is only as fresh as your last Codex run, so re-running `codex` refreshes both the token and the local data.

**Requires**: Codex CLI installed and logged in. If neither the token nor local sessions are available, the Codex section is hidden and the app behaves exactly as before.

> The Codex usage endpoint is an internal, undocumented ChatGPT API. It is not covered by any stability guarantee and its shape may change.

#### Codex overage estimate

Codex does not report how many credits you have spent past your limits, so the **Extra** row under Codex estimates it:

1. Reads the `token_usage_record` Codex CLI logs in `~/.codex/sessions/` for every model request (input, cached input, and output tokens), plus the 5-hour and weekly readings it logs after each response. One message to Codex can fan out into many model requests as it calls tools and the model again; each is billed separately.
2. Keeps the requests sent during the chosen period while either window was already at 100% (and not yet reset), judged by the latest reading before each request. Limits are account-wide, so readings from every session count.
3. Prices each request with OpenAI's [Codex credit rates](https://learn.chatgpt.com/docs/pricing) for its model, then converts credits to dollars at **Settings → Codex Credit Price** ($0.04 by default, OpenAI's price for credit packs; pick $0.03, $0.05, or enter a custom price if your workspace pays differently)

**Settings → Codex Extra Usage Window** picks the period the row covers: **Month** (the default, matching Claude's monthly Extra spend; the calendar month in local time), **Week** (Codex's own weekly limit window, from its last reset to its next), or **Day** (since local midnight). The row starts over when the period does, and stays hidden until the estimate is above zero. Hover it for a submenu with the exact period and the spend split by model, each with its share of the tokens behind the estimate (cached input included) on the right; the ⓘ on its last line explains how the estimate is made. Like Claude's Extra spend, the estimate takes over the Codex menu bar text (shown as `$48.07`) while it is growing or while the Codex window is at 100%, and hands back to the percentage once session usage moves again. It is an estimate: only sessions on this Mac are counted (not Codex Cloud tasks or other devices), and requests on models without a published rate are left out (hover the row to see how many).

### Grok usage (Grok Build, formerly Cursor)

Cursor is fetched independently on the same refresh cycle. Unlike Claude and Codex it has no
rolling window: usage is a dollar budget that resets on your billing cycle, split across two
buckets that are metered separately.

1. Reads every Cursor access token on this Mac: the one the Cursor CLI stores in the login keychain (`cursor-access-token` / `cursor-user`), and the one Grok Build (Cursor's rebranded client and `grok` CLI) stores in `~/.grok/auth.json` under `cursor::session`. Expired tokens are skipped, the one that expires last is tried first, and a rejected token falls through to the next
2. Calls `https://api2.cursor.sh/aiserver.v1.DashboardService/GetCurrentPeriodUsage`
3. Shows `autoPercentUsed` as **Grok Models** (Composer, Cursor Grok) and `apiPercentUsed` as **Other Models**, both resetting at the end of the billing cycle (weekly-cycle plans have no Other Models pool, so that row is hidden)

The two buckets have different limits, so their percentages are not comparable to each other —
they are the same two bars Cursor shows under Plan & Usage, rounded up the same way. The menu bar
tracks whichever bucket is closest to running out.

The keychain token is read by running `/usr/bin/security`, the same binary the Cursor CLI uses to store it.
Reading it any other way would prompt for keychain access on every launch. Grok Build's file is only read;
its refresh token is never used.

**Requires**: Grok Build or the Cursor CLI installed and logged in (`grok`, or `cursor-agent login`). Cursor writes no usage
snapshot to disk, so there is no offline fallback — if the token is missing or rejected, the Cursor
section is hidden and the app behaves exactly as before.

> The Cursor usage endpoint is an internal, undocumented API used by the Cursor client. It is not
> covered by any stability guarantee and its shape may change. Cursor's documented Admin and
> Analytics APIs report team-wide activity, not your own included-usage percentages.

### Opencode spend

Opencode is the one provider that reports **dollars, not a percentage of a limit** — you pay per
token, so there is no limit to be a percentage of. It is also the only one read entirely offline.

1. Opens `~/.local/share/opencode/opencode.db` read-only (opencode's own SQLite session store)
2. Sums `cost` over every completed assistant turn since the 1st of the current month
3. Lists each model's month-to-date spend, most expensive first

The section shows the three priciest models, with **More** revealing every model that cost
anything (and **Less** collapsing it again). Models that cost nothing are never listed: a
subscription-billed provider such as a ChatGPT plan reports `cost: 0` on every turn, and thousands
of free turns would otherwise crowd out the models you are actually paying for.

The database is opened read-only, so a running opencode is never blocked or modified. Opencode
inserts the assistant row when a turn begins and fills in `cost` when it finishes, so an in-flight
turn contributes nothing until the next refresh picks it up.

**Requires**: opencode installed and used at least once this month. There is no API key and no
network request. If the database is missing or has no paid turns this month, the section is hidden
and the app behaves exactly as before.

> The `cost` figure is opencode's own calculation — its token counts times its pricing table — not
> a provider invoice. Expect it to land close to, but not exactly on, what Anthropic or Fireworks
> eventually bill. For the authoritative number, use the provider's billing API.

### Usage Breakdown summary

The top half of the Usage Breakdown panel answers "what's contributing to your limits usage?" from the Claude Code
session transcripts this machine writes under `~/.claude/projects`. Nothing is uploaded and no other device or
claude.ai activity is visible, so the figures are local and approximate.

The scan reads every assistant request logged in the last 24 hours, including the ones subagents make in
`<session>/subagents/`, and weights each request by its model's published per-token rates so an Opus token is not
counted like a Haiku one. Plan limits are not billed in dollars, so this weighting is only a proxy for comparing
requests against each other.

Four characteristics are then measured independently, which is why their shares do not add up to 100%:

| Signal | What it counts |
| --- | --- |
| Subagent-heavy sessions | Sessions where subagents ran at least half the session's weighted cost |
| >150k context | Requests whose prompt, cached or not, exceeded 150,000 tokens |
| Sessions active 8+ hours | Sessions spanning eight hours or more between their first and last request |
| Top subagent group | The largest single group in the Subagents table |

The two tables below the signals split the same total: **Skills** covers main-thread requests attributed to a skill,
and **Subagents** covers subagent requests, grouped under the skill that spawned them when there is one and the agent
type otherwise.

### Spend History

The Spend panel (`h`) opens on one week or month: its total, the change from the period before, the average of
earlier periods, the split between providers, and a chart of every period below, providers stacked.
Step through periods with the arrows (or ← →) or by clicking a bar in the chart. Hover the ⓘ beside the title for
where each number comes from.

- **All / Claude / Codex / Opencode** — every provider, or just one. Only providers with recorded spend are listed.
- **Week / Month** — the period length.
- **Models** (beside "By provider") — splits each provider by model, with each model's share of the tokens behind
  the spend.

Codex overage is the same estimate as the Codex Extra row, rebuilt from every session on this Mac. Claude reports
only the running monthly Extra total, so the app records each rise in it from the first time it runs and splits the
rise across the Claude Code requests sent in that window by their cost at API rates (how Extra usage is billed);
spend from before the first reading shows as "Before tracking", and spend billed while Claude Code on this Mac sent
no requests (claude.ai, other devices) as "Unmatched". The total starts over at the beginning of each UTC month.
Opencode spend is the cost opencode records for
each pay-per-token request; subscription-billed turns cost nothing there and are left out.

The app keeps its own daily ledger, because Claude Code deletes transcripts after 30 days. The first scan reads every
local Codex session; after that, opening the panel or the 6-hourly background scan reads only the Codex files
touched since the last scan, plus the Claude Code transcripts behind any Claude Extra rise not yet split by model.
The panel shows one snapshot once the scan finishes.

### Which provider the menu bar shows

The menu bar tracks whichever provider most recently consumed usage:

- When Claude's 5-hour utilization increases, the menu bar switches to Claude
- When Codex's 5-hour utilization increases, it switches to Codex (falling back to weekly on plans with no session window)
- When either Cursor bucket increases, it switches to Cursor
- When opencode's month-to-date spend increases, it switches to opencode
- If more than one increased since the last refresh, the larger jump wins
- Utilization *drops* mean a limit window reset, so they never change which provider is shown

The menu bar shows the percentage on its own, with no provider label. Open the dropdown to see every provider broken out.

### When the menu bar shows dollars instead of a percentage

Hitting a per-model weekly limit (Fable, Opus, ...) starts billing extra usage while
every percentage is still under 100, so a percentage alone can hide the fact that
you are paying. Claude's menu bar text follows whichever of the two moved last:

- When extra usage credits increase, the menu bar switches to the amount spent, e.g. `$733.33`
- When the 5-hour percentage increases and credits held flat, it switches back to the percentage
- If both increased since the last refresh, the dollar amount wins
- At 100% of the 5-hour limit the dollar amount is shown whenever extra usage is enabled, otherwise the reset time

## Settings

All settings are accessible from the **Settings** submenu:

- **Refresh Interval** — 1 minute, 5 minutes, 30 minutes, or 1 hour
- **Usage Source** — how to fetch usage:
  - **Use Desktop Cookies (recommended)** — Claude Desktop web session; avoids OAuth usage API rate limits; falls back to OAuth if cookies aren't available
  - **Use OAuth API** — only `api.anthropic.com/api/oauth/usage` (may hit 429 when rate limited)
- **Always Show Extra Usage** — keep the **Extra** row visible at all times. Off by default, so the row appears only once a weekly limit is exhausted — the per-model limit (Fable, Opus, ...) or the overall plan — since that is the only point extra usage is reachable.
- **Colors** — toggle projection-based color coding:
  - **Green** (projected ≤80%) — on pace to finish well under 100%
  - **Yellow** (projected 80–105%) — might reach 100%
  - **Orange** (projected 105–140%) — will overshoot, burning fast
  - **Red** (projected >140% or already at 100%) — significantly overshooting
- **Rate Insight** — toggle per-category rate display showing %/hr (5-hour categories) or %/day (weekly categories) with a descriptor (*light*, *steady*, *fast*, *heavy*, *extreme*) based on sustainable usage thresholds
- **Keyboard Shortcut** — global hotkey to open the menu (default: `Cmd+Shift+X`)
- **Open at Login** — start the app at login
- **Notifications** — 100% alerts, usage limit alerts, reset alarms, and sounds
- **Track Codex Usage** — fetch and display Codex usage (on by default; turning it off hides the Codex section and returns the menu bar to Claude)
- **Codex Credit Price** — dollars per Codex credit used to price the overage estimate ($0.04 by default; $0.03, $0.05, or Custom…)
- **Codex Extra Usage Window** — the period the Codex overage estimate covers: Month (default), Week, or Day
- **Show Codex Credits** — list the credit count beside each Codex overage dollar figure (off by default, so the row reads like Claude's Extra spend)
- **Track Grok Usage** — fetch and display Grok Build (Cursor) usage (on by default; turning it off hides the Grok section)
- **Track Opencode** — read and display opencode spend (on by default; turning it off hides the Opencode section)
- **More** — pin or unpin categories, grouped by provider (Claude: 5-hour, Weekly, Model, Extra, Opus, Sonnet, OAuth Apps, Cowork — Codex: 5-hour, Weekly, Extra — Cursor: Cursor Models, Other Models)
- **Debug Mode** — copy the latest Claude, Codex, or Cursor request/response as formatted JSON, or copy a `curl` command that uses `CC_TOKEN` from Keychain (handy for reproducing calls in the terminal)
- **Export Data** — save your full usage history (rolling samples + daily peak summaries) as a JSON file for custom analysis

## Data Storage

Usage history is stored persistently at:

```text
~/Library/Application Support/ClaudeUsage/usage_history.json
```

This location is outside the app bundle, so your data survives app updates, deletions, and reinstalls. The file contains:

- **Rolling samples** — recent utilization readings per category (used for rate calculations)
- **Daily summaries** — one peak-utilization entry per day per category (used for the usage heatmap and long-term tracking)

Codex history is stored in the same file under the `codex_five_hour` and `codex_weekly` categories, and
Cursor under `cursor_models` and `cursor_other_models`.

Spend History keeps a daily per-model ledger in `extra_spend.json` in the same folder.

On first launch, any existing usage data from the app's previous UserDefaults storage is automatically migrated to this file.

## Troubleshooting

### Menu bar shows "..." or no data

- **Desktop cookies (default)**: Ensure [Claude Desktop](https://claude.ai/download) is installed and you've logged in to claude.ai at least once so cookies exist. The app does not need to be running.
- **OAuth API**: Ensure [Claude Code](https://claude.ai/code) is installed and logged in; run `claude` in terminal to confirm.
- Try **Settings → Usage Source → Use Desktop Cookies (recommended)** if you're getting persistent "Rate limited" with OAuth.

### "Rate limited. Try again later." in red

The OAuth usage API (`api.anthropic.com/api/oauth/usage`) is returning 429. Switch to **Settings → Usage Source → Use Desktop Cookies (recommended)** so the app uses Claude Desktop's web session and a different rate limit bucket.

### Keychain access prompt

The app may ask for access to Keychain items **Claude Code-credentials** (OAuth) and/or **Claude Safe Storage** (Claude Desktop cookies). Choose **Allow** or **Always Allow** so it can read usage.

Credentials are read by shelling out to `/usr/bin/security`, so access is attributed to that binary rather than to ClaudeUsage. To revoke later: Keychain Access → find the item → Access Control → remove the entry.

**If Always Allow does not stick,** your build is signed ad-hoc. macOS pins each grant to the requesting binary's designated requirement, and an ad-hoc signature has no stable one — so the grant is pinned to that exact build hash and dies on the next `./build.sh`. Create a signing identity once:

```bash
./scripts/create-signing-identity.sh
./build.sh
```

The app then signs as `identifier "com.claude.usage-tracker" and certificate leaf = ...`, which does not change between builds, so one Always Allow holds. Verify with `codesign -d -r- ClaudeUsage.app`; it should not say `adhoc`.

Grants recorded by earlier ad-hoc builds stay in the item's ACL as dead entries. They grant nothing, but you can clear them in Keychain Access → the item → **Get Info** → **Access Control** → select the stale **ClaudeUsage** rows → **−**.

**Escape hatch (unsigned local builds):** Keychain Access → login → the item → Get Info → Access Control → **Allow all applications to access this item**. Rebuild-proof, but it widens access to every process running as you — and since `security find-generic-password` already works without a prompt for `Claude Code-credentials`, it concedes less than it sounds like. Prefer the signing identity.

### Usage shows 0% or doesn't update

- **Desktop cookies**: Open Claude Desktop and log in to claude.ai so cookies are present (and not expired).
- **OAuth**: Run `claude` in terminal; if your token expired, run `claude setup-token` and restart the app.
- **API key users**: This app tracks subscription usage; it requires Pro or Max and does not use API credits.

### OAuth token has expired (OAuth mode only)

1. Delete old credentials: `security delete-generic-password -s "Claude Code-credentials"`
2. Run `claude setup-token` to get a fresh token
3. Restart the app

### Codex usage is missing

The Codex section only appears once a fetch returns data. Check, in order:

1. `~/.codex/auth.json` exists (run `codex` and sign in if not)
2. Settings → **Track Codex Usage** is checked
3. Settings → Debug Mode → **Codex Response** shows the API reply — a 401 there means the token expired, and re-running `codex` refreshes it

Until the token is refreshed the app falls back to your most recent local Codex session, which may lag behind actual usage.

### Grok usage is missing

The Cursor section only appears once a fetch returns data. Check, in order:

1. Grok Build is signed in (`~/.grok/auth.json` exists), or `cursor-agent status` reports you are logged in (run `cursor-agent login` if not)
2. Settings → **Track Grok Usage** is checked
3. Settings → Debug Mode → **Grok Response** shows the API reply — a 401 there means every token was rejected; signing in to Grok Build again, or re-running `cursor-agent login`, refreshes it

Cursor keeps no usage snapshot on disk, so there is nothing to fall back to while the token is stale.

### App won't open (macOS security)

- Go to **System Settings → Privacy & Security**
- Find "ClaudeUsage was blocked" and click **Open Anyway**

### Building fails

- Ensure Xcode Command Line Tools: `xcode-select --install`

## Development

### Run tests

```bash
swift test --parallel
```

### Lint and format

This project uses Swift Format plus `.editorconfig` settings with **4-space indentation**.

```bash
./scripts/lint.sh
./scripts/format.sh
```

## Contributing

Contributions are welcome. Before opening a pull request:

1. Read and follow [`docs/CODING_PRACTICES.md`](docs/CODING_PRACTICES.md).
2. Review [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for file placement and build update rules.
3. Run tests (`swift test --parallel`).
4. Run lint/format checks (`./scripts/lint.sh` and `./scripts/format.sh`).
5. Keep commits focused and use conventional commit messages.

## Credits

Current maintainer/author of this Swift app fork: **asboyer**.

This project is a fork of [claude-usage-swift](https://github.com/cfranci/claude-usage-swift) by [cfranci](https://github.com/cfranci). The original Python version is available at [claude-usage-tracker](https://github.com/cfranci/claude-usage-tracker) by [cfranci](https://github.com/cfranci).

The **Desktop cookie–based usage** flow (and Keychain/cookie decryption approach) is inspired by [claude-web-usage](https://github.com/skibidiskib/claude-web-usage), which documents using Claude Desktop's web session to avoid OAuth usage API rate limits.

## License

MIT
