local M = {}
local ns = vim.api.nvim_create_namespace("nvim.multicursor")

---@class (exact) CursorMeta
---@field range vim.Range
---@field text string[]
---@field start_offset integer
---@field end_offset integer
---@field cursor_offset integer
---@field primary boolean?

---@param cursors CursorMeta[]
M.apply_rotation = function(cursors, primary_placed, distance)
  -- Applies rotations in reverse buffer order, so previous cursors don't
  -- invalidate the ranges of later cursors
  for i = #cursors, 1, -1 do
    local cursor = cursors[i]
    local range = cursor.range
    local next_cursor = cursors[(i - distance - 1) % #cursors + 1]
    vim.api.nvim_buf_set_text(0, range[1], range[2], range[3], range[4], next_cursor.text)

    local pos
    if next_cursor.cursor_offset < next_cursor.start_offset or next_cursor.cursor_offset > next_cursor.end_offset then
      -- next cursor is outside of its range, ignore its offset
      pos = vim.pos.offset(0, cursor.start_offset)
    else
      pos = vim.pos.offset(0, cursor.start_offset + next_cursor.cursor_offset - next_cursor.start_offset)
    end

    -- Preserve whether there was a multicursor underneath the primary
    if not cursor.primary or primary_placed then
      vim.api.nvim_buf_set_extmark(0, ns, pos:to_extmark())
    end
    if cursor.primary then
      vim.api.nvim_win_set_cursor(0, pos:to_cursor())
    end
  end
end

return M
