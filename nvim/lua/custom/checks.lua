-- Project checks (lint / build) -> quickfix list (errors only), shown in Trouble.
-- Runs the project's mise task (`mise run lint|build`), falling back to `pnpm run lint|build`.
-- Each check keeps its own list; navigate with <C-n>/<C-p> or in the Trouble view.
local M = {}

---@class Check
---@field name string
---@field title string
---@field items table[]
---@field state? 'running'|'done'
---@field proc? vim.SystemObj
---@field pending integer on-save re-runs in flight
---@field root? string

---@type table<string, Check>
local checks = {}
for _, name in ipairs { 'lint', 'build' } do
  checks[name] = { name = name, title = 'project ' .. name, items = {}, pending = 0 }
end

local function redraw()
  vim.cmd.redrawstatus { bang = true }
end

local function notify(c, msg, level)
  vim.notify(msg, level, { title = c.title })
end

local function project_root()
  -- Real path matches tool output casing (~/Projects vs ~/projects); sonarjs breaks otherwise
  return vim.uv.fs_realpath(vim.fs.root(0, { 'package.json' }) or vim.uv.cwd())
end

-- `mise run <task>` when the project defines it, else `pnpm run <task>`.
local function task_cmd(root, task, extra)
  local has_mise = vim.system({ 'mise', 'tasks', 'info', task }, { cwd = root }):wait().code == 0
  local cmd = has_mise and { 'mise', 'run', task } or { 'pnpm', 'run', task }
  return vim.list_extend(cmd, extra or {})
end

-- ── Trouble view ────────────────────────────────────────────────────────────

local function showing(c)
  return vim.fn.getqflist({ title = 0 }).title == c.title
end

local function show(c)
  vim.fn.setqflist({}, ' ', { title = c.title, items = c.items })
  -- Options are explicit so the global Trouble config can't change this view:
  -- auto_preview off: moving in the list must not hijack the main window
  -- follow off: errors with "Invalid cursor line" when jumping from a maximized Trouble window
  require('trouble').open { mode = 'qflist', auto_preview = false, follow = false, focus = true }
end

