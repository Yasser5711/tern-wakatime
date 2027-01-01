-- Shows today's WakaTime total in the widget bar. The API key stays with
-- wakatime-cli, which reads it from ~/.wakatime.cfg.

local REFRESH_MS = 5 * 60 * 1000
local TIMEOUT_MS = 20 * 1000
local MAX_ROWS = 6

local t = tern.i18n.t

-- WakaTime's plugins install wakatime-cli in `.wakatime` under its home;
-- wakatime-cli keeps its state there too, or in WAKATIME_HOME itself when set.
local custom_home = tern.getenv("WAKATIME_HOME")
if custom_home == "" then
	custom_home = nil
end
local home = custom_home or tern.getenv("HOME") or tern.getenv("USERPROFILE") or ""
if tern.runtime.os == "windows" then
	home = custom_home or tern.getenv("USERPROFILE") or ""
end
local cli_dir = `{home}/.wakatime`
local state_file = `{custom_home or cli_dir}/wakatime-internal.cfg`

local OS_NAMES = { macos = "darwin", linux = "linux", windows = "windows" }
local cli_pattern = `^wakatime%-cli%-{OS_NAMES[tern.runtime.os]}%-%w+$`
if tern.runtime.os == "windows" then
	cli_pattern = `^wakatime%-cli%-windows%-%w+%.exe$`
end

type Problem = { key: string, code: number?, link: string?, url: string? }

local NOT_INSTALLED: Problem =
	{ key = "not_installed", link = "install", url = "https://wakatime.com/plugins" }
local TIMED_OUT: Problem = { key = "timed_out" }
local UNREADABLE: Problem = { key = "unreadable" }

-- By wakatime-cli exit code.
local PROBLEMS: { [number]: Problem } = {
	[102] = { key = "unreachable" },
	[104] = { key = "bad_key", link = "get_key", url = "https://wakatime.com/api-key" },
	[112] = { key = "backoff" },
}

local today = nil
local problem: Problem? = nil
local last_sent: { [string]: string }? = nil
local running = false

local function duration(seconds: number): string
	local minutes = math.floor(seconds / 60)
	if seconds > 0 and minutes == 0 then
		return t("duration.under_a_minute")
	end
	if minutes < 60 then
		return t("duration.minutes", { m = minutes })
	end
	return t("duration.hours", {
		h = minutes // 60,
		mm = string.format("%02d", minutes % 60),
	})
end

-- When any WakaTime plugin on this machine last sent activity.
local function read_last_sent()
	local ok, text = pcall(tern.fs.read, state_file, 64 * 1024)
	if not ok then
		return nil
	end
	local year, month, day, time =
		string.match(text, "heartbeats_last_sent_at%s*=%s*(%d+)%-(%d+)%-(%d+)T(%d+:%d+)")
	return if year then { year = year, month = month, day = day, time = time } else nil
end

-- The wakatime-cli on PATH first, as WakaTime's own plugins do.
local function cli_candidates(): { string }
	local found = { "wakatime-cli" }
	local ok, names = pcall(tern.fs.list, cli_dir)
	if ok then
		for _, name in names do
			if string.match(name, cli_pattern) then
				table.insert(found, `{cli_dir}/{name}`)
			end
		end
	end
	return found
end

local function finish(data: any, reason: Problem?)
	running = false
	today = data or today
	problem = reason
	last_sent = read_last_sent()
	tern.chrome.refresh()
end

local function on_result(result)
	if result.timed_out then
		finish(nil, TIMED_OUT)
		return
	end
	if result.status ~= 0 then
		finish(nil, PROBLEMS[result.status] or { key = "failed", code = result.status })
		return
	end
	local ok, answer = pcall(tern.json.decode, result.stdout)
	if ok and type(answer) == "table" and answer.data then
		finish(answer.data, nil)
	else
		finish(nil, UNREADABLE)
	end
end

local function fetch()
	if running then
		return
	end
	running = true
	for _, cli in cli_candidates() do
		local started = pcall(
			tern.process.run,
			{ cli, "--today", "--output", "raw-json" },
			{ timeout_ms = TIMEOUT_MS },
			on_result
		)
		if started then
			return
		end
	end
	finish(nil, NOT_INSTALLED)
end

local function add_section(rows, title: string, items)
	if #items == 0 then
		return
	end
	table.insert(rows, { heading = true, text = title })
	for index = 1, math.min(#items, MAX_ROWS) do
		local item = items[index]
		table.insert(rows, { label = item.name, text = duration(item.total_seconds) })
	end
end

local function connection_rows(rows)
	if not problem then
		table.insert(rows, {
			label = t("card.connection"),
			text = if today then t("card.connected") else t("card.checking"),
			tone = if today then "ok" else "muted",
		})
		return
	end
	table.insert(rows, {
		label = t("card.connection"),
		text = t(`problem.{problem.key}`, { code = problem.code or 0 }),
		tone = "error",
	})
	if problem.link then
		table.insert(rows, { text = t(`help.{problem.link}`), href = problem.url })
	end
end

local function render()
	local total = if today then duration(today.grand_total.total_seconds) else "…"
	local rows = {}
	connection_rows(rows)
	table.insert(rows, {
		label = t("card.last_sent"),
		text = if last_sent then t("card.sent_at", last_sent) else t("card.never"),
	})
	table.insert(rows, { label = t("card.today"), text = total })
	if today then
		add_section(rows, t("card.projects"), today.projects)
		add_section(rows, t("card.editors"), today.editors)
	end
	table.insert(rows, { heading = true, text = "WakaTime" })
	table.insert(rows, {
		id = "links",
		text = t("card.dashboard"),
		href = "https://wakatime.com/dashboard",
		actions = { { id = "refresh", label = t("card.refresh") } },
	})
	return { text = total, tone = if problem then "error" else nil, card = rows }
end

local function offer()
	tern.chrome.widget("today", {
		name = "WakaTime",
		description = t("manifest.description"),
		icon = "clock",
		render = render,
	})
end

tern.on("locale", offer)

tern.on("widget_action", function(ev)
	if ev.widget == "today" and ev.act == "refresh" then
		fetch()
		return true
	end
	return nil
end)

local function poll()
	fetch()
	tern.timer(REFRESH_MS, poll)
end

offer()
poll()
