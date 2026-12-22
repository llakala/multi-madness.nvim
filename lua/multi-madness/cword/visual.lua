local ns = vim.api.nvim_create_namespace("nvim.multicursor")
local M = {}

M.operator = function(motion)
  motion = motion or ""
  local mode = vim.fn.mode()

  local primary_vimpos = vim.fn.getpos(".")
  local other_vimpos = vim.fn.getpos("v")
  local sel_start_vimpos, sel_end_vimpos = unpack(vim.fn.getregionpos(other_vimpos, primary_vimpos, {
    type = mode,
    bounds = true,
  })[1])

  -- TODO: add newline to `lines`
  -- TODO: v on empty line doesn't work
  if primary_vimpos[3] > #vim.fn.getline(primary_vimpos[2]) then
    primary_vimpos[3] = primary_vimpos[3] - 1
  end
  local primary = vim.pos.mark(0, primary_vimpos[2], primary_vimpos[3] - 1)

  if other_vimpos[3] > #vim.fn.getline(other_vimpos[2]) then
    other_vimpos[3] = other_vimpos[3] - 1
  end

  -- fail if the cursor is off-line
  if primary_vimpos[4] ~= 0 or other_vimpos[4] ~= 0 then
    if motion == "" then
      vim.o.operatorfunc = function()
        vim.api.nvim_win_set_cursor(0, primary:to_cursor())
      end
      local keys = vim.keycode("<Esc>g@" .. motion)
      vim.api.nvim_feedkeys(keys, "ni", false)
    end
    return
  end

  -- get current visual selection
  local text = [[\C\V]]
  local text_len = 0
  local lines = vim.fn.getregion(other_vimpos, primary_vimpos, { type = mode })
  for i, line in ipairs(lines) do
    if i ~= 1 then
      text = text .. [[\n]]
      text_len = text_len + 1
    end
    text_len = text_len + #line
    text = text .. vim.fn.escape(line, [[\]])
  end

  vim.o.operatorfunc = function(optype)
    local op_start = vim.api.nvim_buf_get_mark(0, "[")
    local op_end = vim.api.nvim_buf_get_mark(0, "]")
    if optype == "line" then
      op_start[2] = 0
      op_end[2] = #vim.fn.getline(op_end[1])
      -- TODO: visual block mode?
    end
    local op_range = vim.range.mark(0, op_start[1], op_start[2], op_end[1], op_end[2])

    local sel_start = vim.pos.mark(0, sel_start_vimpos[2], sel_start_vimpos[3] - 1)
    local sel_end = vim.pos.mark(0, sel_end_vimpos[2], sel_end_vimpos[3] - 1)
    local sel_range = vim.range(sel_start, sel_end)
    -- In visual line mode, preserve the cursor's position inside the match.
    local cursor_offset = mode == "V" and (primary:to_offset() - sel_start:to_offset()) or 0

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
    vim.api.nvim_win_set_cursor(0, mode == "V" and primary:to_cursor() or sel_start:to_cursor())
  end

  vim.api.nvim_feedkeys(vim.keycode("<Esc>g@" .. motion), "ni", false)
end

return M
