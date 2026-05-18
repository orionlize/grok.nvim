# grok.nvim

> 使用 [snacks.nvim](https://github.com/folke/snacks.nvim) 在 Neovim 右侧边栏打开 **grok CLI**，并支持一键将文件路径或选中代码发送到输入框。

一个轻量、专注的 Neovim 插件，专为 [xAI Grok CLI](https://x.ai/cli)（官方 Grok Build 或社区 grok-cli）设计。

---

## ✨ 功能特性

- **侧边栏 Terminal**：基于 `Snacks.terminal` 实现持久化右侧（可配置）grok CLI 窗口
- **发送文件路径**：一键发送 `@path/to/file.lua ` 到 grok 输入框（grok CLI 原生支持 `@` 语法注入上下文）
- **发送选中代码**：只发送 `@文件:行范围` 引用（例如 `@src/main.lua:42-67 `），由 Grok CLI 自己读取精确范围，输入框不自动提交
- **简单命令**：`:Grok`、`:GrokSend`、`GrokFile` 等
- **零依赖**（仅需 `snacks.nvim`）

---

## 📦 安装

使用 [lazy.nvim](https://github.com/folke/lazy.nvim)：

```lua
{
  "orionlize/grok.nvim",
  dependencies = { "folke/snacks.nvim" },
  cmd = { "Grok", "GrokToggle", "GrokSend", "GrokFile", "GrokSelection" },
  keys = {
    { "<leader>gg", "<cmd>GrokToggle<cr>", desc = "Grok 侧边栏" },
    { "<leader>g.", "<cmd>GrokSend<cr>", desc = "发送选中范围到 Grok", mode = { "n", "v" } },
    { "<leader>g,", "<cmd>GrokFile<cr>", desc = "发送当前文件到 Grok" },
  },
  config = function()
    require("grok").setup({
      -- 可选配置，见下方
    })
  end,
}
```

---

## ⚙️ 配置

```lua
require("grok").setup({
  cmd = "grok",                    -- 你的 grok CLI 命令（可改为完整路径）
  args = {},                       -- 额外参数，例如 { "--model", "grok-4" }
  win = {
    position = "right",            -- "left" | "right" | "bottom"
    width = 0.25,                  -- 侧边栏宽度（0~1 或固定列数）
    -- wo = { winbar = "🤖 Grok" },   -- 如需标题可取消注释此行
  },
  auto_insert = true,              -- 打开或聚焦终端窗口时自动进入插入模式（支持侧边栏 WinEnter 切换）
  send_on_open = true,             -- 发送内容后自动 focus 到终端
  -- wrap_selection 已移除，选中内容现在只发送 @file:range 引用
})
```

### 推荐的 grok CLI

- **官方**：`grok` (xAI Grok Build) — 需要 SuperGrok Heavy
- **社区流行**：`grok` from [superagent-ai/grok-cli](https://github.com/superagent-ai/grok-cli)

安装后确保 `grok` 在 `$PATH` 中即可。

---

## 🚀 使用方法

### 基础命令

| 命令                | 说明                                      | 模式          |
|---------------------|-------------------------------------------|---------------|
| `:Grok` / `:GrokToggle` | 切换 grok 侧边栏                         | normal        |
| `:GrokSend`         | 发送可视选中内容（或弹出输入框）          | normal + visual |
| `:GrokFile`         | 发送当前文件路径（`@file.lua `）          | normal        |
| `:GrokSelection`    | 专门发送当前可视选中                      | normal        |

### 推荐快捷键（复制到自己配置）

```lua
-- 在 lazy.nvim 的 keys 或单独的 keymap 文件中
vim.keymap.set("n", "<leader>gg", "<cmd>GrokToggle<cr>", { desc = "Grok 侧边栏" })
vim.keymap.set({ "n", "v" }, "<leader>g.", "<cmd>GrokSend<cr>", { desc = "发送选中范围引用到 Grok" })
vim.keymap.set("n", "<leader>g,", "<cmd>GrokFile<cr>", { desc = "发送文件到 Grok" })
vim.keymap.set("v", "<leader>g.", "<cmd>GrokSend<cr>", { desc = "发送选中范围引用到 Grok" })
```

### 典型工作流

1. 按 `<leader>gg` 打开右侧 grok 终端（第一次会启动 CLI 并登录）
2. 在代码中选中一段函数 → 按 `<leader>g.`
3. 插件会在 grok 输入框插入精确的范围引用，例如：

   ```
   @src/utils/auth.lua:42-58 
   ```

4. 你可以在后面继续输入问题（例如“请解释并优化”），然后按回车
5. 想让 grok 看整个文件：光标在文件里，按 `<leader>g,`，然后输入问题

---

## 🔧 高级用法

### 同时支持多个 grok 会话

目前插件默认使用一个持久化终端（基于 cwd + cmd）。如需多个实例，可在 `Snacks.terminal` 层面传入不同的 `count`。

### 自定义发送格式

选中内容现在默认只发送 `@file:line-range` 引用（利用 Grok CLI 自身的文件读取能力）。如需调整格式，可修改 `lua/grok/terminal.lua` 中的 `M._format_range` 和 `send_selection`。

### 与 edgy.nvim 完美配合

如果你用 [edgy.nvim](https://github.com/folke/edgy.nvim) 管理侧边栏，snacks 的 `ft = "snacks_terminal"` 会自动被识别。

---

## ❓ FAQ

**Q: 为什么发送后 grok 没有立即执行？**  
A: 默认是把内容**插入输入框**（不自动加回车），方便你继续编辑。想自动提交可传 `submit=true`（内部 API）。

**Q: 支持官方 grok 还是社区 grok-cli？**  
A: 都支持。只要命令叫 `grok` 并且接受 stdin / 交互输入就行。

**Q: 如何指定模型？**  
A: 用 `args = { "--model", "grok-4" }` 或启动后在 grok TUI 里切换。

**Q: 想改成左侧边栏？**  
A: `win = { position = "left", width = 0.25 }`

**Q: 发送时偶尔出现多余的 "i" 字符？**  
A: 已修复（使用 `ESC + i` 序列可靠进入 Grok TUI 的 Insert 模式）。更新插件后该问题应消失。如仍偶发，可尝试调大 `send_delay` 或在特殊界面时临时关闭 `enter_input_mode`。

---

## 🤝 贡献

欢迎 Issue 和 PR！

- 更智能的上下文注入（诊断、git diff 等）
- snacks picker 集成（直接从文件树发文件）
- 多会话支持
- 更好的状态通知

---

## 📜 License

MIT

---

## 致谢

- [snacks.nvim](https://github.com/folke/snacks.nvim) 提供的极致终端体验
- [nvim-aider](https://github.com/GeorgesAlkhouri/nvim-aider) 和 [sidekick.nvim](https://github.com/folke/sidekick.nvim) 的优秀设计参考
- xAI Grok 团队和所有 grok CLI 贡献者

---

**English Version**

A lightweight Neovim plugin that opens the **Grok CLI** in a snacks.nvim sidebar terminal and provides convenient commands to send the current file path (`@file`) or a compact `@file:line-range` reference for the visual selection directly into the input box (Grok will read the range itself).

See the Chinese section above for full documentation. The API is identical.

```lua
require("grok").setup({ win = { position = "right", width = 0.25 } })
```
