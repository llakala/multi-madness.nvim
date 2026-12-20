local ns = vim.api.nvim_create_namespace("nvim.multicursor")
local M = {}

M.operator = function(motion)
  motion = motion or ""
  local primary_vimpos = vim.fn.getpos(".")
  local primary = vim.pos.mark(0, primary_vimpos[2], primary_vimpos[3] - 1)

  -- fail if the cursor is off-line
  if primary_vimpos[4] ~= 0 or primary_vimpos[3] > #vim.fn.getline(".") then
    if motion == "" then
      vim.o.operatorfunc = function()
        vim.api.nvim_win_set_cursor(0, primary:to_cursor())
      end
      local keys = vim.keycode("g@" .. motion)
      vim.api.nvim_feedkeys(keys, "ni", false)
    end
    return
  end

  -- if current character is special, use it. otherwise, expand <cword>
  local cword = vim.fn.getregion(primary_vimpos, primary_vimpos)[1]
  local cword_len = 1
  if vim.fn.match(cword, [[\k]]) == -1 then
    assert(cword_len == #cword) -- TODO: remove when we're sure this is true
    cword = [[\C\V]] .. vim.fn.escape(cword, [[\]])
  else
    cword = vim.fn.expand("<cword>")
    cword_len = #cword
    cword = [[\C\V\<]] .. vim.fn.escape(cword, [[\]]) .. [[\>]]
  end

  vim.o.operatorfunc = function(optype)
    local op_start = vim.api.nvim_buf_get_mark(0, "[")
    local op_end = vim.api.nvim_buf_get_mark(0, "]")
    if optype == "line" then
      op_start[2] = 0
      op_end[2] = #vim.fn.getline(op_end[1])
    end
    local op_range = vim.range.mark(0, op_start[1], op_start[2], op_end[1], op_end[2])

    -- we want the primary cursor's position within its match to be replicated
    -- on all the multicursors, but to do that, we need its match range.
    local primary_range = nil
    local primary_matches = vim.fn.matchbufline("%", cword, primary.row + 1, primary.row + 1)
    for _, match in ipairs(primary_matches) do
      local match_start = vim.pos.mark(0, match.lnum, match.byteidx)
      local match_end = vim.pos.mark(0, match.lnum, match.byteidx + #match.text)
      local match_range = vim.range(match_start, match_end)
      if match_range:has(primary) then
        primary_range = match_range
        break
      end
    end
    -- Should always be true, but who's counting?
    assert(primary_range)

    -- now that we have the primary cursor's offset, we can simply iterate
    -- through all the matches in the op range and place a cursor on them.
    local offset = primary.col - primary_range.start_col
    local matches = vim.fn.matchbufline("%", cword, op_start[1], op_end[1])
    for _, match in ipairs(matches) do
      local match_start = vim.pos.mark(0, match.lnum, match.byteidx)
      local match_end = vim.pos.mark(0, match.lnum, match.byteidx + #match.text)
      local match_range = vim.range(match_start, match_end)
      if op_range:has(match_range) and match_range ~= primary_range then
        vim.api.nvim_buf_set_extmark(0, ns, match_start.row, match_start.col + offset)
      end
    end

    vim.api.nvim_win_set_cursor(0, primary:to_cursor())
  end

  vim.o.follow = true
  local keys = vim.keycode("g@" .. motion)
  vim.api.nvim_feedkeys(keys, "ni", false)
end

return M
