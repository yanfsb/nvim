local M = {}

local VAULT = vim.fn.expand '~/vault'
local PEOPLE_DIR = '00-Index/People'

M.domains = {
  { code = '1000', name = 'Bitcoin', folder = '10-Concepts/1000-Bitcoin', topic = 'bitcoin' },
  { code = '1100', name = 'Cryptography', folder = '10-Concepts/1100-Cryptography', topic = 'cryptography' },
  { code = '1200', name = 'Networks', folder = '10-Concepts/1200-Networks', topic = 'networks' },
  { code = '1300', name = 'Distributed Systems', folder = '10-Concepts/1300-Distributed-Systems', topic = 'distributed-systems' },
  { code = '1400', name = 'Programming Language Theory', folder = '10-Concepts/1400-Programming Language Theory', topic = 'programming-languages' },
  { code = '1500', name = 'Functional Programming', folder = '10-Concepts/1500-Functional Programming', topic = 'functional-programming' },
  { code = '1600', name = 'Algorithms', folder = '10-Concepts/1600-Algorithms & Dynamic Programming', topic = 'algorithms' },
  { code = '1700', name = 'Data Analytics', folder = '10-Concepts/1700-Data Analytics', topic = 'data-analytics' },
  { code = '1800', name = 'Software Engineering', folder = '10-Concepts/1800-Experimental Software Engineering', topic = 'software-engineering' },
  { code = '1900', name = 'Embedded Systems', folder = '10-Concepts/1900-Embedded Systems', topic = 'embedded-systems' },
  { code = '2000', name = 'Mathematics', folder = '10-Concepts/2000-Mathematics', topic = 'mathematics' },
  { code = '3000', name = 'Philosophy', folder = '10-Concepts/3000-Philosophy', topic = 'philosophy' },
  { code = '4000', name = 'Strategy & Psychology', folder = '10-Concepts/4000-Strategy & Psychology', topic = 'strategy' },
  { code = '4100', name = 'Warfare', folder = '10-Concepts/4100-Warfare', topic = 'warfare' },
  { code = '5000', name = 'Career', folder = '10-Concepts/5000-Career', topic = 'career' },
  { code = '5100', name = 'Training', folder = '10-Concepts/5100-Training', topic = 'training' },
}

local function notify(message, level)
  vim.notify(message, level or vim.log.levels.INFO, { title = 'Vault' })
end

local function slugify(value)
  local slug = vim.trim(value or ''):lower()
  slug = slug:gsub('[^%w%s%-]', ''):gsub('%s+', '-'):gsub('%-+', '-')
  return slug:gsub('^%-', ''):gsub('%-$', '')
end

M.slugify = slugify

local function all_stems()
  local stems = {}
  for _, path in ipairs(vim.fn.globpath(VAULT, '**/*.md', false, true)) do
    local stem = vim.fn.fnamemodify(path, ':t:r')
    stems[stem] = true
  end
  return stems
end

local function code_from_stem(stem)
  return tostring(stem or ''):match '^([0-9]+[a-z][a-z0-9]*)%-'
end

