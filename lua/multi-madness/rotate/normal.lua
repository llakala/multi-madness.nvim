local M = {}
local shared = require("multi-madness.rotate.shared")
local ns = vim.api.nvim_create_namespace("nvim.multicursor")

M.operator = function(forward, motion, cache)
  if vim.v.cascading then
    return
  end
  local primary_pos = vim.pos.cursor(0)

  vim.async.run(function()
    vim.async.await(function(finish)
      -- on dot repeat, simply emit the cached motion from the original call.
      -- otherwise, use a CmdAtom to get the typed keys
      if cache then
        vim.o.operatorfunc = function()
          vim.api.nvim_win_set_cursor(0, primary_pos:to_cursor())
          finish()
        end
      else
        cache = {}
        cache.count = vim.v.count1
        -- dummy operatorfunc
        vim.o.operatorfunc = function(op_type)
          vim.api.nvim_win_set_cursor(0, primary_pos:to_cursor())
          cache.optype = op_type
        end

        vim.api.nvim_create_autocmd("CmdAtom", {
          once = true,
          callback = function(ev)
            if not motion then
              motion = string.gsub(ev.data.keys, "g@", "", 1)
            end
            finish()
          end,
        })
      end
      vim.api.nvim_feedkeys("g@" .. vim.keycode(motion or ""), "ni", true)
    end)

    ---@type CursorMeta[]
    local cursors = {}
    local primary_placed = false
    local primary_start = vim.api.nvim_buf_get_mark(0, "[")
    local primary_end = vim.api.nvim_buf_get_mark(0, "]")
    local distance = (forward and 1 or -1) * cache.count
    local normal_extmarks = vim.api.nvim_buf_get_extmarks(0, ns, 0, -1)
    if #normal_extmarks == 0 then
      ---@diagnostic disable-next-line: return-type-mismatch
      return nil
    end

    -- await all the operators finishing, so the `cursors` table is fully
    -- populated. by queueing all the operator calls eagerly with
    -- nvim_feedkeys, the cursors are placed in a single visual refresh!
    vim.async.await(function(finish)
      ---@type vim.Pos[]
      local cursor_positions = {}
      local op_index = 1

      vim.o.operatorfunc = function()
        local curpos = cursor_positions[op_index]
        local range_start = vim.api.nvim_buf_get_mark(0, "[")
        local range_end = vim.api.nvim_buf_get_mark(0, "]")
        if cache.optype == "line" then
          range_start[2] = 0
          range_end[2] = #vim.fn.getline(range_end[1]) - 1
        end
        local range = vim.range.mark(0, range_start[1], range_start[2], range_end[1], range_end[2])

        ---@type CursorMeta
        local cursor = {
          range = range,
          text = vim.api.nvim_buf_get_text(0, range:to_extmark()),
          start_offset = vim.pos.cursor(0, range_start):to_offset(),
          end_offset = vim.pos.cursor(0, range_end):to_offset(),
          cursor_offset = curpos:to_offset(),
        }

        if curpos == primary_pos then
          cursor.primary = true
          primary_placed = true
        end

        cursors[op_index] = cursor
        op_index = op_index + 1
        if op_index > #normal_extmarks then
          finish()
        end
      end

      -- since we don't have access to each cursor's marks, emit a faux-cascade
      -- ourselves
      for i, mark in ipairs(normal_extmarks) do
        local start_pos = vim.pos.extmark(0, mark[2], mark[3])
        vim.api.nvim_win_set_cursor(0, start_pos:to_cursor())
        cursor_positions[i] = start_pos
        vim.api.nvim_feedkeys("g@" .. motion, "nx", false)
      end
    end)

    -- if there's not already a multicursor under the primary, insert it to the
    -- sorted list of cursors
    if not primary_placed then
      if cache.optype == "line" then
        primary_start[2] = 0
        primary_end[2] = #vim.fn.getline(primary_end[1]) - 1
      end
      local range = vim.range.mark(0, primary_start[1], primary_start[2], primary_end[1], primary_end[2])

      ---@type CursorMeta
      local primary = {
        range = range,
        text = vim.api.nvim_buf_get_text(0, range:to_extmark()),
        start_offset = vim.pos.cursor(0, primary_start):to_offset(),
        end_offset = vim.pos.cursor(0, primary_end):to_offset(),
        cursor_offset = primary_pos:to_offset(),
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

    vim.api.nvim_buf_clear_namespace(0, ns, 0, -1)
    shared.apply_rotation(cursors, primary_placed, distance)

    -- dark magic from drowning-cat, that somehow makes dot repeat work
    -- perfectly
    vim.api.nvim_create_autocmd("SafeState", {
      once = true,
      callback = function()
        vim.o.operatorfunc = function()
          if vim.v.cascading then
            return
          end
          M.operator(forward, motion, cache)
        end
      end,
    })
    vim.o.operatorfunc = function() end
    vim.api.nvim_feedkeys("g@l", "n", true)
  end)
end

return M
