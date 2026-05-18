---@class grok.Config
---@field cmd? string|table Command to run grok CLI (default "grok")
---@field args? string[] Extra arguments for grok command
---@field win? snacks.terminal.Opts| {position?: "left"|"right"|"bottom"|"top", width?: number, height?: number}
---@field auto_insert? boolean Enter insert mode when opening or (re-)focusing the terminal window (via WinEnter)
---@field send_on_open? boolean Focus the Grok terminal window before sending text
---@field send_delay? number Milliseconds to wait after focusing before sending text
---@field enter_input_mode? boolean Send ESC+"i" to robustly enter Grok CLI's Insert mode (handles its vim-like Normal/Insert states). Disable only if you experience unwanted behavior from ESC in special TUI screens.
local defaults = {
  cmd = "grok",
  args = {},
  win = {
    position = "right",
    width = 0.25,
  },
  auto_insert = true,
  send_on_open = true,
  send_delay = 65,
  enter_input_mode = true,
}

local M = {
  defaults = defaults,
  options = vim.deepcopy(defaults),
}

---Merge user config with defaults
---@param opts? grok.Config
function M.setup(opts)
  M.options = vim.tbl_deep_extend("force", M.defaults, opts or {})
  return M.options
end

function M.get()
  return M.options
end

return M
