-- Capillary integration for ~/.config/rex/init.lua
--
-- Features:
--   1. OSC 7577 Program Resume trust rule for capillary panes
--   2. Custom Rex actions using rex.layout (open tab, split beside, balanced grid, merged feed)
--   3. Block-handle actions using rex.block(...) (jump, send, inspect status)
--   4. Keybindings: Ctrl+Shift+T (tab), Ctrl+Shift+S (split), Ctrl+Shift+G (grid),
--      Ctrl+Shift+J (jump), Ctrl+Shift+M (send message), Ctrl+Shift+N (next mention),
--      Ctrl+Shift+O (channel overview HUD)
--   5. Optional listener for OSC 7501 Program Status changes (mentions, auth, disconnects)

rex.set("resume.trust.capillary", {
  command = { "capillary" },
  flags = {
    ["--pane"] = "keep",
    ["--no-sound"] = "keep",
    ["--channels"] = { "keep", values = 1 },
    ["--feed"] = { "keep", values = 1 },
    ["--kitty"] = { "keep", values = 1 },
  },
})

local function normalize_channel(raw)
  if not raw then
    return ""
  end
  local cleaned = raw:gsub("^%s+", ""):gsub("%s+$", "")
  local prefix, rest = cleaned:match("^([%a]+):(.+)$")
  if prefix and rest then
    local p = prefix:lower()
    local r = rest:gsub("^%s+", ""):gsub("%s+$", ""):gsub("^#", "")
    if p == "youtube" or p == "yt" then
      return "youtube:" .. r
    elseif p == "x" or p == "twitter" then
      return "x:" .. r
    elseif p == "kick" or p == "kc" then
      return "kick:" .. r:lower()
    elseif p == "twitch" or p == "tw" then
      return "twitch:" .. r:lower()
    end
  end
  return cleaned:gsub("^#", ""):lower()
end

local function chat_block(ch)
  local norm = normalize_channel(ch)
  return rex.layout.block({
    flavor = "com.superlogical.terminal.shell",
    label = norm,
    options = {
      command = { "capillary", "--pane", "--channels", norm },
    },
  })
end

rex.action({
  name = "capillary_open",
  title = "Capillary: Open Channel",
  description = "Open a live chat source (twitch:/kick:/youtube:/x:) in a new Rex tab",
  run = function(_ctx, _args)
    local raw = rex.ui.input({
      title = "Channel to open (platform:channel)",
      placeholder = "e.g. twitch:xqc, kick:xqc, yt:@handle, x:id",
      confirm = "Open Tab",
    })
    local ch = normalize_channel(raw)
    if ch == "" then
      return
    end
    rex.session.new_window({
      window_label = ch,
      layout = chat_block(ch),
    })
  end,
})

rex.action({
  name = "capillary_split",
  title = "Capillary: Split Channel",
  description = "Open a live chat source in a split beside the focused pane",
  run = function(_ctx, _args)
    local raw = rex.ui.input({
      title = "Channel to split beside current pane",
      placeholder = "e.g. kick:xqc or twitch:forsen",
      confirm = "Split Right",
    })
    local ch = normalize_channel(raw)
    if ch == "" then
      return
    end
    rex.session.new_split({
      direction = "horizontal",
      side = "after",
      focus = true,
      layout = chat_block(ch),
    })
  end,
})

