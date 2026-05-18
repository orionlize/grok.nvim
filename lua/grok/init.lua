local M = {}

local config = require("grok.config")
local terminal = require("grok.terminal")

---Setup the plugin
---@param opts? grok.Config
function M.setup(opts)
  config.setup(opts or {})
end

-- Public API ---------------------------------------------------

---Toggle the Grok sidebar terminal
M.toggle = terminal.toggle

---Send raw text/prompt to the Grok terminal
---@param text string
---@param submit? boolean
M.send = terminal.send

---Send current file as @file context (user can continue typing the question)
M.send_file = terminal.send_file

---Send visual selection as code block with location info
M.send_selection = terminal.send_selection

---Send a full prompt (auto-submits)
---@param prompt string
M.send_prompt = terminal.send_prompt

-- User Commands ------------------------------------------------

if not vim.g.grok_commands_created then
  vim.g.grok_commands_created = true

  vim.api.nvim_create_user_command("Grok", function()
    M.toggle()
  end, { desc = "Toggle Grok CLI sidebar terminal" })

  vim.api.nvim_create_user_command("GrokToggle", function()
    M.toggle()
  end, { desc = "Toggle Grok CLI sidebar terminal" })

  vim.api.nvim_create_user_command("GrokSend", function(opts)
    -- Detect visual selection reliably (both via range and current mode)
    local in_visual = opts.range > 0 or vim.fn.mode():match("[vV\x16]")

    if in_visual then
      M.send_selection() -- directly sends @file:xx-yy  (no prompt)
    else
      vim.ui.input({ prompt = "Grok prompt: " }, function(input)
        if input and input ~= "" then
          M.send_prompt(input)
        end
      end)
    end
  end, {
    desc = "Send selection (range) or prompt to Grok",
    range = true,
  })

  vim.api.nvim_create_user_command("GrokFile", function()
    M.send_file()
  end, { desc = "Send current file path to Grok as context (@file)" })

  vim.api.nvim_create_user_command("GrokSelection", function()
    M.send_selection()
  end, { desc = "Send visual selection to Grok (code block)" })
end

-- Recommended keymaps (best practice) -----------------------------

-- Put these in your own config (e.g. lua/custom/plugins/grok.lua).
-- We recommend using Lua functions directly for visual mode to avoid range issues.

-- Normal mode
--   { "<leader>gg", function() require("grok").toggle() end, desc = "Grok 侧边栏" },
--   { "<leader>g.", function()
--       vim.ui.input({ prompt = "Grok prompt: " }, function(input)
--         if input and input ~= "" then require("grok").send_prompt(input) end
--       end)
--     end, desc = "发送 Prompt 到 Grok" },
--   { "<leader>g,", function() require("grok").send_file() end, desc = "发送当前文件 @path" },

-- Visual mode (直接发送 @file:line-range ，不弹 prompt)
--   { "<leader>g.", function() require("grok").send_selection() end, desc = "发送选中范围到 Grok", mode = "v" },

return M
