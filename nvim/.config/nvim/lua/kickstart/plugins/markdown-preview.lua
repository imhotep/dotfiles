-- Browser-based live Markdown preview with Mermaid (and KaTeX, PlantUML) support.
-- Mermaid ```mermaid fenced blocks render out of the box.
return {
  'iamcco/markdown-preview.nvim',
  cmd = { 'MarkdownPreviewToggle', 'MarkdownPreview', 'MarkdownPreviewStop' },
  ft = { 'markdown' },
  -- `mkdp#util#install` isn't loaded yet when lazy builds, so install the app's node deps directly
  build = 'cd app && npx --yes yarn install',
  init = function()
    vim.g.mkdp_filetypes = { 'markdown' }
    vim.g.mkdp_auto_close = 1
    vim.g.mkdp_theme = 'dark'
  end,
  keys = {
    { '<leader>mp', '<cmd>MarkdownPreviewToggle<cr>', ft = 'markdown', desc = '[M]arkdown [P]review (with Mermaid)' },
  },
}