rex.action({
  name = "capillary_merge",
  title = "Capillary: Open Merged Feed",
  description = "Open a single merged Capillary feed combining multiple platforms",
  args = {
    name = "string?",
    sources = "string?",
  },
  run = function(_ctx, args)
    args = args or {}
    local name = args.name
    if not name or name == "" then
      name = rex.ui.input({
        title = "Merged feed name",
        placeholder = "e.g. multichat",
        confirm = "Next",
      })
    end
    if not name or name == "" then
      return
    end
    name = name:gsub("^%s+", ""):gsub("%s+$", "")

    local raw_sources = args.sources
    if not raw_sources or raw_sources == "" then
      raw_sources = rex.ui.input({
        title = "Sources (comma-separated platform:channel)",
        placeholder = "twitch:capillary,kick:capillary,yt:@capillary,x:capillary",
        confirm = "Open Merged Feed",
      })
    end
    if not raw_sources or raw_sources == "" then
      return
    end

    local norms = {}
    for tok in raw_sources:gmatch("[^,%s]+") do
      local n = normalize_channel(tok)
      if n ~= "" then
        norms[#norms + 1] = n
      end
    end
    if #norms == 0 then
      return
    end
    local feed_spec = name .. "=" .. table.concat(norms, ",")
    rex.session.new_window({
      window_label = name .. " (" .. tostring(#norms) .. ")",
      layout = rex.layout.block({
        flavor = "com.superlogical.terminal.shell",
        label = name,
        options = {
          command = { "capillary", "--internal-tabs", "--feed", feed_spec },
        },
      }),
    })
    return { opened = true, feed = name, sources = norms }
  end,
})

rex.action({
  name = "capillary_grid",
  title = "Capillary: Open Channel Grid",
  description = "Open multiple chat sources in a balanced split grid",
  run = function(_ctx, _args)
    local raw = rex.ui.input({
      title = "Channels (comma-separated platform:channel)",
      placeholder = "twitch:xqc, kick:xqc, youtube:@capillary, x:capillary",
      confirm = "Open Grid",
    })
    if not raw or raw == "" then
      return
    end
    local chans = {}
    for c in raw:gmatch("[^,%s]+") do
      local norm = normalize_channel(c)
      if norm ~= "" then
        chans[#chans + 1] = norm
      end
    end
    if #chans == 0 then
      return
    end

    local function hrow(list, i, n)
      if n <= 1 then
        return chat_block(list[i])
      end
      return rex.layout.horizontal(1.0 / n, chat_block(list[i]), hrow(list, i + 1, n - 1))
    end

    local layout
    if #chans <= 2 then
      layout = hrow(chans, 1, #chans)
    else
      local top_n = math.ceil(#chans / 2)
      layout = rex.layout.vertical(0.5, hrow(chans, 1, top_n), hrow(chans, top_n + 1, #chans - top_n))
    end

    local label
    if #chans == 1 then
      label = chans[1]
    elseif #chans == 2 then
      label = chans[1] .. " | " .. chans[2]
    elseif #chans == 3 then
      label = chans[1] .. " | " .. chans[2] .. " | " .. chans[3]
    else
      label = chans[1] .. " | " .. chans[2] .. " +" .. tostring(#chans - 2)
    end

    rex.session.new_window({
      window_label = label,
      layout = layout,
    })
  end,
})

local function sanitize_chat_line(raw)
  if type(raw) ~= "string" then
    return ""
  end
  local cleaned = raw:gsub("[%c]", " ")
  cleaned = cleaned:gsub("^%s+", ""):gsub("%s+$", "")
  return cleaned
end

local function is_capillary_cmd(cmd)
  if type(cmd) ~= "table" or type(cmd[1]) ~= "string" then
    return false
  end
  local exe = cmd[1]
  return exe == "capillary" or exe:sub(-10) == "/capillary"
end

local function find_capillary_blocks(session_id)
  local res = rex.session.list_blocks({ session_id = session_id })
  local blocks = (res and res.blocks) or {}
  local found = {}

  for _, b in ipairs(blocks) do
    if b.flavor == "com.superlogical.terminal.shell" then
      local h = rex.block(b.block_id, "com.superlogical.terminal")
      if h then
        local st = h:program_status({})
        local rr = h:program_resume_records({})
        local pr = h:process({})

        local matched = false
        local state = nil
        local status_title = nil
        local status_message = nil

        local st_records = (st and st.records) or {}
        for _, rec in ipairs(st_records) do
          if rec.app == "capillary" or rec.effective_app == "capillary" then
            matched = true
            state = rec.state
            status_title = rec.title
            status_message = rec.msg or rec.message
            break
          end
        end

        if pr and pr.foreground and pr.foreground.name == "capillary" then
          matched = true
        end

        local resume_chosen = false
        local rr_records = (rr and rr.records) or {}
        for _, rec in ipairs(rr_records) do
          local cmd = rec.command or rec.argv
          if is_capillary_cmd(cmd) then
            matched = true
          end
          if rec.chosen == true then
            resume_chosen = true
          end
        end

        if matched then
          local label = b.label or b.block_id
          local has_mention = (state == "blocked") or (label:match("%(!%d+%)") ~= nil)
          local sz = h:size({})
          found[#found + 1] = {
            id = b.block_id,
            label = label,
            handle = h,
            state = state,
            status_title = status_title,
            status_message = status_message,
            has_mention = has_mention,
            resume_chosen = resume_chosen,
            size = sz,
          }
        end
      end
    end
  end

  table.sort(found, function(a, b)
    if a.has_mention ~= b.has_mention then
      return a.has_mention
    end
    return a.label:lower() < b.label:lower()
  end)

  return found
end

rex.action({
  name = "capillary_jump",
  title = "Capillary: Jump to Channel",
  description = "Jump to an open Capillary chat block, prioritizing unread mentions",
  run = function(ctx, _args)
    local entries = find_capillary_blocks(ctx.session_id)
    if #entries == 0 then
      return { jumped = false, reason = "no capillary blocks" }
    end

    local items = {}
    local by_id = {}
    for _, entry in ipairs(entries) do
      items[#items + 1] = {
        id = entry.id,
        title = entry.label,
        subtitle = entry.status_message or entry.status_title or "",
        detail = entry.has_mention and "MENTION" or (entry.state or "open"),
      }
      by_id[entry.id] = entry.handle
    end

    local picked_id = rex.ui.pick({
      title = "Jump to Capillary channel",
      items = items,
    })
    if not picked_id then
      return { jumped = false, reason = "cancelled" }
    end

    local handle = by_id[picked_id]
    if not handle then
      return { jumped = false, reason = "block not found" }
    end

    local _, err = rex.session.focus_block({ block_id = handle })
    if err ~= nil then
      return { jumped = false, reason = err }
    end
    return { jumped = true, block_id = handle.id }
  end,
})

rex.action({
  name = "capillary_send",
  title = "Capillary: Send to Channel",
  description = "Send a sanitized chat line or slash command to a Capillary block",
  args = {
    block = "string?",
    message = "string?",
  },
  run = function(ctx, args)
    args = args or {}
    local handle = nil

    if args.block and args.block ~= "" then
      handle = rex.block(args.block, "com.superlogical.terminal")
      if not handle then
        local target = normalize_channel(args.block)
        local entries = find_capillary_blocks(ctx.session_id)
        for _, entry in ipairs(entries) do
          if normalize_channel(entry.label) == target then
            handle = entry.handle
            break
          end
        end
      end
      if not handle then
        error("Capillary block not found: " .. tostring(args.block), 0)
      end
    else
      local entries = find_capillary_blocks(ctx.session_id)
      if #entries == 0 then
        return { sent = false, reason = "no capillary blocks" }
      end
      local items = {}
      local by_id = {}
      for _, entry in ipairs(entries) do
        items[#items + 1] = {
          id = entry.id,
          title = entry.label,
          subtitle = entry.status_message or entry.status_title or "",
          detail = entry.has_mention and "MENTION" or (entry.state or "open"),
        }
        by_id[entry.id] = entry.handle
      end
      local picked_id = rex.ui.pick({
        title = "Send message to Capillary channel",
        items = items,
      })
      if not picked_id then
        return { sent = false, reason = "cancelled" }
      end
      handle = by_id[picked_id]
    end

    local raw_msg = args.message
    if raw_msg == nil then
      raw_msg = rex.ui.input({
        title = "Message or slash command",
        placeholder = "e.g. /help or hello chat",
        confirm = "Send",
      })
    end

    local clean = sanitize_chat_line(raw_msg)
    if clean == "" then
      return { sent = false, reason = "empty message" }
    end

    local res, err = handle:input({
      parts = {
        { text = clean },
        { key = "enter" },
      },
    })
    if err ~= nil then
      error("Failed to send to block: " .. tostring(err), 0)
    end
    return {
      sent = true,
      block_id = handle.id,
      bytes_written = (res and res.bytes_written) or 0,
    }
  end,
})

rex.action({
  name = "capillary_status",
  title = "Capillary: Inspect Open Channels",
  description = "Return status snapshots for all open Capillary blocks in the session",
  run = function(ctx, _args)
    local entries = find_capillary_blocks(ctx.session_id)
    local out = {}
    for _, entry in ipairs(entries) do
      out[#out + 1] = {
        block_id = entry.id,
        label = entry.label,
        state = entry.state,
        title = entry.status_title,
        message = entry.status_message,
        has_mention = entry.has_mention,
        resume_chosen = entry.resume_chosen,
        columns = entry.size and entry.size.columns or nil,
        rows = entry.size and entry.size.rows or nil,
      }
    end
    return out
  end,
})

rex.action({
  name = "capillary_next_mention",
  title = "Capillary: Jump to Next Mention",
  description = "Jump directly to the next open Capillary block with an unread mention",
  run = function(ctx, _args)
    local all = {}
    local seen_sessions = {}

    local function collect(sid)
      if not sid or seen_sessions[sid] then
        return
      end
      seen_sessions[sid] = true
      local entries = find_capillary_blocks(sid)
      for _, entry in ipairs(entries) do
        entry.session_id = sid
        all[#all + 1] = entry
      end
    end

    collect(ctx.session_id)
    local sl = rex.call("session.list")
    local sessions = (sl and sl.sessions) or {}
    for _, s in ipairs(sessions) do
      collect(s.session_id)
    end

    if #all == 0 then
      return { jumped = false, reason = "no capillary blocks" }
    end

    local target = nil
    for _, entry in ipairs(all) do
      if entry.has_mention and entry.id ~= ctx.block_id then
        target = entry
        break
      end
    end
    if not target then
      for _, entry in ipairs(all) do
        if entry.has_mention then
          target = entry
          break
        end
      end
    end
    if not target then
      local cur_idx = 0
      for i, entry in ipairs(all) do
        if entry.id == ctx.block_id then
          cur_idx = i
          break
        end
      end
      target = all[(cur_idx % #all) + 1]
    end

    local _, err = rex.session.focus_block({
      session_id = target.session_id,
      block_id = target.handle,
    })
    if err ~= nil then
      return { jumped = false, reason = err }
    end
    return {
      jumped = true,
      block_id = target.id,
      label = target.label,
      had_mention = target.has_mention,
    }
  end,
})

rex.action({
  name = "capillary_hud",
  title = "Capillary: Channel Overview HUD",
  description = "Open a floating overview HUD of all Capillary blocks across Rex sessions",
  run = function(_ctx, _args)
    local _, err = rex.session.new_layer({
      bounds = { 0.14, 0.12, 0.72, 0.76 },
      focus = true,
      layout = rex.layout.block({
        flavor = "com.superlogical.terminal.shell",
        label = "Capillary Overview",
        options = {
          command = { "capillary", "--hud-pane" },
        },
      }),
    })
    if err ~= nil then
      error("Failed to open Capillary HUD: " .. tostring(err), 0)
    end
    return { opened = true }
  end,
})

rex.bind("ctrl+shift+t", "capillary_open")
rex.bind("ctrl+shift+s", "capillary_split")
rex.bind("ctrl+shift+g", "capillary_grid")
rex.bind("ctrl+shift+j", "capillary_jump")
rex.bind("ctrl+shift+m", "capillary_send")
rex.bind("ctrl+shift+n", "capillary_next_mention")
rex.bind("ctrl+shift+o", "capillary_hud")

-- Optional (available in newer Rex builds): react to OSC 7501 status changes
-- rex.on("terminal.program_status_changed", function(ev)
--   if ev.app == "capillary" and ev.state == "blocked" and ev.kind == "question" then
--     -- Hook your own desktop notification, sound, or logging here.
--   end
-- end)
