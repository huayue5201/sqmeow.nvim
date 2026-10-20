-- The drawer and the grid are state, not scratch buffers: a jump or `:edit` must not replace
-- what they are showing.

local MiniTest = require('mini.test')
local eq = MiniTest.expect.equality
local api = vim.api
local layout = require('sqmeow.ui.layout')
local drawer = require('sqmeow.ui.drawer')
local result = require('sqmeow.ui.result')

--- `winfixbuf` arrived in Neovim 0.11, and the plugin supports 0.10: without it there is
--- nothing to lock with, and nothing to test.
local unlocked_on_010 = vim.fn.exists('&winfixbuf') ~= 1

--- A file `:edit` could open, so a refused switch is about the window, not the path.
local target = vim.fn.tempname() .. '.sql'

local T = MiniTest.new_set({
  hooks = {
    post_case = function()
      drawer.reset()
      result.close()
      vim.cmd('silent! only')
    end,
  },
})

--- `:edit` must be refused with E1513, and the window must keep what it was showing.
---@param win integer
local function refuses_edit(win)
  local buffer = api.nvim_win_get_buf(win)
  local ok, err = pcall(function()
    api.nvim_win_call(win, function()
      vim.cmd('edit ' .. target)
    end)
  end)
  eq(ok, false)
  eq(tostring(err):match('E1513') ~= nil, true)
  eq(api.nvim_win_get_buf(win), buffer)
end

T['drawer'] = MiniTest.new_set({
  hooks = {
    post_case = function()
      drawer.reset()
    end,
  },
})

T['drawer']['is locked to the tree'] = function()
  if unlocked_on_010 then
    return
  end
  local win = drawer.open()
  eq(vim.wo[win].winfixbuf, true)
  refuses_edit(win)
end

T['drawer']['lets go of the window when it is the last one'] = function()
  if unlocked_on_010 then
    return
  end
  local win = drawer.open()
  api.nvim_set_current_win(win)
  vim.cmd('silent! only')
  drawer.close()

  -- Closing the last window turns it back into an ordinary one, instead of leaving a window
  -- that can never show a file again.
  eq(api.nvim_win_is_valid(win), true)
  eq(vim.wo[win].winfixbuf, false)
  eq(pcall(vim.cmd, 'edit ' .. target), true)
end

T['result'] = MiniTest.new_set({
  hooks = {
    post_case = function()
      result.close()
    end,
  },
})

T['result']['is locked to the grid'] = function()
  if unlocked_on_010 then
    return
  end
  local win = result.open()
  eq(vim.wo[win].winfixbuf, true)
  refuses_edit(win)
end

T['result']['is locked in the float too'] = function()
  if unlocked_on_010 then
    return
  end
  result.open()
  result.toggle_float()
  local win = result.window()
  eq(vim.wo[win].winfixbuf, true)
  refuses_edit(win)
end

T['layout'] = MiniTest.new_set()

T['layout']['changes the buffer of a locked window'] = function()
  if unlocked_on_010 then
    return
  end
  local win = api.nvim_get_current_win()
  MiniTest.finally(function()
    layout.fixbuf(win, false)
  end)
  layout.fixbuf(win, true)
  local other = api.nvim_create_buf(true, false)
  layout.set_buffer(win, other)
  eq(api.nvim_win_get_buf(win), other)
  eq(vim.wo[win].winfixbuf, true)
end

T['layout']['releases a locked window when asked'] = function()
  if unlocked_on_010 then
    return
  end
  local win = api.nvim_get_current_win()
  layout.fixbuf(win, true)
  layout.set_buffer(win, api.nvim_create_buf(true, false), { release = true })
  eq(vim.wo[win].winfixbuf, false)
end

return T
