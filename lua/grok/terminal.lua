local M = {}

local config = require("grok.config")

-- Track grok terminal buffers so the single WinEnter handler knows which ones
-- deserve automatic `startinsert` on window focus.
local grok_term_bufs = {}

-- Use a vim.g flag so the WinEnter handler is installed only once even if the
-- Lua module is re-required (common during development / :Lazy reload).
if vim.g.grok_focus_autocmd_installed == nil then
  vim.g.grok_focus_autocmd_installed = false
end

local function ensure_snacks()
  if not Snacks or not Snacks.terminal then
    error("grok.nvim requires folke/snacks.nvim (terminal module). Please install it first.")
  end
end

---Register a grok terminal buffer and install an autocmd that, on focus
---(WinEnter/BufEnter/BufWinEnter), ensures:
---  1. Neovim is in terminal-job mode
---  2. The inner Grok TUI prompt is activated (ESC+i when enter_input_mode=true)
---This fulfills "聚焦到 grok terminal 时直接进入编辑态" even after double-Esc.
---@param term snacks.terminal
local function ensure_auto_insert_on_focus(term)
  local cfg = config.get()
  if not cfg.auto_insert then
    return
  end
  if not term or not term.buf or not vim.api.nvim_buf_is_valid(term.buf) then
    return
  end

  local buf = term.buf

  -- Prune any wiped buffers (defensive)
  for b in pairs(grok_term_bufs) do
    if not vim.api.nvim_buf_is_valid(b) then
      grok_term_bufs[b] = nil
    end
  end
  grok_term_bufs[buf] = true

  -- When this particular terminal buffer is wiped (rare for persistent grok term),
  -- remove it from the watch list so a future new buffer can take over cleanly.
  vim.api.nvim_create_autocmd("BufWipeout", {
    buffer = buf,
    once = true,
    group = vim.api.nvim_create_augroup("grok_terminal_focus", { clear = false }),
    callback = function()
      grok_term_bufs[buf] = nil
    end,
  })

  -- Install the (global) handler only once, even across module reloads.
  if vim.g.grok_focus_autocmd_installed then
    return
  end

  vim.api.nvim_create_autocmd({ "WinEnter", "BufEnter", "BufWinEnter" }, {
    group = vim.api.nvim_create_augroup("grok_terminal_focus", { clear = false }),
    callback = function()
      local current = vim.api.nvim_get_current_buf()
      if not grok_term_bufs[current] or vim.bo[current].buftype ~= "terminal" then
        return
      end

      -- On every focus of the grok terminal buffer, ensure two things:
      --   1. Neovim is in terminal-job mode (keys are passed through)
      --   2. The inner Grok TUI's prompt is active (the real reason "Tab" was needed)
      -- We now do the inner ESC+i **unconditionally** on focus (when enabled),
      -- not only on recovery from normal mode. This matches the original request
      -- "聚焦到 grok terminal 时直接进入编辑态".
      vim.defer_fn(function()
        local c = vim.api.nvim_get_current_buf()
        if not grok_term_bufs[c] or vim.bo[c].buftype ~= "terminal" then
          return
        end

        -- 1. Clean Neovim-side recovery (no stray characters injected)
        if vim.fn.mode() ~= "t" then
          vim.cmd("silent! startinsert")
        end

        -- 2. Force Grok inner TUI into input/edit mode via the same ESC+i sequence
        --    that the send path uses. This is what activates the prompt widget.
        local cfg = config.get()
        if cfg.enter_input_mode then
          local chan = vim.b[c].terminal_job_id or vim.bo[c].channel
          if chan and chan > 0 then
            -- Give the TUI time to process the window focus / possible redraw
            vim.defer_fn(function()
              if vim.api.nvim_get_current_buf() == c then
                vim.fn.chansend(chan, "\x1b" .. "i")
              end
            end, 35)
          end
        end
      end, 12)
    end,
    desc = "grok.nvim: on focus ensure Neovim terminal mode and activate Grok TUI input prompt via ESC+i (when enter_input_mode=true)",
  })

  vim.g.grok_focus_autocmd_installed = true
end

---Get or create the grok terminal instance (persistent by cmd + cwd)
---@return snacks.terminal?
local function get_term()
  local cfg = config.get()
  local cmd = cfg.cmd
  if type(cmd) == "table" then
    cmd = vim.deepcopy(cmd)
  end

  local args = cfg.args or {}
  if type(cmd) == "string" and #args > 0 then
    cmd = { cmd, unpack(args) }
  elseif type(cmd) == "table" then
    for _, a in ipairs(args) do
      table.insert(cmd, a)
    end
  end

  -- Use Snacks.terminal.get with a stable id (grok + cwd)
  local term, created = Snacks.terminal.get(cmd, {
    cwd = vim.fn.getcwd(),
    start_insert = cfg.auto_insert,
    auto_insert = cfg.auto_insert,
    win = cfg.win,
  })

  ensure_auto_insert_on_focus(term)
  return term, created
end

---Ensure the grok sidebar is visible (toggle or open)
---@return snacks.terminal?
function M.toggle()
  ensure_snacks()
  local cfg = config.get()
  local cmd = cfg.cmd
  if type(cmd) == "table" then
    cmd = vim.deepcopy(cmd)
  end
  local args = cfg.args or {}
  if type(cmd) == "string" and #args > 0 then
    cmd = { cmd, unpack(args) }
  elseif type(cmd) == "table" then
    for _, a in ipairs(args) do
      table.insert(cmd, a)
    end
  end

  local term = Snacks.terminal.toggle(cmd, {
    cwd = vim.fn.getcwd(),
    start_insert = cfg.auto_insert,
    auto_insert = cfg.auto_insert,
    win = cfg.win,
  })

  ensure_auto_insert_on_focus(term)
  return term
