local ns = vim.api.nvim_create_namespace("nvim.multicursor")
local M = {}

M.operator = function(motion)
  motion = motion or ""
  local mode = vim.fn.mode()
  local primary = vim.api.nvim_win_get_cursor(0)

  vim.o.operatorfunc = function(optype)
    local text = [[\C\V]]
    local text_len = 0
    local sel_start_vimpos = vim.fn.getpos("'<")
    local sel_end_vimpos = vim.fn.getpos("'>")

    -- fail if the cursor is off-line
    if sel_start_vimpos[4] ~= 0 or sel_end_vimpos[4] ~= 0 then
      -- note: this doesnt handle virtualedit very well, maybe fix
      vim.api.nvim_win_set_cursor(0, primary)
      return
    end

    -- get current visual selection
    local lines = vim.fn.getregion(sel_start_vimpos, sel_end_vimpos, { type = mode })
    for i, line in ipairs(lines) do
      if i ~= 1 then
        text = text .. [[\n]]
        text_len = text_len + 1
      end
      text_len = text_len + #line
      text = text .. vim.fn.escape(line, [[\]])
    end

    -- Add a newline to the end of the selection (unless the large column was
    -- marking v:maxcol)
    local sel_end_len = #vim.fn.getline(sel_end_vimpos[2])
    if sel_end_vimpos[3] > sel_end_len then
      if mode == "V" then
        sel_end_vimpos[3] = sel_end_len
      else
        text = text .. [[\n]]
        text_len = text_len + 1
      end
    end

    local sel_start = { sel_start_vimpos[2], sel_start_vimpos[3] - 1 }
    local sel_end = { sel_end_vimpos[2], sel_end_vimpos[3] - 1 }
    local sel_range = vim.range.mark(0, sel_start[1], sel_start[2], sel_end[1], sel_end[2])

    -- In visual line mode, preserve the cursor's position inside the match
    local cursor_offset
    local initial
    if mode == "V" then
      initial = primary
      local primary_offset = vim.pos.cursor(0, primary):to_offset()
      local sel_start_offset = vim.pos.cursor(0, sel_start):to_offset()
      cursor_offset = primary_offset - sel_start_offset
    else
      -- NOTE: in the case of a newline at sel_start, this doesn't handle
      -- correctly
      initial = sel_start
      cursor_offset = 0
    end

    local op_start = vim.api.nvim_buf_get_mark(0, "[")
    local op_end = vim.api.nvim_buf_get_mark(0, "]")
    if optype == "line" then
      op_start[2] = 0
      op_end[2] = #vim.fn.getline(op_end[1])
    end
    local op_range = vim.range.mark(0, op_start[1], op_start[2], op_end[1], op_end[2])

    -- Search for the escaped text until we hit end-of-buffer or end-of-range
    vim.api.nvim_win_set_cursor(0, op_start)
    local prev_range = nil
    local match_vimpos = vim.fn.searchpos(text, "Wc", op_end[1])
    while not (match_vimpos[1] == 0 and match_vimpos[2] == 0) do
      local match_start = vim.pos.mark(0, match_vimpos[1], match_vimpos[2] - 1)
      local match_end = vim.pos.offset(0, match_start:to_offset() + text_len)
      local match_range = vim.range(match_start, match_end)

      -- Prevent match intersection for edge cases like:
      -- (aa
      -- aa)
      -- aa
      if
        op_range:has(match_range)
        and not sel_range:intersect(match_range)
        and (not prev_range or not prev_range:intersect(match_range))
      then
        prev_range = match_range
        if cursor_offset > 0 then
          -- Move each cursor by the primary's offset from the start of the
          -- cursor
          local match_offset = vim.pos.offset(0, match_start:to_offset() + cursor_offset)
          vim.api.nvim_buf_set_extmark(0, ns, match_offset:to_extmark())
        else
          vim.api.nvim_buf_set_extmark(0, ns, match_start:to_extmark())
        end
      end

      match_vimpos = vim.fn.searchpos(text, "W", op_end[1])
    end

    vim.o.follow = true
    vim.api.nvim_win_set_cursor(0, initial)
  end

  vim.api.nvim_feedkeys(vim.keycode("<Esc>g@" .. motion), "ni", false)
end

return M
