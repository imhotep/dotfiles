-- Render images and ```mermaid blocks directly in Neovim (kitty graphics protocol).
-- Works in Ghostty and in Herdr.app (see the herdr workarounds in `config` below).
-- Requires: `mmdc` (npm i -g @mermaid-js/mermaid-cli) and ImageMagick (brew install imagemagick).
-- Check with :checkhealth snacks
return {
  'folke/snacks.nvim',
  priority = 1000,
  lazy = false,
  ---@type snacks.Config
  opts = {
    image = {
      enabled = true,
      doc = {
        enabled = true,
        inline = true, -- render diagrams in place of the code block
        float = true, -- fallback float when inline isn't possible
        max_width = 120,
        max_height = 40,
      },
      convert = {
        -- Render mermaid at a fixed high scale so diagrams stay crisp on Retina
        -- (snacks' default `{scale}` is derived from pixel info herdr doesn't report).
        mermaid = function()
          local theme = vim.o.background == 'light' and 'neutral' or 'dark'
          return { '-i', '{src}', '-o', '{file}', '-b', 'transparent', '-t', theme, '-s', '3' }
        end,
      },
    },
  },
  config = function(_, opts)
    require('snacks').setup(opts)

    -- herdr-core's PTY reports rows/cols but 0x0 pixels (TIOCGWINSZ xpixel/ypixel = 0).
    -- snacks only falls back to defaults when rows/cols are 0, so it ends up with a
    -- 0px cell size and every image is sized to nothing. Supply a cell size instead.
    -- Values are device pixels for Ghostty's default font on a Retina display; tweak
    -- if diagrams look squashed or too big.
    local CELL_W, CELL_H = 14, 29
    local term = require 'snacks.image.terminal'

    -- herdr-core ignores kitty graphics file transmission (t=f) but accepts inline
    -- base64 chunks (t=d). snacks only sends inline data for "remote" envs, so mark
    -- herdr panes (detected via HC_TERMINAL_SOCKET) as remote.
    -- herdr also doesn't render unicode-placeholder placements, so use snacks'
    -- direct-placement fallback (same mechanism that worked in the probe).
    table.insert(term.envs(), { name = 'herdr', env = { HC_TERMINAL_SOCKET = true }, remote = true, placeholders = false })

    local orig_size = term.size
    term.size = function()
      local s = orig_size()
      if s.cell_width == 0 or s.cell_height == 0 or s.cell_width ~= s.cell_width then
        s.cell_width, s.cell_height = CELL_W, CELL_H
        s.width, s.height = s.columns * CELL_W, s.rows * CELL_H
        s.scale = CELL_W / 8
      end
      return s
    end
  end,
  keys = {
    { '<leader>mi', function() Snacks.image.hover() end, ft = 'markdown', desc = '[M]arkdown [I]mage under cursor' },
  },
}
