--!strict
-- Client bootstrap: shows the main menu on join (UI only; no server involvement).

local MenuController = require(script.Parent:WaitForChild("MainMenu"):WaitForChild("MenuController"))

MenuController.start()
