-- Code screenshots rendered locally with freeze (https://github.com/charmbracelet/freeze).
-- Select code in visual mode and run :Freeze. The PNG goes to the clipboard only.
vim.api.nvim_create_user_command('Freeze', function(args)
  if vim.fn.executable 'freeze' == 0 then
    vim.notify('freeze is not installed: brew install freeze', vim.log.levels.ERROR)
    return
  end

  local lines = vim.api.nvim_buf_get_lines(0, args.line1 - 1, args.line2, false)
  -- Keep the file extension so freeze picks the language: Neovim filetypes such as
  -- typescriptreact are not names that freeze knows.
  local ext = vim.fn.expand '%:e'
  local input = vim.fn.tempname() .. (ext ~= '' and '.' .. ext or '')
  vim.fn.writefile(lines, input)

  local output = vim.fn.tempname() .. '.png'
  local cmd = { 'freeze', input, '--config', 'full', '--output', output }
  if ext == '' and vim.bo.filetype ~= '' then
    vim.list_extend(cmd, { '--language', vim.bo.filetype })
  end

  vim.system(cmd, { text = true }, function(result)
    os.remove(input)
    if result.code ~= 0 then
      vim.schedule(function() vim.notify('freeze failed: ' .. vim.trim(result.stderr .. result.stdout), vim.log.levels.ERROR) end)
      return
    end
    local copy = ('set the clipboard to (read (POSIX file "%s") as «class PNGf»)'):format(output)
    vim.system({ 'osascript', '-e', copy }, {}, function(copied)
      os.remove(output)
      vim.schedule(function()
        if copied.code == 0 then
          vim.notify 'Code image copied to the clipboard'
        else
          vim.notify('Clipboard copy failed: ' .. (copied.stderr or ''), vim.log.levels.ERROR)
        end
      end)
    end)
  end)
end, { range = '%', desc = 'Render the selected code to a PNG with freeze' })
