-- One merged plugin: gvfs, ucp and no-status setup live in `features`.
require("features"):setup()

-------------------------------------------DISPLAY DISK SPACE
-- Hides the top header panel completely
Header.render = function() return {} end


