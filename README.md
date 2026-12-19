# `multi-madness.nvim`

**multi-madness.nvim** exposes several custom operators that provide a more powerful multicursor workflow.

Neovim 0.13 comes with first-class multicursor support, but its default operators are fairly minimal. I wanted
bindings that **do what I mean** and don't require placing a manual set of cursors.

# Installation

Install the plugin with your plugin manager of choice, and bind the operators to your desired keybinds.
```lua
-- or lazy.nvim, nix, lz.n, etc
vim.pack.add("https://github.com/llakala/multi-madness.nvim")
local multi_madness = require("multi-madness")

-- Example binds

vim.keymap.set({ "n", "x" }, "q", "<Nop>")
multi_madness.make_plus_mappings()

vim.keymap.set({ "n", "x" }, "g/", "q/")
vim.keymap.set({ "n", "x" }, "g?", "q?")
vim.keymap.set({ "n", "x" }, "g:", "q:")

vim.keymap.set("n", "qc", multi_madness.cword.normal_operator)
vim.keymap.set("n", "qcc", multi_madness.cword.normal_line)
vim.keymap.set("x", "qc", multi_madness.cword.visual_operator)
vim.keymap.set("x", "qcc", multi_madness.cword.visual_line)

vim.keymap.set("n", "qn", multi_madness.rotate_forward.normal_operator)
vim.keymap.set("n", "qnn", multi_madness.rotate_forward.normal_line)
vim.keymap.set("x", "qn", multi_madness.rotate_forward.visual_operator)
vim.keymap.set("n", "qp", multi_madness.rotate_backward.normal_operator)
vim.keymap.set("n", "qpp", multi_madness.rotate_backward.normal_line)
vim.keymap.set("x", "qp", multi_madness.rotate_backward.visual_operator)

vim.keymap.set({ "n", "x" }, "qf", multi_madness.follow.toggle)
vim.keymap.set({ "n", "x" }, "qF", multi_madness.follow.toggle_once)

vim.keymap.set("n", "qx", multi_madness.repeat_motion.normal_operator)
vim.keymap.set("n", "qxx", multi_madness.repeat_motion.normal_line)
vim.keymap.set("x", "qx", multi_madness.repeat_motion.visual_operator)
vim.keymap.set({ "n", "x" }, "zq", "<Nop>")
```

# Operators

Documentation coming soon!
