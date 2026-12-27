local ns = vim.api.nvim_create_namespace("nvim.multicursor")
local M = {}

M.operator = function(motion)
  local primary_vimpos = vim.fn.getpos(".")
  local primary_pos = vim.pos.mark(0, primary_vimpos[2], primary_vimpos[3] - 1)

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

    -- fail if the cursor is off-line
    if primary_vimpos[4] ~= 0 or primary_vimpos[3] > #vim.fn.getline(".") then
      vim.print("Selection outside of the line bounds is currently unsupported")
      vim.fn.setpos(".", primary_vimpos)
      return
    end

    -- we want the primary cursor's position within its match to be replicated
    -- on all the multicursors, but to do that, we need its match range.
    local primary_range = nil
    local primary_matches = vim.fn.matchbufline("%", cword, primary_pos.row + 1, primary_pos.row + 1)
    for _, match in ipairs(primary_matches) do
      local match_range = vim.range.mark(0, match.lnum, match.byteidx, match.lnum, match.byteidx + #match.text - 1)
      if match_range:has(primary_pos) then
        primary_range = match_range
        break
      end
    end
    -- Should always be true, but who's counting?
    assert(primary_range)

    -- place a multicursor on every match in the op range, using the same offset
    -- as the primary match
    local offset = primary_pos.col - primary_range.start_col
    local matches = vim.fn.matchbufline("%", cword, op_start[1], op_end[1])
    for _, match in ipairs(matches) do
      local match_range = vim.range.mark(0, match.lnum, match.byteidx, match.lnum, match.byteidx + #match.text)
      if op_range:has(match_range) and match_range ~= primary_range then
        vim.api.nvim_buf_set_extmark(0, ns, match_range.start_row, match_range.start_col + offset)
      end
    end

    vim.api.nvim_win_set_cursor(0, primary_pos:to_cursor())
    vim.o.follow = true
  end

  -- Get the typed keys to cache them on dot repeat
  vim.api.nvim_create_autocmd("CmdAtom", {
    once = true,
    callback = function(ev)
      -- dark magic from drowning-cat, that somehow makes dot repeat work
      -- without moving the cursor first
      vim.api.nvim_create_autocmd("SafeState", {
        once = true,
        callback = function()
          vim.o.operatorfunc = function()
            if vim.v.cascading then
              return
            end
            if not motion then
              motion = string.gsub(ev.data.keys, "g@", "", 1)
            end
            -- Re-call the function, re-emitting the
            M.operator(motion)
          end
        end,
      })
      vim.o.operatorfunc = function() end
      vim.api.nvim_feedkeys("g@l", "n", true)
    end,
  })

  local keys = vim.keycode("g@" .. (motion or ""))
  vim.api.nvim_feedkeys(keys, "ni", false)
end

return M
