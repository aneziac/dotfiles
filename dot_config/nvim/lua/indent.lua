-- Custom indentation for typst and markdown math.
--
-- nvim-treesitter's typst indent query only indents inside set/let/show/call
-- nodes and indents everything else to column 0, so list items, indented
-- paragraphs, `#{ }` / `[ ]` blocks and math blocks all lost their indent on
-- Enter. This replaces it with a bracket-aware indentexpr that otherwise keeps
-- the previous line's indent. Must be loaded after plugins.treesitter so its
-- FileType autocmd runs after the one that sets the treesitter indentexpr.

local M = {}

local openers = { ['('] = ')', ['['] = ']', ['{'] = '}', ['$'] = '$' }

-- If `node` is a bracketed construct (first child an opener, last child its
-- closer), return the opening and closing child nodes.
local function brackets(node)
  local n = node:child_count()
  if n < 2 then return end
  local first, last = node:child(0), node:child(n - 1)
  local close = openers[first:type()]
  if close and last:type() == close then return first, last end
end

-- Width of the column a container's contents are indented relative to: the
-- indent of the opener's line, or for math the column of the `$` itself.
local function opener_width(node)
  local srow, scol = node:range()
  if node:type() == 'math' then
    return vim.fn.strdisplaywidth(vim.fn.getline(srow + 1):sub(1, scol))
  end
  return vim.fn.indent(srow + 1)
end

local function node_at(row, col)
  local ok, node = pcall(vim.treesitter.get_node, { pos = { row, col } })
  return ok and node or nil
end

-- Innermost bracketed container that strictly encloses (row, col) and opened
-- on an earlier line.
local function enclosing_container(row, col)
  local node = node_at(row, col)
  while node do
    if node:start() < row and brackets(node) then return node end
    node = node:parent()
  end
end

-- Indent the line after `prev` should inherit: normally prev's own indent,
-- but if prev finishes a construct opened on an earlier line (`#f(a,` /
-- `   b)`), the indent of the line where that construct started.
local function reference_indent(prev, container)
  local row = prev - 1
  local line = vim.fn.getline(prev)
  local last = #(line:match('^(.-)%s*$'))
  local node, ref = node_at(row, math.max(last - 1, 0)), nil
  -- Look past a trailing `// comment` to the code before it.
  if node and node:type() == 'comment' then
    local _, ccol = node:start()
    last = #(line:sub(1, ccol):match('^(.-)%s*$'))
    node = node_at(row, math.max(last - 1, 0))
  end
  while node and node ~= container and node:end_() == row do
    if node:start() < row and brackets(node) then ref = node:start() + 1 end
    node = node:parent()
  end
  if ref then return vim.fn.indent(ref) end
  -- After a list item (`- `, `+ `, `/ `, `1. `), line up with the item's
  -- text, which is also where typst expects the item's continuation lines.
  local marker = line:match('^%s*[-+/]%s+') or line:match('^%s*%d+%.%s+')
  if marker and #marker < #line then return vim.fn.strdisplaywidth(marker) end
  return vim.fn.indent(prev)
end

function M.typst()
  local lnum = vim.v.lnum
  local row = lnum - 1
  local prev = vim.fn.prevnonblank(lnum - 1)
  if prev == 0 then return 0 end

  local ok, parser = pcall(vim.treesitter.get_parser)
  if ok and parser then parser:parse() end

  local line = vim.fn.getline(lnum)
  local col = #line:match('^%s*')
  local blank = col == #line
  local sw = vim.fn.shiftwidth()

  -- Raw blocks and multi-line strings aren't typst: don't touch their indent.
  local node = node_at(row, col)
  while node do
    local t = node:type()
    if (t == 'raw_blck' or t == 'string') and node:start() < row then
      return blank and vim.fn.indent(prev) or -1
    end
    node = node:parent()
  end

  local container = enclosing_container(row, col)
  local min = 0
  if container then
    local _, close = brackets(container)
    local width = opener_width(container)
    local crow, ccol = close:start()
    if crow == row and ccol == col then return width end
    if prev - 1 == container:start() then return width + sw end
    min = width + sw
  else
    -- No bracket node (unparseable code, or a bare `[` in markup), but the
    -- previous line visibly ends with an opener.
    local open = vim.fn.getline(prev):match('([%(%[{])%s*$')
    if open then
      if line:sub(col + 1, col + 1) == openers[open] then return vim.fn.indent(prev) end
      return vim.fn.indent(prev) + sw
    end
  end

  -- Typing a new line (or splitting one in insert mode): follow prev line.
  if blank or vim.fn.mode():find('^i') then
    return math.max(reference_indent(prev, container), min)
  end
  -- `=` on an existing line: keep its indent (so list nesting survives), but
  -- push it inside its enclosing block if it's shallower than that.
  return math.max(vim.fn.indent(lnum), min)
end

-- Markdown: the parser drops math blocks at blank lines, so find an unclosed
-- `$`/`$$` by scanning back to the start of the paragraph instead. Returns
-- the 0-based row and byte col of the opener, and the delimiter.
local function markdown_math_open(lnum)
  local first = lnum - 1
  while first > 1 and vim.fn.getline(first - 1):match('%S') do first = first - 1 end
  local open
  for r = first, lnum - 1 do
    local line, i = vim.fn.getline(r), 1
    while i <= #line do
      local c = line:sub(i, i)
      if c == '\\' then
        i = i + 2
      elseif c == '$' then
        local delim = line:sub(i, i + 1) == '$$' and '$$' or '$'
        if not open then
          open = { r - 1, i - 1, delim }
        elseif open[3] == delim then
          open = nil
        end
        i = i + #delim
      else
        i = i + 1
      end
    end
  end
  if open then return unpack(open) end
end

function M.markdown()
  local lnum = vim.v.lnum
  local orow, ocol, delim = markdown_math_open(lnum)
  if not orow then
    local orig = vim.b.orig_indentexpr or ''
    return orig == '' and -1 or vim.fn.eval(orig)
  end
  local width = vim.fn.strdisplaywidth(vim.fn.getline(orow + 1):sub(1, ocol))
  if vim.startswith(vim.trim(vim.fn.getline(lnum)), delim) then return width end
  local prev = vim.fn.prevnonblank(lnum - 1)
  if prev == orow + 1 then return width + vim.fn.shiftwidth() end
  return vim.fn.indent(prev)
end

_G.__custom_indent = M

vim.api.nvim_create_autocmd('FileType', {
  pattern = { 'typst', 'markdown', 'quarto' },
  callback = function(args)
    local bo = vim.bo[args.buf]
    if bo.filetype == 'typst' then
      bo.indentexpr = 'v:lua.__custom_indent.typst()'
      -- Only re-indent while typing for closers; the defaults also include
      -- `:` and `0#`, which yanked e.g. `/ Term:` lines to the wrong column.
      bo.indentkeys = '0),0],0},!^F,o,O'
    elseif bo.indentexpr ~= 'v:lua.__custom_indent.markdown()' then
      vim.b[args.buf].orig_indentexpr = bo.indentexpr
      bo.indentexpr = 'v:lua.__custom_indent.markdown()'
    end
  end,
})

return M
