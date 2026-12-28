local ns = vim.api.nvim_create_namespace("nvim.multicursor")
local M = {}

-- Current limitations / TODOs:
-- 1. Visual block mode (<C-v>) isn't supported. Could be done, but would need
-- some logic to get useful behavior.
-- 2. Off-line selections ('virtualedit') aren't supported. I don't see a real
-- use for this, although we could simply ignore the extra whitespace.
-- 3. The 'selection' option is always assumed to be inclusive, and off-by-one
-- errors may occur if it's changed.
-- 4. If the start of the selection is on a newline, it'll be moved one
-- character to the left.
-- 5. Dot repeat mostly works, but the primary cursor is set to the wrong
-- position.
M.operator = function(motion)
  local mode = vim.fn.mode()
  local primary_vimpos = vim.fn.getpos(".")
  local other_vimpos = vim.fn.getpos("v")
  local old_cursors = vim.api.nvim_buf_get_extmarks(0, ns, 0, -1)

  vim.o.operatorfunc = function(optype)
    local text = [[\C\V]]
    local text_len = 0
    local sel_start_vimpos = vim.fn.getpos("'<")
    local sel_end_vimpos = vim.fn.getpos("'>")

    -- Fail if the cursor is off-line
    if sel_start_vimpos[4] ~= 0 or sel_end_vimpos[4] ~= 0 or mode == vim.keycode("<C-v>") then
      vim.api.nvim_feedkeys("gv", "n", true)
      return
    end

    -- Visual line mode should only match entire lines
    if mode == "V" then
      text = text .. [[\^]]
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

    local sel_end_len = #vim.fn.getline(sel_end_vimpos[2])
    if mode == "V" then
      -- In visual line mode, col is set to v:maxcol
      sel_end_vimpos[3] = sel_end_len
      text = text .. [[\$]]
    elseif sel_end_vimpos[3] > sel_end_len then
      -- If selection includes a final newline, add it to the text
      text = text .. [[\n]]
      text_len = text_len + 1
    end

    local op_start = vim.api.nvim_buf_get_mark(0, "[")
    local op_end = vim.api.nvim_buf_get_mark(0, "]")
    if optype == "line" then
      op_start[2] = 0
      op_end[2] = #vim.fn.getline(op_end[1])
    end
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

    local forward
    if mode == "V" then
      forward = primary_vimpos[2] == sel_end_vimpos[2]
    else
      forward = primary_vimpos[2] == sel_end_vimpos[2] and primary_vimpos[3] == sel_end_vimpos[3]
    end

    local edge_start_vimpos, edge_end_vimpos
    if mode == "v" then
      edge_start_vimpos = sel_start_vimpos
      edge_end_vimpos = sel_end_vimpos
    elseif forward then
      edge_start_vimpos = other_vimpos
      edge_end_vimpos = primary_vimpos
    else
      edge_start_vimpos = primary_vimpos
      edge_end_vimpos = other_vimpos
    end

    -- Convert our selection range into a normal-mode motion that re-enters
    -- visual mode and selects the text at each cursor
    -- This is safer than re-emitting CmdAtom keys, since a CmdAtom could store
    -- `vjkiw`, which would misalign on the last buffer line
    local line_diff = sel_end_vimpos[2] - sel_start_vimpos[2]
    local start_col_diff = edge_start_vimpos[3] - sel_start_vimpos[3]
    local keys
    if start_col_diff ~= 0 then
      keys = tostring(start_col_diff) .. "l" .. mode
    else
      keys = mode
    end
    if line_diff == 0 then
      local end_col_diff = edge_end_vimpos[3] - edge_start_vimpos[3]
      if end_col_diff ~= 0 then
        keys = keys .. tostring(end_col_diff) .. "l"
      end
    else
      keys = keys .. tostring(line_diff) .. "j0"
      if edge_end_vimpos[3] ~= 1 then
        keys = keys .. tostring(edge_end_vimpos[3] - 1) .. "l"
      end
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

  local keys = vim.keycode("<Esc>g@" .. (motion or ""))
  vim.api.nvim_feedkeys(keys, "ni", false)
end

return M
