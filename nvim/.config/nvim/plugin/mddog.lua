-- :Mddog — preview the current Markdown file in mddog (`mdd`) in a split beside Neovim.
-- mddog draws with real fonts via kitty graphics, which Neovim's own terminal can't show,
-- so the preview runs in a sibling pane.
--
-- Herdr.app: uses the app's documented CLI (`herdr-app ls`, `herdr-app do pane.split`,
-- see ~/.config/herdr-app/AGENTS.md "Commands"). Later calls replace the preview pane;
-- quitting Neovim closes it.
-- tmux: opens a split directly.
--
-- mddog reloads on every save; the autocmd below saves on InsertLeave/TextChanged so the
-- preview stays close to live. Based on https://mddog.dev/docs/neovim. Install: brew install mddog

local preview_pane -- Herdr pane id of this Neovim's preview

local function run(cmd)
  local res = vim.system(cmd, { text = true }):wait()
  if res.code ~= 0 then
    error(table.concat(cmd, ' ') .. ': ' .. vim.trim(res.stderr ~= '' and res.stderr or res.stdout or ''), 0)
  end
  return res.stdout
end

local function herdr_app()
  local bin = vim.fn.exepath 'herdr-app'
  return bin ~= '' and bin or vim.fn.expand '~/.local/bin/herdr-app'
end

-- `herdr-app do <command> '<json args>'`
local function app_do(command, args)
  local out = vim.json.decode(run { herdr_app(), 'do', command, vim.json.encode(args) })
  if type(out) == 'table' and out.error then
    error(command .. ': ' .. out.error, 0)
  end
  return out
end

-- Map of every terminal address and pane id currently in the window -> pane id
local function window_panes()
  local panes = {}
  for _, space in ipairs(vim.json.decode(run { herdr_app(), 'ls' }).spaces or {}) do
    for _, tab in ipairs(space.tabs or {}) do
      for _, t in ipairs(tab.terminals or {}) do
        if t.pane then
          panes[t.terminal] = t.pane
          panes[t.pane] = t.pane
        end
      end
    end
  end
  return panes
end

local function open_herdr(file)
  local mdd = vim.fn.exepath 'mdd'
  if mdd == '' and vim.fn.executable '/opt/homebrew/bin/mdd' == 1 then
    mdd = '/opt/homebrew/bin/mdd' -- Neovim started without Homebrew on PATH
  end
  if mdd == '' then
    error('mddog: `mdd` not found (brew install mddog)', 0)
  end
  local panes = window_panes()
  local mine = panes[vim.env.HC_TERMINAL_ID]
  if not mine then
    error("mddog: can't find Neovim's pane in the Herdr window", 0)
  end
  if preview_pane and panes[preview_pane] then
    app_do('pane.close', { pane = preview_pane })
  end
  local res = app_do('pane.split', { direction = 'right', pane = mine, argv = { mdd, file } })
  preview_pane = res.pane
  -- pane.split focuses the new pane; give the keyboard back to Neovim
  app_do('pane.focus', { pane = mine })
end

local function open_split(file)
  -- tmux first: inside tmux in a Herdr pane, the split belongs in tmux
  if vim.env.TMUX then
    run { 'tmux', 'split-window', '-h', '-d', '-t', vim.env.TMUX_PANE or '', 'mdd ' .. vim.fn.shellescape(file) }
  elseif vim.env.HC_TERMINAL_ID then
    open_herdr(file)
  else
    error('mddog: run Neovim inside Herdr.app or tmux to open a preview', 0)
  end
end

vim.api.nvim_create_user_command('Mddog', function()
  local file = vim.api.nvim_buf_get_name(0)
  if file == '' then
    vim.notify('mddog: buffer has no file name', vim.log.levels.WARN)
    return
  end
  vim.cmd 'silent! update'
  local ok, err = pcall(open_split, vim.fn.fnamemodify(file, ':p'))
  if not ok then
    vim.notify(tostring(err), vim.log.levels.ERROR)
  end
end, { desc = 'Preview current Markdown file in mddog' })

-- Opening or closing the preview resizes Neovim's pane. Herdr reflows the old screen to the
-- new width while Neovim redraws, and if the two race, stale wrapped lines and a second
-- status line are left behind. Force a full redraw once the resize has settled.
vim.api.nvim_create_autocmd('VimResized', {
  callback = function()
    vim.defer_fn(function()
      vim.cmd 'redraw!'
    end, 150)
  end,
})

-- Close the preview pane when Neovim exits
vim.api.nvim_create_autocmd('VimLeavePre', {
  callback = function()
    if preview_pane then
      pcall(function()
        if window_panes()[preview_pane] then
          app_do('pane.close', { pane = preview_pane })
        end
      end)
    end
  end,
})

vim.api.nvim_create_autocmd('FileType', {
  pattern = 'markdown',
  callback = function(ev)
    vim.keymap.set('n', '<leader>md', '<cmd>Mddog<cr>', { buffer = ev.buf, desc = '[M]arkdown preview in md[D]og' })
  end,
})

-- Save Markdown buffers as you edit so mddog reloads
vim.api.nvim_create_autocmd({ 'InsertLeave', 'TextChanged' }, {
  pattern = { '*.md', '*.markdown' },
  command = 'silent! update',
})
