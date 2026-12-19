local ns = vim.api.nvim_create_namespace("nvim.multicursor")
local M = {}

M.operator = function(motion)
  motion = motion or ""
  local primary = vim.api.nvim_win_get_cursor(0)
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
  if vim.fn.match(cword, [[\k]]) == -1 then
    assert(cword_len == #cword) -- TODO: remove when we're sure this is true
    cword = [[\C\V]] .. vim.fn.escape(cword, [[\]])
  else
    cword = vim.fn.expand("<cword>")
    cword_len = #cword
    cword = [[\C\V\<]] .. vim.fn.escape(cword, [[\]]) .. [[\>]]
  end

  vim.o.operatorfunc = function(optype)
    local range_start = vim.api.nvim_buf_get_mark(0, "[")
    local range_end = vim.api.nvim_buf_get_mark(0, "]")
    if optype == "line" then
      range_start[2] = 0
      range_end[2] = #vim.fn.getline(range_end[1]) - 1
      -- TODO: visual block mode?
    end

    -- We don't know exactly where the primary match started, so we have to
    -- underestimate
    vim.api.nvim_win_set_cursor(0, { range_start[1], 0 })

    local matches = {}
    local offset
    local match = vim.fn.searchpos(cword, "Wc", range_end[1])
    while not (match[1] == 0 and match[2] == 0) do
      match[2] = match[2] - 1
      if
        -- detect if the match represents the primary cursor. since two cword
        -- ranges should always be disjoint, this approach should always give
        -- exactly one match
        match[1] == primary[1]
        and match[2] <= primary[2]
        and match[2] + cword_len >= primary[2]
      then
        if offset then
          assert(false)
        end
        -- store how many chars ahead the primary cursor is from the match start
        -- this lets each multicursor preserve that same offset
        offset = primary[2] - match[2]
      elseif
        -- start of the match is inside the range
        (match[1] > range_start[1] or match[2] >= range_start[2])
        and (match[1] < range_end[1] or match[2] <= range_end[2])
      then
        matches[#matches + 1] = match
      end
      match = vim.fn.searchpos(cword, "W", range_end[1])
    end

    -- TODO: remove this assertion once sure that the primary will always be
    -- found
    assert(offset)

    vim.api.nvim_win_set_cursor(0, primary)
    for _, m in ipairs(matches) do
      vim.api.nvim_buf_set_extmark(0, ns, m[1] - 1, m[2] + offset)
    end
  end

  local keys = vim.keycode("1q=g@" .. motion)
  vim.api.nvim_feedkeys(keys, "ni", false)
end

return M
