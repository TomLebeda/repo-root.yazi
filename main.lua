--- @since 26.8.15
-- Show a sign next to directories that are the root of a jj or git repository:
-- green when everything is committed and pushed, otherwise orange with extra signs
-- for uncommitted work and for commits not pushed yet.
-- Modelled on the official git.yazi plugin (fetcher + linemode).
-- All commands are read-only: jj runs with --ignore-working-copy (no snapshot),
-- git runs with --no-optional-locks.

-- Paths that only exist in a real repository, so an empty `.git` or `.jj` folder is not counted.
-- A `.git` file (worktrees, submodules) also counts.
local MARKERS = { ".jj/repo", ".git/HEAD" }

---@param url Url
---@return boolean
local function is_root(url)
	for _, marker in ipairs(MARKERS) do
		if fs.cha(url:join(marker)) then
			return true
		end
	end
	local git = fs.cha(url:join(".git"))
	return git ~= nil and not git.is_dir
end

---@param bin string
---@param cwd string
---@param args string[]
---@return string?
local function run(bin, cwd, args)
	local output = Command(bin):cwd(cwd):arg(args):output()
	if not output or not output.status.success then
		return nil
	end
	return (output.stdout:gsub("%s+$", ""))
end

---@param s string?
---@return integer
local function count_lines(s)
	if not s or s == "" then
		return 0
	end
	local _, n = s:gsub("\n", "")
	return n + 1
end

---@param url Url
---@return table
local function summary(url)
	local cwd = tostring(url)
	local has_git = fs.cha(url:join(".git")) ~= nil
	local info = {}

	if fs.cha(url:join(".jj/repo")) then
		-- Non-empty commits below the working copy that no remote bookmark contains
		info.ahead = count_lines(run("jj", cwd, {
			"--ignore-working-copy",
			"log",
			"--no-graph",
			"-r",
			"(remote_bookmarks()..@-) ~ empty()",
			"-T",
			'"x\\n"',
		}))
		if not has_git then
			info.changed = count_lines(run("jj", cwd, { "--ignore-working-copy", "diff", "--summary", "-r", "@" }))
		end
	else
		info.ahead = tonumber(run("git", cwd, { "--no-optional-locks", "rev-list", "--count", "@{u}..HEAD" }) or "")
	end

	if has_git then
		info.changed = count_lines(run("git", cwd, { "--no-optional-locks", "status", "--porcelain" }))
	end
	return info
end

local add = ya.sync(function(st, roots, infos)
	for path, root in pairs(roots) do
		st.roots[path] = root or nil
		st.infos[path] = infos[path]
	end
	ui.render()
end)

local function retry(job)
	return ya.co(function()
		for _, file in ipairs(job.files) do
			coroutine.yield(file, { retry = true })
		end
	end)
end

local function setup(st, opts)
	st.roots = {}
	st.infos = {}

	opts = opts or {}
	local order = opts.order or 1600
	local signs = {
		repo = opts.sign or "\u{f02a2}",
		wip = opts.wip_sign or "\u{f040}",
		unpushed = opts.unpushed_sign or "\u{f062}",
	}
	local styles = {
		synced = opts.synced_style or ui.Style():fg("#a6e3a1"),
		repo = opts.style or ui.Style():fg("#fab387"),
		wip = opts.wip_style or ui.Style():fg("#f9e2af"),
		unpushed = opts.unpushed_style or ui.Style():fg("#89b4fa"),
	}

	Linemode:children_add(function(self)
		local file = self._file
		local path = tostring(file.url)
		if not file.in_current or not file.cha.is_dir or not st.roots[path] then
			return ""
		end

		local info = st.infos[path] or {}
		local wip = (info.changed or 0) > 0
		local unpushed = (info.ahead or 0) > 0
		local items = { { signs.repo, (wip or unpushed) and styles.repo or styles.synced } }
		if wip then
			items[#items + 1] = { signs.wip, styles.wip }
		end
		if unpushed then
			items[#items + 1] = { signs.unpushed, styles.unpushed }
		end

		-- Each sign is followed by a space, like in git.yazi: terminals such as kitty
		-- draw a Nerd Font icon at full width only when a space comes after it
		local spans = { " " }
		for _, item in ipairs(items) do
			local text = item[1] .. " "
			-- Like git.yazi, the hovered line is drawn without colors
			spans[#spans + 1] = file.is_hovered and text or ui.Span(text):style(item[2])
		end
		return ui.Line(spans)
	end, order)
end

local function fetch(_, job)
	local roots, infos = {}, {}
	for _, file in ipairs(job.files) do
		local path = tostring(file.url)
		roots[path] = is_root(file.url)
		if roots[path] then
			infos[path] = summary(file.url)
		end
	end
	add(roots, infos)
	return retry(job)
end

return { setup = setup, fetch = fetch }
