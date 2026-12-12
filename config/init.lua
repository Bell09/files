require("gvfs"):setup()

-- Hide the status bar using the no-status plugin
require("no-status"):setup()

-------------------------------------------DISPLAY DISK SPACE
-- Hides the top header panel completely
Header.render = function() return {} end


