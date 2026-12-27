-- Live E2E test for Rex `rex.block(...)` integration with Bloodirino.
-- Run with: rex do contrib/rex/test_blocks.lua --json
--
-- Creates a detached Bloodirino terminal block so no open tabs are disturbed,
-- exercises handle lookup, resize, OSC 7501/7577 inspection, input/format,
-- block renaming, and `rex.invoke("bloodirino_status")`, then always closes it.

local function extract_text(fmt_res)
  if type(fmt_res) ~= "table" then
    return ""
  end
  return fmt_res.text or fmt_res.content or fmt_res.output or ""
end

local function has_bloodirino_status(st_res)
  local records = (st_res and st_res.records) or {}
  for _, rec in ipairs(records) do
    if rec.app == "bloodirino" or rec.effective_app == "bloodirino" then
      return true, rec
    end
  end
  return false, nil
end

local function block_exists(block_id)
  local res = rex.session.list_blocks({})
  local blocks = (res and res.blocks) or {}
  for _, b in ipairs(blocks) do
    if b.block_id == block_id then
      return true
    end
  end
  return false
end

local created, create_err = rex.session.new_block({
  flavor = "com.superlogical.terminal.shell",
  label = "bloodirino-block-test",
  options = {
    command = { "bloodirino", "--pane", "--channels", "bloodirino", "--no-sound" },
  },
})
if create_err ~= nil or not created or not created.block_id then
  error("new_block failed: " .. tostring(create_err), 0)
end

local b, handle_err = rex.block(created.block_id, "com.superlogical.terminal")
if handle_err ~= nil or not b then
  pcall(function()
    rex.call("block.close", { session_id = rex.session_id, block_id = created.block_id })
  end)
  error("rex.block failed: " .. tostring(handle_err), 0)
end

local summary = {
  block_id = b.id,
  checks = {},
}

