-- Bloodirino integration for ~/.config/rex/init.lua
--
-- Features:
--   1. OSC 7577 Program Resume trust rule for bloodirino panes
--   2. Custom Rex actions using rex.layout (open tab, split beside, balanced grid)
--   3. Keybindings: Alt+Shift+T (tab), Alt+Shift+S (split), Alt+Shift+G (grid)
--   4. Optional listener for OSC 7501 Program Status changes (mentions, auth, disconnects)

rex.set("resume.trust.bloodirino", {
  command = { "bloodirino" },
  flags = {
    ["--pane"] = "keep",
    ["--no-sound"] = "keep",
    ["--channels"] = { "keep", values = 1 },
    ["--kitty"] = { "keep", values = 1 },
  },
})

local function normalize_channel(raw)
  if not raw then
    return ""
  end
  return raw:gsub("^%s+", ""):gsub("%s+$", ""):gsub("^#", ""):lower()
end

local function chat_block(ch)
  return rex.layout.block({
    flavor = "com.superlogical.terminal.shell",
    label = "#" .. ch,
    options = {
      command = { "bloodirino", "--pane", "--channels", ch },
    },
  })
end

rex.action({
  name = "bloodirino_open",
  title = "Bloodirino: Open Twitch Channel",
  description = "Open a Twitch chat channel in a new Rex tab",
  run = function(_ctx, _args)
    local raw = rex.ui.input({
      title = "Twitch channel to open",
      placeholder = "e.g. xqc",
      confirm = "Open Tab",
    })
    local ch = normalize_channel(raw)
    if ch == "" then
      return
    end
    rex.session.new_window({
      window_label = "#" .. ch,
      layout = chat_block(ch),
    })
  end,
})

rex.action({
  name = "bloodirino_split",
  title = "Bloodirino: Split Twitch Channel",
  description = "Open a Twitch chat channel in a split beside the focused pane",
  run = function(_ctx, _args)
    local raw = rex.ui.input({
      title = "Twitch channel to split beside current pane",
      placeholder = "e.g. cutedog_",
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
  name = "bloodirino_grid",
  title = "Bloodirino: Open Twitch Grid",
  description = "Open multiple Twitch chat channels in a balanced split grid",
  run = function(_ctx, _args)
    local raw = rex.ui.input({
      title = "Twitch channels (comma-separated)",
      placeholder = "xqc, cutedog_, forsen, lirik",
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
      label = "#" .. chans[1]
    elseif #chans == 2 then
      label = "#" .. chans[1] .. " | #" .. chans[2]
    elseif #chans == 3 then
      label = "#" .. chans[1] .. " | #" .. chans[2] .. " | #" .. chans[3]
    else
      label = "#" .. chans[1] .. " | #" .. chans[2] .. " +" .. tostring(#chans - 2)
    end

    rex.session.new_window({
      window_label = label,
      layout = layout,
    })
  end,
})

rex.bind("alt+shift+t", "bloodirino_open")
rex.bind("alt+shift+s", "bloodirino_split")
rex.bind("alt+shift+g", "bloodirino_grid")

-- Optional (available in newer Rex builds): react to OSC 7501 status changes
-- rex.on("terminal.program_status_changed", function(ev)
--   if ev.app == "bloodirino" and ev.state == "blocked" and ev.kind == "question" then
--     -- Hook your own desktop notification, sound, or logging here.
--   end
-- end)
