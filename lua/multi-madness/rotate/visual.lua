local M = {}
local shared = require("multi-madness.rotate.shared")

local ns = vim.api.nvim_create_namespace("nvim.multicursor")
local cursor_ns = vim.api.nvim_create_namespace("nvim.multicursor.cursor")
local visual_ns = vim.api.nvim_create_namespace("nvim.multicursor.visual")

M.operator = function(forward)
  if vim.v.cascading then
    return
  end

  local cursor_extmarks = vim.api.nvim_buf_get_extmarks(0, cursor_ns, 0, -1)
  local visual_extmarks = vim.api.nvim_buf_get_extmarks(0, visual_ns, 0, -1, { details = true })
  if #visual_extmarks == 0 then
    return
  end

  local distance = (forward and 1 or -1) * vim.v.count1
  -- `!` flag is needed to prevent https://github.com/neovim/neovim/issues/42263
  vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx!", false)
  local primary_start = vim.pos.cursor(0, vim.api.nvim_buf_get_mark(0, "<"))
  local primary_end = vim.pos.cursor(0, vim.api.nvim_buf_get_mark(0, ">"))

  ---@type CursorMeta[]
  local cursors = {}
  local primary_placed = false
  for i, mark in ipairs(visual_extmarks) do
    local cursor_pos = vim.pos.extmark(0, cursor_extmarks[i][2], cursor_extmarks[i][3])
    local range_start = vim.pos.extmark(0, mark[2], mark[3])
    local range_end = vim.pos.extmark(0, mark[4].end_row, mark[4].end_col)
    ---@type vim.Range
    local range = vim.range(range_start, range_end)

    ---@type CursorMeta
    local cursor = {
      range = range,
      text = vim.api.nvim_buf_get_text(0, range:to_extmark()),
      start_offset = range_start:to_offset(),
      end_offset = range_end:to_offset(),
      cursor_offset = cursor_pos:to_offset(),
    }
    if range_start == primary_start then
      cursor.primary = true
      primary_placed = true
    end

    cursors[i] = cursor
  end

  --- if there's not a multicursor underneath the primary, add it to the list
  --- of cursors to be moved. Keeping the list sorted preserves our axioms
  --- about iterating backwards
  if not primary_placed then
    local cursor_pos = vim.pos.cursor(0)
    if vim.fn.visualmode() == "V" then
      primary_end[2] = #vim.fn.getline(primary_end[1]) - 1
    end
    local primary_range = vim.range.mark(0, primary_start[1] + 1, primary_start[2], primary_end[1] + 1, primary_end[2])

    local primary = {
      range = primary_range,
      text = vim.api.nvim_buf_get_text(0, primary_range:to_extmark()),
      start_offset = primary_start:to_offset(),
      end_offset = primary_end:to_offset(),
      cursor_offset = cursor_pos:to_offset(),
      primary = true,
    }

    local index = vim.list.bisect(cursors, primary, {
      ---@param cursor CursorMeta
      key = function(cursor)
        return cursor.cursor_offset
      end,
    })
    table.insert(cursors, index, primary)
  end

  -- delete all existing cursors, then rotate each cursor
  vim.api.nvim_buf_clear_namespace(0, ns, 0, -1)
  shared.apply_rotation(cursors, primary_placed, distance)
end

return M
