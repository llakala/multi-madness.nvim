local M = {}

M.operator = function(motion)
  motion = motion or ""
  local ns = vim.api.nvim_create_namespace("nvim.multicursor")
  local primary_pos = vim.api.nvim_win_get_cursor(0)
  local primary_vimpos = vim.fn.getpos(".")

  -- fail if the cursor is off-line
  if primary_vimpos[4] ~= 0 or primary_vimpos[3] > #vim.fn.getline(".") then
    if motion == "" then
      vim.o.operatorfunc = function()
        vim.fn.setpos(".", primary_vimpos)
      end
      local keys = vim.keycode("g@" .. motion)
      vim.api.nvim_feedkeys(keys, "ni", false)
    end
    return
  end

  -- if current character is special, use it. otherwise, expand <cword>
  local cword = vim.fn.getregion(primary_vimpos, primary_vimpos)[1]
  local cword_len = 1
  if vim.fn.match(cword, [[\k]]) ~= -1 then
    cword = vim.fn.expand("<cword>")
    cword_len = #cword
    cword = [[\C\V\<]] .. vim.fn.escape(cword, [[\]]) .. [[\>]]
  else
    assert(cword_len == #cword) -- TODO: remove when we're sure this is true
    cword = [[\C\V]] .. vim.fn.escape(cword, [[\]])
  end

  vim.o.operatorfunc = function(optype)
    local start_pos = vim.api.nvim_buf_get_mark(0, "[")
    local end_pos = vim.api.nvim_buf_get_mark(0, "]")
    if optype == "line" then
      start_pos[2] = 0
      end_pos[2] = #vim.fn.getline(end_pos[1]) - 1
      -- TODO: visual block mode?
    end

    -- We don't know exactly where the primary match started, so we have to
    -- underestimate
    vim.api.nvim_win_set_cursor(0, { start_pos[1], 0 })

    local matches = {}
    local dist
    local match = vim.fn.searchpos(cword, "Wc", end_pos[1])
    repeat
      match[2] = match[2] - 1
      if
        -- primary selection is within the match's range
        match[1] == primary_pos[1]
        and match[2] <= primary_pos[2]
        and match[2] + cword_len >= primary_pos[2]
      then
        if dist then
          assert(false) -- TODO: remove
        end
        -- store the offset from the primary cursor to the start of its match
        dist = primary_pos[2] - match[2]
      elseif
        -- start of the match is between start_pos and end_pos
        (match[1] > start_pos[1] or match[2] >= start_pos[2])
        and (match[1] < end_pos[1] or match[2] <= end_pos[2])
      then
        matches[#matches + 1] = match
      end
      match = vim.fn.searchpos(cword, "W", end_pos[1])
    until match[1] == 0 and match[2] == 0

    vim.api.nvim_win_set_cursor(0, primary_pos)
    for _, m in ipairs(matches) do
      vim.api.nvim_buf_set_extmark(0, ns, m[1] - 1, m[2] + dist)
    end
  end

  local keys = vim.keycode("1q=g@" .. motion)
  vim.api.nvim_feedkeys(keys, "ni", false)
end

return M
