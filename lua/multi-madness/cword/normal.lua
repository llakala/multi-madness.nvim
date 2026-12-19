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
    local op_start = vim.pos.cursor(0, vim.api.nvim_buf_get_mark(0, "["))
    local op_end = vim.pos.cursor(0, vim.api.nvim_buf_get_mark(0, "]"))
    if optype == "line" then
      op_start.col = 0
      op_end.col = #vim.fn.getline(op_end.row + 1)
      -- TODO: visual block mode?
    end
    local op_range = vim.range(op_start, op_end)

    local matches = {}
    local offset
    local match_vimpos = vim.fn.searchpos(cword, "Wc", op_end[1])
    while not (match_vimpos[1] == 0 and match_vimpos[2] == 0) do
      local match_start = vim.pos.mark(0, match_vimpos[1], match_vimpos[2] - 1)
      local match_end = vim.pos.extmark(0, match_start.row, match_start.col + cword_len)
      local match_range = vim.range(match_start, match_end)

      if match_range:has(primary) then
        -- TODO: remove
        -- since two cword ranges should always be disjoint, this should be
        -- impossible
        if offset then
          assert(false)
        end
        -- store how many chars ahead the primary cursor is from the match start
        -- this lets each multicursor preserve that same offset
        offset = primary.col - match_start.col
      elseif op_range:has(match_range) then
        matches[#matches + 1] = match_vimpos
      end
      match_vimpos = vim.fn.searchpos(cword, "W", op_end[1])
    end

    -- TODO: remove this assertion once sure that the primary will always be
    -- found
    assert(offset)

    vim.api.nvim_win_set_cursor(0, primary:to_cursor())
    for _, m in ipairs(matches) do
      vim.api.nvim_buf_set_extmark(0, ns, m[1] - 1, m[2] + offset)
    end
  end

  local keys = vim.keycode("1q=g@" .. motion)
  vim.api.nvim_feedkeys(keys, "ni", false)
end

return M
