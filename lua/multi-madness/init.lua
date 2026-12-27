local M = {}

M.follow = require("multi-madness.follow")
M.make_plus_mappings = function()
  require("multi-madness.make_plus_mappings")
end
M.repeat_motion = require("multi-madness.repeat_motion")

-- Place a cursor on all instances of the current word / visual selection in the
-- motion's range
M.cword = {
  normal_operator = require("multi-madness.cword.normal").operator,
  normal_line = function()
    M.cword.normal_operator("_")
  end,
  visual_operator = require("multi-madness.cword.visual").operator,
  visual_line = function()
    M.cword.visual_operator("_")
  end,
}

local rotate_normal = require("multi-madness.rotate.normal").operator
local rotate_visual = require("multi-madness.rotate.visual").operator
M.rotate_forward = {
  normal_operator = function(motion)
    rotate_normal(true, motion)
  end,
  normal_line = function()
    rotate_normal(true, "_")
  end,
  visual_operator = function()
    rotate_visual(true)
  end,
}
M.rotate_backward = {
  normal_operator = function(motion)
    rotate_normal(false, motion)
  end,
  normal_line = function()
    rotate_normal(false, "_")
  end,
  visual_operator = function()
    rotate_visual(false)
  end,
}
return M
