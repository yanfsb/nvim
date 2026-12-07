local root = vim.fn.getcwd()
package.path = table.concat({ root .. '/lua/?.lua', root .. '/lua/?/init.lua', package.path }, ';')

local test_vault = vim.fn.tempname()
local expand = vim.fn.expand
vim.fn.expand = function(expr, ...)
  return expr == '~/vault' and test_vault or expand(expr, ...)
end
local workflow = require 'vault.obsidian_workflow'
vim.fn.expand = expand
local workflow_file = assert(io.open(root .. '/lua/vault/obsidian_workflow.lua', 'r'))
local workflow_source = workflow_file:read '*a'
workflow_file:close()
assert(workflow_source:find('Capture title: ', 1, true), 'capture prompt should be English')
assert(workflow_source:find('Source title: ', 1, true), 'source prompt should be English')
assert(workflow_source:find('Domain for the new concept family: ', 1, true), 'family selector prompt should be English')
assert(not workflow_source:find('Título', 1, true), 'workflow should not contain Portuguese UI labels')
assert(not workflow_source:find('Operação cancelada', 1, true), 'workflow should not contain Portuguese notifications')
local domain_codes = {}
for _, domain in ipairs(workflow.domains) do
  assert(domain.code:match '^%d%d%d%d$', 'domain codes must remain four digits')
  domain_codes[#domain_codes + 1] = domain.code
end

local function equal(actual, expected, message)
  assert(actual == expected, (message or 'values differ') .. ': expected ' .. tostring(expected) .. ', got ' .. tostring(actual))
end

equal(table.concat(domain_codes, ','), '1000,1100,1200,1300,1400,1500,1600,1700,1800,1900,2000,3000,4000,4100,5000,5100', 'approved four-digit domain codes')

-- Alphabetic siblings advance in spreadsheet-style order and account for every existing stem.
equal(workflow.next_sibling('40001z', { '40001z', '40001aa', '40001ab' }), '40001ac', 'multi-letter sibling allocation')
equal(workflow.next_sibling('36001a11', { '36001a11', '36001a12' }), '36001a13', 'numeric sibling allocation')
equal(workflow.next_sibling('30001a', { '30001a', '30001b', '30001c' }), '30001d', 'alphabetic sibling allocation')

-- Child allocation skips all existing direct children and alternates suffix kinds.
equal(workflow.next_child('30001', { '30001a', '30001b' }), '30001c', 'family children')
equal(workflow.next_child('30001a', { '30001a1', '30001a2' }), '30001a3', 'numeric children')
equal(workflow.next_child('30001a1', { '30001a1a', '30001a1b' }), '30001a1c', 'letter children below numeric suffix')

-- Only direct siblings/children count; descendants must not affect allocation.
equal(workflow.next_sibling('30001a', { '30001a', '30001a1', '30001a1a', '30001b' }), '30001c', 'ignore descendants when allocating siblings')
equal(workflow.next_child('30001a', { '30001a', '30001a1', '30001a1a', '30001b' }), '30001a2', 'ignore deeper descendants when allocating children')

-- Existing semantic IDs are rejected even when the filename/title differs.
assert(not workflow.is_unique_id('30001a', { '30001a-MuSig.md' }), 'duplicate semantic ID should be detected independently of title')
assert(workflow.is_unique_id('30001b', { '30001a-MuSig.md' }), 'different semantic ID should remain available')

local function test_person_workflow()
  local people = vim.fs.joinpath(test_vault, '00-Index', 'People')
  vim.fn.mkdir(people, 'p')
  vim.fn.writefile({ '# People' }, people .. '/README.md')

  local input, created, opened, message
  local writes = 0
  vim.ui.input = function(opts, callback)
    equal(opts.prompt, 'Person name: ')
    callback(input)
  end
  vim.notify = function(text)
    message = text
  end
  package.loaded['obsidian.note'] = {
    create = function(opts)
      created = opts
      local path = vim.fs.joinpath(test_vault, opts.dir, (opts.id:gsub('%.md$', '')) .. '.md')
      return {
        write = function()
          writes = writes + 1
          vim.fn.writefile({ 'existing content' }, path)
        end,
        open = function()
          opened = path
        end,
      }
    end,
    from_file = function(path)
      return {
        open = function()
          opened = path
        end,
      }
    end,
  }
  package.loaded.obsidian = { setup = function() end }
  local spec = require('plugins.obsidian')[1]
  spec.config(nil, spec.opts)
  local mapping = vim.fn.maparg('<leader>zp', 'n', false, true)
  assert(mapping.rhs and mapping.rhs:lower():find('vaultperson', 1, true), 'person mapping should invoke VaultPerson')

  local function run(value)
    input, opened, message = value, nil, nil
    vim.cmd.VaultPerson()
  end

  run(nil)
  equal(message, 'Operation cancelled.')
  for _, invalid in ipairs { '  ', '../Other', [[People\Other]], 'Person#Note', 'Name[123]', 'John.md', 'README' } do
    run(invalid)
    assert(message, 'expected feedback for rejected person name: ' .. invalid)
    equal(opened, nil)
  end
  equal(writes, 0, 'rejected input must not write a note')

  local name = 'Émilie du Châtelet'
  local path = people .. '/' .. name .. '.md'
  run('  ' .. name .. '  ')
  equal(opened, path, 'preserve spaces, case and accents in the person path')
  equal(created.title, name)
  equal(created.dir, '00-Index/People')
  equal(created.template, 'Person.md')
  equal(created.verbatim, true)
  equal(created.tags[1], 'person')
  equal(writes, 1)
  vim.fn.writefile({ 'keep this edit' }, path)
  run(name)
  equal(opened, path, 'reopen the existing person')
  run 'émilie DU CHÂTELET'
  equal(opened, path, 'match case variants including accented letters')
  equal(writes, 1, 'reopening must not write to disk')
  equal(vim.fn.readfile(path)[1], 'keep this edit')

  local case_variant = people .. '/' .. vim.fn.tolower(name) .. '.md'
  if not vim.uv.fs_stat(case_variant) then -- case-sensitive filesystem
    vim.fn.writefile({ 'distinct existing note' }, case_variant)
    run(name)
    assert(message, 'report an ambiguous match')
    equal(opened, nil, 'do not choose between ambiguous matches')
    equal(writes, 1)
  end

  local metadata = workflow.frontmatter {
    id = name,
    path = path,
    metadata = { id = name, aliases = { 'Gabrielle Émilie' }, topics = { 'mathematics' }, created = '2026-01-01' },
  }
  equal(metadata.title, name)
  equal(metadata.type, 'person', 'recognize person notes without a template')
  equal(metadata.id, nil, 'person notes need no explicit ID')
  equal(metadata.aliases[1], 'Gabrielle Émilie')
  equal(metadata.topics[1], 'mathematics')
  equal(metadata.created, '2026-01-01')
  local index = workflow.frontmatter { id = 'README', path = people .. '/README.md', metadata = { type = 'index' } }
  equal(index.type, 'index', 'the People index is not a person')
end

local ok, err = xpcall(test_person_workflow, debug.traceback)
vim.fn.delete(test_vault, 'rf')
assert(ok, err)
print 'obsidian workflow tests passed'
