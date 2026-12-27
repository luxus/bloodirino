-- Bloodirino integration for ~/.config/rex/init.lua
--
-- Features:
--   1. OSC 7577 Program Resume trust rule for bloodirino panes
--   2. Custom Rex actions using rex.layout (open tab, split beside, 2x2 grid)
--   3. Example listener for OSC 7501 Program Status changes (mentions, auth, disconnects)

rex.set("resume.trust.bloodirino", {
  command = { "bloodirino" },
  flags = {
    ["--pane"] = "keep",
    ["--no-sound"] = "keep",
    ["--channels"] = { "keep", values = 1 },
    ["--kitty"] = { "keep", values = 1 },
  },
})

rex.action("bloodirino.open", function()
  local channel = rex.ui.input({ prompt = "Twitch channel to open" })
  if not channel or channel == "" then
    return
  end
  channel = channel:gsub("^#", ""):lower()
  rex.session.new_window({
    window_label = "#" .. channel,
    layout = rex.layout.block({
      flavor = "com.superlogical.terminal.shell",
      label = "#" .. channel,
      options = {
        command = { "bloodirino", "--pane", "--channels", channel },
      },
    }),
  })
end)

rex.action("bloodirino.split", function()
  local channel = rex.ui.input({ prompt = "Twitch channel to split beside current pane" })
  if not channel or channel == "" then
    return
  end
  channel = channel:gsub("^#", ""):lower()
  rex.session.new_split({
    direction = "right",
    layout = rex.layout.block({
      flavor = "com.superlogical.terminal.shell",
      label = "#" .. channel,
      options = {
        command = { "bloodirino", "--pane", "--channels", channel },
      },
    }),
  })
end)

rex.action("bloodirino.grid", function()
  local raw = rex.ui.input({ prompt = "Comma-separated channels for grid layout (e.g. xqc,cutedog_,forsen,lirik)" })
  if not raw or raw == "" then
    return
  end
  local chans = {}
  for c in raw:gmatch("[^,%s]+") do
    chans[#chans + 1] = c:gsub("^#", ""):lower()
  end
  if #chans == 0 then
    return
  end

  local function leaf(ch)
    return rex.layout.block({
      flavor = "com.superlogical.terminal.shell",
      label = "#" .. ch,
      options = {
        command = { "bloodirino", "--pane", "--channels", ch },
      },
    })
  end

  local function hrow(list, i, n)
    if n <= 1 then
      return leaf(list[i])
    end
    return rex.layout.horizontal(1.0 / n, leaf(list[i]), hrow(list, i + 1, n - 1))
  end

  local layout
  if #chans <= 2 then
    layout = hrow(chans, 1, #chans)
  else
    local top_n = math.ceil(#chans / 2)
    layout = rex.layout.vertical(0.5, hrow(chans, 1, top_n), hrow(chans, top_n + 1, #chans - top_n))
  end

  rex.session.new_window({
    window_label = "Bloodirino (" .. tostring(#chans) .. ")",
    layout = layout,
  })
end)

-- Optional: react when a bloodirino pane receives a mention (OSC 7501 state=blocked, kind=question)
rex.on("terminal.program_status_changed", function(ev)
  if ev.app == "bloodirino" and ev.state == "blocked" and ev.kind == "question" then
    -- Hook your own desktop notification, sound, or logging here.
  end
end)
