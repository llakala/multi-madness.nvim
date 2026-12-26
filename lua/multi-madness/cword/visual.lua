local ns = vim.api.nvim_create_namespace("nvim.multicursor")
local M = {}

M.operator = function(motion)
  motion = motion or ""
  local mode = vim.fn.mode()
  local primary_vimpos = vim.fn.getpos(".")
  -- TODO: this isn't properly updated on dot repeat
  local old_cursors = vim.api.nvim_buf_get_extmarks(0, ns, 0, -1)

  vim.o.operatorfunc = function(optype)
    local text = [[\C\V]]
    local text_len = 0
    local sel_start_vimpos = vim.fn.getpos("'<")
    local sel_end_vimpos = vim.fn.getpos("'>")

    -- Fail if the cursor is off-line
    if sel_start_vimpos[4] ~= 0 or sel_end_vimpos[4] ~= 0 then
      vim.print("Selection outside of the line bounds is currently unsupported")
      vim.api.nvim_feedkeys("gv", "n", true)
      return
    end

    if mode == vim.keycode("<C-v>") then
      vim.print("Visual block mode is currently unsupported")
      vim.api.nvim_feedkeys("gv", "n", true)
      return
    end

    -- Get current visual selection
    local lines = vim.fn.getregion(sel_start_vimpos, sel_end_vimpos, { type = mode })
    for i, line in ipairs(lines) do
      if i ~= 1 then
        text = text .. [[\n]]
        text_len = text_len + 1
      end
      text_len = text_len + #line
      text = text .. vim.fn.escape(line, [[\]])
    end

    -- If selection includes a final newline, add it to the text
    local sel_end_len = #vim.fn.getline(sel_end_vimpos[2])
    if mode == "V" then
      -- In visual line mode, col is set to v:maxcol
      sel_end_vimpos[3] = sel_end_len
    elseif sel_end_vimpos[3] > sel_end_len then
      text = text .. [[\n]]
      text_len = text_len + 1
    end

    local op_start = vim.api.nvim_buf_get_mark(0, "[")
    local op_end = vim.api.nvim_buf_get_mark(0, "]")
    if optype == "line" then
      op_start[2] = 0
      op_end[2] = #vim.fn.getline(op_end[1])
    end
    -- TODO: handle if vim.o.selection = "exclusive"
    local op_range = vim.range.mark(0, op_start[1], op_start[2], op_end[1], op_end[2])
    local sel_range =
      vim.range.mark(0, sel_start_vimpos[2], sel_start_vimpos[3] - 1, sel_end_vimpos[2], sel_end_vimpos[3] - 1)

    -- Temporarily remove other multicursors
    vim.api.nvim_buf_clear_namespace(0, ns, 0, -1)

    -- Search for the escaped text until we hit end-of-buffer or end-of-range
    vim.api.nvim_win_set_cursor(0, op_start)
    local prev_range = nil
    local match = vim.fn.searchpos(text, "Wc", op_end[1])
    while not (match[1] == 0 and match[2] == 0) do
      local match_start_pos = vim.pos.mark(0, match[1], match[2] - 1)
      local match_end_pos = vim.pos.offset(0, match_start_pos:to_offset() + text_len)
      local match_range = vim.range(match_start_pos, match_end_pos)
      if
        op_range:has(match_range)
        and not sel_range:intersect(match_range)
        -- Prevent match intersection for edge cases like:
        -- (aa
        -- aa)
        -- aa
        and (not prev_range or not prev_range:intersect(match_range))
      then
        prev_range = match_range
        vim.api.nvim_buf_set_extmark(0, ns, match_start_pos:to_extmark())
      end
      match = vim.fn.searchpos(text, "W", op_end[1])
    end

    -- forward = true when the primary is at the end of the selection
    local forward
    if mode == "V" then
      forward = primary_vimpos[2] == sel_end_vimpos[2]
    else
      forward = primary_vimpos[2] == sel_end_vimpos[2] and primary_vimpos[3] == sel_end_vimpos[3]
    end

    -- Store the line/col offset for our re-emitted visual selections.
    -- We always start from sel_start and flip if necessary. This makes the
    -- diffing a little unclear, but simplifies placing matches
    local diff
    if forward then
      diff = { primary_vimpos[2] - sel_start_vimpos[2], primary_vimpos[3] - sel_start_vimpos[3] }
    else
      diff = { sel_end_vimpos[2] - primary_vimpos[2], sel_end_vimpos[3] - primary_vimpos[3] }
    end

    -- Convert our selection range into a normal-mode motion that re-enters
    -- visual mode and selects the text at each cursor
    -- This is safer than re-emitting CmdAtom keys, since a CmdAtom could store
    -- `vjkiw`, which would misalign on the last buffer line
    -- TODO: handle off-line sel_start properly
    local keys = mode
    if diff[1] ~= 0 then
      keys = keys .. tostring(diff[1]) .. "j"
    end
    if diff[2] ~= 0 then
      keys = keys .. tostring(math.abs(diff[2])) .. "l"
    end
    if not forward then
      keys = keys .. "o"
    end
    vim.fn.setpos(".", sel_start_vimpos)
    vim.api.nvim_feedkeys(keys, "n", false)

    -- Bring back the initial cursors
    for _, extmark in ipairs(old_cursors) do
      vim.api.nvim_buf_set_extmark(0, ns, extmark[2], extmark[3])
    end

    -- Even though we're leaving the user in visual mode, it's convenient to
    -- have follow mode on after exiting
    vim.o.follow = true
  end

  local keys = vim.keycode("<Esc>g@" .. motion)
  vim.api.nvim_feedkeys(keys, "ni", false)
end

return M