local ok, run_err = pcall(function()
  -- 1. Handle identity
  assert(b.id == created.block_id, "handle id mismatch")
  summary.checks.handle_id = true

  -- 2. Resize detached block
  local _, resize_err = b:resize({ columns = 100, rows = 30 })
  assert(resize_err == nil, "resize failed: " .. tostring(resize_err))
  summary.checks.resize = { columns = 100, rows = 30 }

  -- 3. Label lookup returns same block
  local by_label, label_err = rex.block("bloodirino-block-test")
  assert(label_err == nil and by_label ~= nil, "label lookup failed: " .. tostring(label_err))
  assert(by_label.id == b.id, "label lookup returned different block")
  summary.checks.label_lookup = true

  -- 4. Poll up to 4s for OSC 7501 status and non-empty active screen
  local osc_rec = nil
  local screen_text = ""
  for _ = 1, 16 do
    local st = b:program_status({})
    local found, rec = has_bloodirino_status(st)
    if found then
      osc_rec = rec
    end
    local fmt = b:format({
      area = { from = { tag = "active", x = 0, y = 0 } },
      trim = true,
    })
    screen_text = extract_text(fmt)
    if osc_rec ~= nil and screen_text ~= "" then
      break
    end
    rex.sleep(0.25)
  end
  assert(osc_rec ~= nil, "timed out waiting for OSC 7501 app=bloodirino status")
  assert(screen_text ~= "", "timed out waiting for non-empty active screen")
  summary.checks.osc7501 = {
    app = osc_rec.app,
    state = osc_rec.state,
    title = osc_rec.title,
    message = osc_rec.msg or osc_rec.message,
  }
  summary.checks.initial_screen_len = #screen_text

  -- 5. Inspect process, OSC 7577 resume records, and terminal modes
  local proc = b:process({})
  local resume = b:program_resume_records({})
  local modes = b:modes({})
  local resume_records = (resume and resume.records) or {}
  local resume_chosen = false
  local resume_trusted = false
  for _, rec in ipairs(resume_records) do
    if rec.chosen == true then
      resume_chosen = true
    end
    if rec.trusted == true then
      resume_trusted = true
    end
  end
  summary.checks.process_fg = proc and proc.foreground and proc.foreground.name or nil
  summary.checks.resume_records = #resume_records
  summary.checks.resume_chosen = resume_chosen
  summary.checks.resume_trusted = resume_trusted
  summary.checks.modes_count = modes and modes.modes and #modes.modes or 0

  -- 6. Send local /help command and verify help output renders
  local inp, inp_err = b:input({
    parts = {
      { text = "/help" },
      { key = "enter" },
    },
  })
  assert(inp_err == nil, "input failed: " .. tostring(inp_err))
  local help_seen = false
  for _ = 1, 8 do
    rex.sleep(0.25)
    local fmt = b:format({
      area = { from = { tag = "active", x = 0, y = 0 } },
      trim = true,
    })
    screen_text = extract_text(fmt)
    if screen_text:find("/join", 1, true)
      or screen_text:find("/details", 1, true)
      or screen_text:find("Commands", 1, true)
    then
      help_seen = true
      break
    end
  end
  assert(help_seen, "did not observe /help output in block screen")
  summary.checks.help_input = {
    bytes_written = inp and inp.bytes_written or 0,
    help_seen = true,
  }

  -- 7. Rename block and confirm original handle stays valid
  local _, ren_err = rex.session.set_block_label({
    block_id = b,
    label = "bloodirino-block-renamed",
  })
  assert(ren_err == nil, "set_block_label failed: " .. tostring(ren_err))
  local sz, sz_err = b:size({})
  assert(sz_err == nil and sz ~= nil, "size after rename failed: " .. tostring(sz_err))
  assert(sz.columns == 100, "unexpected columns after rename: " .. tostring(sz.columns))
  summary.checks.rename_keeps_handle = { columns = sz.columns, rows = sz.rows }

  -- 8. Verify init.lua action bloodirino_status sees the renamed detached block
  local status_list, inv_err = rex.invoke("bloodirino_status")
  assert(inv_err == nil and type(status_list) == "table", "rex.invoke bloodirino_status failed: " .. tostring(inv_err))
  local seen_in_action = false
  for _, entry in ipairs(status_list) do
    if entry.block_id == b.id then
      assert(entry.label == "bloodirino-block-renamed", "unexpected label in bloodirino_status: " .. tostring(entry.label))
      seen_in_action = true
      break
    end
  end
  assert(seen_in_action, "bloodirino_status did not include detached test block")
  summary.checks.bloodirino_status_action = { count = #status_list, saw_renamed = true }

  -- 8b. Verify bracketed paste handling delivers /highlights locally
  local paste_inp, paste_err = b:input({
    parts = {
      { paste = "/highlights" },
      { key = "enter" },
    },
  })
  assert(paste_err == nil, "paste input failed: " .. tostring(paste_err))
  local paste_seen = false
  for _ = 1, 8 do
    rex.sleep(0.25)
    local fmt = b:format({
      area = { from = { tag = "active", x = 0, y = 0 } },
      trim = true,
    })
    if extract_text(fmt):find("highlights:", 1, true) then
      paste_seen = true
      break
    end
  end
  assert(paste_seen, "did not observe /highlights output after bracketed paste")
  summary.checks.bracketed_paste = {
    bytes_written = paste_inp and paste_inp.bytes_written or 0,
    highlights_seen = true,
  }

  -- 8c. Verify bloodirino_next_mention action runs cleanly
  local nm_res, nm_err = rex.invoke("bloodirino_next_mention")
  assert(nm_err == nil and type(nm_res) == "table", "bloodirino_next_mention failed: " .. tostring(nm_err))
  summary.checks.next_mention_action = nm_res
end)

-- 9. Always close the detached test block
local close_ok = pcall(function()
  b:close({})
end)
rex.sleep(0.2)
local still_exists = block_exists(b.id)
summary.checks.closed = close_ok and not still_exists

if not ok then
  error(tostring(run_err), 0)
end
assert(summary.checks.closed, "detached test block was not closed cleanly")

return summary
