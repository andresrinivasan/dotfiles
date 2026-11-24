-- Better format-less pasting and bypass JavaScript field pasting blocks

local module = {}

hs.hotkey.bind({"cmd", "alt"}, "V", function()
  local contents = hs.pasteboard.getContents()
  if contents then
    hs.eventtap.keyStrokes(contents)
  else
    hs.alert.show("Clipboard is empty")
  end
end)

local function replaceQuotes(s)
  local text = hs.pasteboard.getContents()
  if text then
    local replaced = text
    replaced = replaced:gsub("\u{201C}", '"')  -- left double quote
    replaced = replaced:gsub("\u{201D}", '"')  -- right double quote
    replaced = replaced:gsub("\u{2018}", "'")  -- left single quote
    replaced = replaced:gsub("\u{2019}", "'")  -- right single quote
    if replaced ~= text then
      hs.pasteboard.setContents(replaced)
    end
  end
end

module.watcher = hs.pasteboard.watcher.new(replaceQuotes)
module.watcher:start()

return module