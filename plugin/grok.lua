-- grok.nvim plugin loader
-- This file is automatically sourced by Neovim when the plugin is loaded.

-- Prevent loading twice
if vim.g.loaded_grok_nvim == 1 then
  return
end
vim.g.loaded_grok_nvim = 1

-- The actual setup happens via require("grok").setup() in user's config.
-- We just ensure the module can be required without error here.
-- Commands are created in lua/grok/init.lua when the module is first loaded.
