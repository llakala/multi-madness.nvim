-- Place a cursor on all instances of the current word / visual selection in the
-- motion's range

local M = {}

M.normal_operator = require("multi-madness.cword.normal").operator
M.normal_line = function()
  M.normal_operator("_")
end

M.visual_operator = require("multi-madness.cword.visual").operator
M.visual_line = function()
  M.visual_operator("_")
end

return M