local function parse_code(code)
  local family, suffix = tostring(code or ''):match '^(%d+)(.*)$'
  if not family then
    return nil
  end

  local tokens = {}
  local position = 1
  while position <= #suffix do
    local letters = suffix:match('^([a-z]+)', position)
    local digits = suffix:match('^(%d+)', position)
    local value = letters or digits
    if not value then
      return nil
    end
    local kind = letters and 'letter' or 'number'
    if tokens[#tokens] and tokens[#tokens].kind == kind then
      return nil
    end
    tokens[#tokens + 1] = { kind = kind, value = value }
    position = position + #value
  end

  if #tokens > 0 and tokens[1].kind ~= 'letter' then
    return nil
  end
  return family, tokens
end

local function token_rank(token)
  if token.kind == 'number' then
    return tonumber(token.value)
  end

  local rank = 0
  for index = 1, #token.value do
    rank = rank * 26 + string.byte(token.value, index) - string.byte 'a' + 1
  end
  return rank
end

local function token_from_rank(kind, rank)
  if kind == 'number' then
    return tostring(rank)
  end

  local letters = ''
  while rank > 0 do
    rank = rank - 1
    letters = string.char(string.byte 'a' + rank % 26) .. letters
    rank = math.floor(rank / 26)
  end
  return letters
end

local function collect_ids(stems)
  local ids = {}
  for key, value in pairs(stems or {}) do
    local stem = type(key) == 'number' and value or key
    local id = code_from_stem(stem) or (parse_code(stem) and stem)
    if id then
      ids[#ids + 1] = id
    end
  end
  return ids
end

local function next_component(code, ids, child)
  local family, tokens = parse_code(code)
  if not family then
    return nil
  end

  local kind
  if child then
    if #tokens == 0 or tokens[#tokens].kind == 'number' then
      kind = 'letter'
    else
      kind = 'number'
    end
  else
    kind = tokens[#tokens] and tokens[#tokens].kind or 'letter'
  end
  local max_rank = 0

  for _, id in ipairs(ids or {}) do
    local candidate_family, candidate_tokens = parse_code(id)
    if candidate_family == family then
      local direct = false
      if child and #candidate_tokens == #tokens + 1 then
        direct = true
        for index = 1, #tokens do
          if candidate_tokens[index].kind ~= tokens[index].kind or candidate_tokens[index].value ~= tokens[index].value then
            direct = false
            break
          end
        end
        direct = direct and candidate_tokens[#candidate_tokens].kind == kind
      elseif not child and #tokens > 0 and #candidate_tokens == #tokens then
        direct = true
        for index = 1, #tokens - 1 do
          if candidate_tokens[index].kind ~= tokens[index].kind or candidate_tokens[index].value ~= tokens[index].value then
            direct = false
            break
          end
        end
        direct = direct and candidate_tokens[#candidate_tokens].kind == kind
      end
      if direct then
        max_rank = math.max(max_rank, token_rank(candidate_tokens[#candidate_tokens]))
      end
    end
  end

  local next_token = token_from_rank(kind, max_rank + 1)
  if child then
    return code .. next_token
  end
  local parent = code:sub(1, #code - #tokens[#tokens].value)
  return parent .. next_token
end

function M.next_sibling(code, stems)
  return next_component(code, collect_ids(stems), false)
end

function M.next_child(code, stems)
  return next_component(code, collect_ids(stems), true)
end

function M.is_unique_id(code, stems)
  for _, id in ipairs(collect_ids(stems)) do
    if id == code then
      return false
    end
  end
  return true
end

local function current_concept()
  local path = vim.api.nvim_buf_get_name(0)
  if path == '' or not path:match '/10%-Concepts/' then
    notify('Open a note in 10-Concepts to create a related concept.', vim.log.levels.WARN)
    return nil
  end

  local stem = vim.fn.fnamemodify(path, ':t:r')
  local code = code_from_stem(stem)
  if not code then
    notify('The current note does not have a recognizable semantic ID.', vim.log.levels.WARN)
    return nil
  end

  return {
    path = path,
    dir = vim.fn.fnamemodify(path, ':h'),
    code = code,
  }
end

local function next_sibling(code)
  return M.next_sibling(code, all_stems())
end

local function next_child(code)
  return M.next_child(code, all_stems())
end

local function domain_for_code(code)
  local domain_code = code:sub(1, 4)
  for _, domain in ipairs(M.domains) do
    if domain.code == domain_code then
      return domain
    end
  end
end

local function next_family(domain)
  local max_family = 0
  for stem in pairs(all_stems()) do
    local suffix = stem:match('^' .. domain.code .. '([0-9]+)[a-z]%-')
    if suffix then
      max_family = math.max(max_family, tonumber(suffix))
    end
  end
  return domain.code .. (max_family + 1)
end

local function create_note(opts)
  local filename = opts.filename .. '.md'
  local target = vim.fs.joinpath(VAULT, opts.dir, filename)
  local is_person = opts.dir == PEOPLE_DIR
  local semantic_id = not is_person and code_from_stem(filename)
  if semantic_id and not M.is_unique_id(semantic_id, all_stems()) then
    notify('Semantic ID already exists: ' .. semantic_id, vim.log.levels.WARN)
    return
  end
  if vim.uv.fs_stat(target) then
    notify('A note already exists: ' .. vim.fs.relpath(VAULT, target), vim.log.levels.WARN)
    return
  end

  local Note = require 'obsidian.note'
  local note = Note.create {
    -- Obsidian strips the suffix from an explicit Markdown filename.
    id = is_person and filename or opts.filename,
    title = opts.title,
    dir = opts.dir,
    verbatim = true,
    template = opts.template,
    aliases = { opts.title },
    tags = opts.tags or {},
  }
  note:write()
  note:open()
end

local function prompt_title(prompt, callback)
  vim.ui.input({ prompt = prompt }, function(title)
    title = title and vim.trim(title) or ''
    if title == '' then
      notify('Operation cancelled.', vim.log.levels.WARN)
      return
    end
    callback(title)
  end)
end

function M.capture()
  prompt_title('Capture title: ', function(title)
    local filename = slugify(title)
    if filename == '' then
      notify('The title does not produce a valid filename.', vim.log.levels.ERROR)
      return
    end
    create_note {
      filename = filename,
      title = title,
      dir = '00-Inbox',
      template = 'Inbox.md',
      tags = { 'inbox' },
    }
  end)
end

function M.source()
  prompt_title('Source title: ', function(title)
    local filename = slugify(title)
    if filename == '' then
      notify('The title does not produce a valid filename.', vim.log.levels.ERROR)
      return
    end
    create_note {
      filename = filename,
      title = title,
      dir = '20-Resources/Articles',
      template = 'Source.md',
      tags = { 'source' },
    }
  end)
end

function M.person()
  prompt_title('Person name: ', function(title)
    local folded = vim.fn.tolower(title)
    if title:find '[<>:"/\\|?*%[%]#%^%c]' or vim.startswith(title, '.') or vim.endswith(title, '.') or vim.endswith(folded, '.md') or folded == 'readme' then
      notify('Enter a valid person name without an extension.', vim.log.levels.WARN)
      return
    end

    local dir = vim.fs.joinpath(VAULT, PEOPLE_DIR)
    local existing
    if vim.uv.fs_stat(dir) then
      for filename, kind in vim.fs.dir(dir) do
        if vim.fn.tolower(filename) == folded .. '.md' then
          if existing or kind ~= 'file' then
            notify('Cannot choose a person note for: ' .. title, vim.log.levels.WARN)
            return
          end
          existing = vim.fs.joinpath(dir, filename)
        end
      end
    end
    if existing then
      require('obsidian.note').from_file(existing):open()
      return
    end
    create_note {
      filename = title,
      title = title,
      dir = PEOPLE_DIR,
      template = 'Person.md',
      tags = { 'person' },
    }
  end)
end

function M.related()
  local current = current_concept()
  if not current then
    return
  end

  local code = next_sibling(current.code)
  if not code then
    notify('Could not determine the next sibling ID.', vim.log.levels.ERROR)
    return
  end

  prompt_title(code .. ' — title: ', function(title)
    local slug = slugify(title)
    if slug == '' then
      notify('The title does not produce a valid filename.', vim.log.levels.ERROR)
      return
    end
    create_note {
      filename = code .. '-' .. slug,
      title = title,
      dir = current.dir,
      template = 'Concept.md',
      tags = { 'concept' },
    }
  end)
end

function M.child()
  local current = current_concept()
  if not current then
    return
  end

  local code = next_child(current.code)
  prompt_title(code .. ' — title: ', function(title)
    local slug = slugify(title)
    if slug == '' then
      notify('The title does not produce a valid filename.', vim.log.levels.ERROR)
      return
    end
    create_note {
      filename = code .. '-' .. slug,
      title = title,
      dir = current.dir,
      template = 'Concept.md',
      tags = { 'concept' },
    }
  end)
end

function M.family()
  vim.ui.select(M.domains, {
    prompt = 'Domain for the new concept family: ',
    format_item = function(domain)
      return domain.code .. ' — ' .. domain.name
    end,
  }, function(domain)
    if not domain then
      notify('Operation cancelled.', vim.log.levels.WARN)
      return
    end

    prompt_title(domain.code .. ' — family name: ', function(title)
      local slug = slugify(title)
      if slug == '' then
        notify('The title does not produce a valid filename.', vim.log.levels.ERROR)
        return
      end
      local family = next_family(domain)
      local code = family .. 'a'
      local dir = domain.folder .. '/' .. family .. '-' .. slug
      create_note {
        filename = code .. '-' .. slug,
        title = title,
        dir = dir,
        template = 'Concept.md',
        tags = { 'concept', domain.topic },
      }
    end)
  end)
end

local function note_kind(note)
  local template = tostring(note.template or '')
  local path = tostring(note.path or '')
  if template:match 'Concept%.md' or path:match '/10%-Concepts/' then
    return 'concept'
  elseif template:match 'Source%.md' or path:match '/20%-Resources/' then
    return 'source'
  elseif template:match 'Inbox%.md' or path:match '/00%-Inbox/' then
    return 'inbox'
  elseif template == 'Person.md' or (('/' .. path):find('/' .. PEOPLE_DIR .. '/', 1, true) and not vim.endswith(vim.fn.tolower(path), '/readme.md')) then
    return 'person'
  elseif path:match '/30%-Projects/' then
    return 'project'
  end
  return nil
end

function M.frontmatter(note)
  local metadata = vim.deepcopy(note.metadata or {})
  local kind = note_kind(note)
  local code = kind == 'person' and note.id or (code_from_stem(note.id) or note.id)
  local title = note.title or metadata.title or code

  if kind ~= 'person' then
    metadata.id = code
  elseif metadata.id == vim.fs.basename(tostring(note.path or '')):gsub('%.[mM][dD]$', '') then
    -- Template cloning copies the filename into metadata.id. Let the filename serve as the ID.
    metadata.id = nil
  end
  metadata.title = title
  metadata.aliases = note.aliases and #note.aliases > 0 and note.aliases or metadata.aliases or {}
  metadata.tags = note.tags and #note.tags > 0 and note.tags or metadata.tags or {}
  metadata.created = metadata.created or os.date '%Y-%m-%d'
  metadata.modified = os.date '%Y-%m-%d'

  if kind == 'concept' then
    local domain_code = tostring(note.path or ''):match '/10%-Concepts/(%d%d%d%d)-'
    local domain = domain_code and domain_for_code(domain_code) or nil
    metadata.type = 'concept'
    metadata.status = metadata.status or 'seed'
    if domain then
      metadata.primary_topic = metadata.primary_topic or domain.topic
      metadata.topics = metadata.topics or { domain.topic }
    end
  elseif kind == 'source' then
    metadata.type = 'source'
    metadata.source_type = metadata.source_type or 'article'
    metadata.topics = metadata.topics or {}
    metadata.concepts = metadata.concepts or {}
  elseif kind == 'inbox' then
    metadata.type = 'inbox'
    metadata.status = metadata.status or 'unprocessed'
    metadata.captured = metadata.captured or os.date '%Y-%m-%d'
    metadata.topics = metadata.topics or {}
  elseif kind == 'person' then
    metadata.type = 'person'
    metadata.topics = metadata.topics or {}
  end

  return metadata
end

function M.setup()
  local commands = {
    VaultCapture = M.capture,
    VaultSource = M.source,
    VaultPerson = M.person,
    VaultConceptRelated = M.related,
    VaultConceptChild = M.child,
    VaultConceptFamily = M.family,
  }

  for name, callback in pairs(commands) do
    vim.api.nvim_create_user_command(name, callback, { desc = 'Vault: ' .. name, force = true })
  end
end

return M