end

---Get the terminal buffer's channel for sending input
---@param term snacks.terminal
---@return integer|nil
local function get_channel(term)
  if not term or not term.buf then
    return nil
  end
  local chan = vim.b[term.buf].terminal_job_id
    or vim.bo[term.buf].channel
  if chan and chan > 0 then
    return chan
  end
  return nil
end

---Core logic for sending to a modal TUI (Grok).
---Grok CLI uses vim-like modes (Normal / Insert). We use ESC+i to reliably enter input.
local function send_to_grok(term, chan, text, submit)
  local cfg = config.get()
  local delay = cfg.send_delay or 65

  if cfg.send_on_open then
    pcall(function()
      term:focus()
    end)
  end

  vim.defer_fn(function()
    local payload = submit and (text .. "\r") or text

    if cfg.enter_input_mode then
      -- Send ESC + "i" + content together.
      -- ESC first ensures the Grok TUI (which has vim-like Normal/Insert modes) is in Normal mode.
      -- Then "i" enters Insert mode so the text actually goes into the prompt input.
      -- This prevents stray "i" characters when the TUI was already in Insert mode.
      -- Combined in one chansend for maximum reliability across focus/defer timing.
      payload = "\x1b" .. "i" .. payload
    end

    vim.fn.chansend(chan, payload)
  end, delay)
end

---Send raw text to the grok terminal.
---We use a reliable sequence for modal TUIs like Grok CLI (vim-style Normal/Insert):
---  Focus → (ESC to Normal + i to Insert) → delay → send content (+ optional \r)
---@param text string
---@param submit? boolean default true (append \r to submit)
function M.send(text, submit)
  ensure_snacks()
  if not text or text == "" then
    return
  end

  submit = submit == nil and true or submit

  local term = get_term()
  if not term then
    vim.notify("Grok: failed to open terminal", vim.log.levels.ERROR)
    return
  end

  -- Show the window if hidden
  if term.hide then
    pcall(function()
      term:show()
    end)
  end

  local chan = get_channel(term)
  if not chan then
    -- Terminal still starting
    vim.defer_fn(function()
      chan = get_channel(term)
      if chan then
        send_to_grok(term, chan, text, submit)
      end
    end, 140)
    return
  end

  send_to_grok(term, chan, text, submit)
end

---Send the current buffer's file path as context (uses @file syntax that grok CLI understands)
function M.send_file()
  local filepath = vim.api.nvim_buf_get_name(0)
  if filepath == "" then
    vim.notify("Grok: current buffer has no file", vim.log.levels.WARN)
    return
  end

  local rel = vim.fn.fnamemodify(filepath, ":~:.")
  -- Use @ syntax which most grok CLIs (official + community) recognize for context
  local msg = "@" .. rel .. " "
  M.send(msg, false) -- do not auto-submit, let user continue typing the question
end

---Send a compact file:line-range reference to the Grok input box.
---Grok CLI can then intelligently read the exact range using its native @file support.
---Example output: "@src/main.lua:42-67 " or "@utils.ts:15:8-15:32 "
function M.send_selection()
  local filepath = vim.api.nvim_buf_get_name(0)
  local rel = filepath ~= "" and vim.fn.fnamemodify(filepath, ":~:.") or "buffer"

  -- Primary: '< '> marks (most common when using command or after visual selection)
  local start_pos = vim.fn.getpos("'<")
  local end_pos = vim.fn.getpos("'>")
  local sline, scol = start_pos[2], start_pos[3]
  local eline, ecol = end_pos[2], end_pos[3]

  if sline > 0 and eline > 0 then
    local range = M._format_range(sline, scol, eline, ecol)
    local msg = "@" .. rel .. range .. " "
    M.send(msg, false) -- put in input box, do not auto-submit
    return
  end

  -- Fallback when still inside visual mode (rare with our keymaps)
  local mode = vim.fn.mode()
  if mode:match("[vV\x16]") then
    local ok, region = pcall(vim.fn.getregion, vim.fn.getpos("v"), vim.fn.getpos("."), { type = mode })
    -- We don't need the text anymore, just the current cursor position for range
    local cur = vim.fn.getpos(".")
    local vpos = vim.fn.getpos("v")
    local vsline, vscol = vpos[2], vpos[3]
    local velin, vecol = cur[2], cur[3]

    local range = M._format_range(vsline, vscol, velin, vecol)
    local msg = "@" .. rel .. range .. " "
    M.send(msg, false)
    return
  end

  vim.notify("Grok: no visual selection found", vim.log.levels.WARN)
end

---Helper: turn line/col positions into a compact range string for @file syntax.
---Tries to produce nice output like:
---  :42-67
---  :15:8-15:32
---  :10          (whole line)
function M._format_range(sline, scol, eline, ecol)
  -- Treat huge columns (common in visual-line mode V) as "whole line"
  local function is_whole_line(col)
    return col <= 1 or col >= 1000
  end

  if sline == eline then
    if scol > 0 and ecol > 0 and not is_whole_line(scol) and not is_whole_line(ecol) and ecol ~= scol then
      return string.format(":%d:%d-%d:%d", sline, scol, eline, ecol)
    end
    return ":" .. sline
  else
    return string.format(":%d-%d", sline, eline)
  end
end

---Send arbitrary prompt (used by commands)
---@param prompt string
function M.send_prompt(prompt)
  if not prompt or prompt == "" then
    return
  end
  M.send(prompt, true)
end

-- Debug helpers (can be inspected with :lua print(vim.inspect(require("grok.terminal")._debug)) )
M._debug = {
  grok_term_bufs = grok_term_bufs,
  focus_handler_installed = vim.g.grok_focus_autocmd_installed,
}

return M
