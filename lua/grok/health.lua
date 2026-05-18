-- :checkhealth grok
local health = vim.health or require("vim.health")

local M = {}

function M.check()
  health.start("grok.nvim")

  -- Check snacks.nvim
  local has_snacks = pcall(require, "snacks")
  if has_snacks and Snacks and Snacks.terminal then
    health.ok("snacks.nvim is installed and has terminal module")
  else
    health.error("snacks.nvim is required (https://github.com/folke/snacks.nvim)")
  end

  -- Check if grok command exists in PATH
  local cmd = require("grok.config").get().cmd
  if type(cmd) == "table" then
    cmd = cmd[1]
  end

  if cmd and vim.fn.executable(cmd) == 1 then
    health.ok(cmd .. " found in PATH")
  else
    health.warn(
      (cmd or "grok") .. " not found in PATH.\n" ..
      "Install the official Grok CLI or superagent-ai/grok-cli.\n" ..
      "See README for installation instructions."
    )
  end

  health.info("Use :GrokToggle to open the sidebar. Recommended keymap: <leader>gg")
end

return M