-- Updates a check's items and the quickfix list if that check is the one shown.
local function set_items(c, items)
  c.items = items
  if showing(c) then
    local idx = math.min(vim.fn.getqflist({ idx = 0 }).idx, math.max(#items, 1))
    vim.fn.setqflist({}, 'r', { items = items, idx = idx })
    if package.loaded['trouble'] then
      require('trouble').refresh 'qflist'
    end
  end
end

function M.toggle(name)
  local c = checks[name]
  local trouble = require 'trouble'
  if trouble.is_open 'qflist' and showing(c) then
    trouble.close 'qflist'
  else
    show(c)
  end
end

-- ── Parsers ─────────────────────────────────────────────────────────────────

-- ESLint JSON output -> items (errors only); nil when the output isn't ESLint JSON.
local function parse_eslint(stdout)
  local json = (stdout or ''):match '(%[.*%])' -- skip "$ ..." headers from pnpm/mise
  local ok, data = pcall(vim.json.decode, json or '')
  if not ok or type(data) ~= 'table' then
    return nil
  end
  local items = {}
  for _, f in ipairs(data) do
    for _, m in ipairs(f.messages or {}) do
      if m.severity == 2 then
        table.insert(items, {
          filename = f.filePath,
          lnum = m.line or 1,
          col = m.column or 1,
          text = m.message .. (m.ruleId and (' [' .. m.ruleId .. ']') or ''),
          type = 'E',
        })
      end
    end
  end
  return items
end

-- Build output (tsc / nest / Angular esbuild) -> items (errors only).
local function parse_build(output, root)
  local items, seen = {}, {}
  local pending -- esbuild prints the message first and the location on a later line
  local function add(file, lnum, col, text)
    file = vim.startswith(file, '/') and file or (root .. '/' .. file)
    local key = table.concat({ file, lnum, col, text }, ':')
    if not seen[key] then
      seen[key] = true
      table.insert(items, { filename = file, lnum = tonumber(lnum), col = tonumber(col), text = text, type = 'E' })
    end
  end
  for line in output:gsub('\27%[[%d;]*m', ''):gmatch '[^\r\n]+' do
    local f, l, c, code, msg = line:match '^%s*(.-)%((%d+),(%d+)%): error (TS%d+): (.*)$' -- tsc --pretty false
    if not f then
      f, l, c, code, msg = line:match '^%s*(.-):(%d+):(%d+) %- error (TS%d+): (.*)$' -- tsc pretty / nest
    end
    if f then
      add(f, l, c, msg .. ' [' .. code .. ']')
      pending = nil
    else
      local esb = line:match '%[ERROR%] (.*)$' -- ✘ [ERROR] TS2322: msg [plugin angular-compiler]
      if esb then
        local ecode, emsg = esb:gsub('%s*%[plugin [^%]]+%]$', ''):match '^(%S+): (.*)$'
        pending = ecode and (emsg .. ' [' .. ecode .. ']') or esb
      elseif pending then
        local pf, pl, pc = line:match '^%s+(%S+):(%d+):(%d+):?$'
        if pf then
          add(pf, pl, pc, pending)
          pending = nil
        end
      end
    end
  end
  return items
end

-- ── Running ────────────────────────────────────────────────────────────────

local function summary(c, items, secs)
  local files = {}
  for _, i in ipairs(items) do
    files[i.filename] = true
  end
  local label = c.name:gsub('^%l', string.upper)
  if #items == 0 then
    notify(c, ('%s finished in %.1fs: no errors 🎉'):format(label, secs))
  else
    notify(c, ('%s finished in %.1fs: %d error(s) in %d file(s)'):format(label, secs, #items, vim.tbl_count(files)), vim.log.levels.WARN)
  end
end

-- Runs cmd for check c; on_done(res) runs on the main loop unless stopped/superseded.
local function start(c, cmd, root, opts, on_done)
  if c.proc then
    c.proc:kill 'sigterm'
  end
  c.root = root
  c.state = 'running'
  redraw()
  notify(c, 'Running ' .. table.concat(cmd, ' ', 1, 3) .. '...')
  local started = vim.uv.hrtime()
  local this
  this = vim.system(cmd, vim.tbl_extend('force', { cwd = root, text = true }, opts or {}), function(res)
    vim.schedule(function()
      if c.proc ~= this then
        return
      end
      c.proc = nil
      c.state = 'done'
      on_done(res, (vim.uv.hrtime() - started) / 1e9)
      redraw()
    end)
  end)
  c.proc = this
end

-- Re-lints a saved file and replaces its entries in the lint list.
local function relint(c, file)
  c.pending = c.pending + 1
  redraw()
  vim.system({ 'pnpm', 'exec', 'eslint', '-f', 'json', file }, { cwd = c.root, text = true }, function(res)
    vim.schedule(function()
      c.pending = math.max(c.pending - 1, 0)
      local fresh = parse_eslint(res.stdout)
      if fresh and c.state == 'done' then
        local items = vim.tbl_filter(function(i)
          return i.filename ~= file
        end, c.items)
        set_items(c, vim.list_extend(items, fresh))
        notify(c, #c.items == 0 and 'Lint: all errors fixed 🎉' or ('Lint: %d error(s) left'):format(#c.items))
      end
      redraw()
    end)
  end)
end

function M.lint(opts)
  opts = opts or {}
  local c, root = checks.lint, project_root()
  -- Cache outside the repo; only changed files get re-linted (e.g. Cockpit 32s -> 1.5s)
  local cache = vim.fn.stdpath 'cache' .. '/project-lint/' .. root:gsub('[/\\:]', '%%')
  vim.fn.mkdir(vim.fs.dirname(cache), 'p')
  if opts.fresh then
    os.remove(cache)
  end
  local cmd = task_cmd(root, 'lint', { '-f', 'json', '--cache', '--cache-strategy', 'content', '--cache-location', cache })
  start(c, cmd, root, nil, function(res, secs)
    local items = parse_eslint(res.stdout)
    if not items then
      c.state = nil
      return notify(c, 'Lint failed:\n' .. (res.stderr or res.stdout or ''), vim.log.levels.ERROR)
    end
    set_items(c, items)
    summary(c, items, secs)

    vim.api.nvim_create_autocmd('BufWritePost', {
      group = vim.api.nvim_create_augroup('project_lint', { clear = true }),
      callback = function(ev)
        local file = vim.uv.fs_realpath(vim.api.nvim_buf_get_name(ev.buf))
        if file and c.state == 'done' and vim.startswith(file, root .. '/') then
          relint(c, file)
        end
      end,
    })

    if #items > 0 then
      show(c)
    end
  end)
end

function M.build()
  local c, root = checks.build, project_root()
  -- No colors/spinners so the output is parseable
  local env = { NO_COLOR = '1', FORCE_COLOR = '0', CI = '1' }
  start(c, task_cmd(root, 'build'), root, { env = env }, function(res, secs)
    local output = (res.stdout or '') .. '\n' .. (res.stderr or '')
    local items = parse_build(output, root)
    set_items(c, items)
    if res.code ~= 0 and #items == 0 then
      local tail = table.concat(vim.list_slice(vim.split(vim.trim(output), '\n'), -15), '\n')
      return notify(c, ('Build failed (exit %d), no errors parsed:\n%s'):format(res.code, tail), vim.log.levels.ERROR)
    end
    summary(c, items, secs)
    if #items > 0 then
      show(c)
    end
  end)
end

function M.stop(name)
  for n, c in pairs(checks) do
    if not name or n == name then
      if c.proc then
        c.proc:kill 'sigterm'
        c.proc = nil
      end
      c.state = nil
      if n == 'lint' then
        pcall(vim.api.nvim_del_augroup_by_name, 'project_lint')
      end
      notify(c, n:gsub('^%l', string.upper) .. ': stopped')
    end
  end
  redraw()
end

-- Statusline text, e.g. "lint:3 build…": "…" while running, ":N" errors once done.
function M.status()
  local parts = {}
  for _, n in ipairs { 'lint', 'build' } do
    local c = checks[n]
    if c.state == 'running' then
      table.insert(parts, n .. '…')
    elseif c.state == 'done' then
      table.insert(parts, n .. ':' .. #c.items .. (c.pending > 0 and '…' or ''))
    end
  end
  return table.concat(parts, ' ')
end

-- Exposed for tests
M._parse_build = parse_build

return M
