local root = vim.fn.getcwd()
package.path = table.concat({ root .. '/lua/?.lua', root .. '/lua/?/init.lua', package.path }, ';')

local workflow = require 'vault.obsidian_workflow'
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

print 'obsidian workflow tests passed'
