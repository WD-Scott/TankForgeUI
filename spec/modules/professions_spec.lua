-- Professions: the minimap button's icon follows your first profession.
local addon = require("support.addon")
local wow = require("support.wow")

describe("Professions button", function()
    local A, spellbookReads, infoReads

    local function load()
        spellbookReads, infoReads = 0, 0
        A = addon.load({ setup = function(w)
            w.NewFrame("Frame", "Minimap", _G.UIParent)
            _G.GetProfessions = function() return 1, nil, nil, nil, 2 end
            _G.GetProfessionInfo = function(index)
                infoReads = infoReads + 1
                if index == 1 then return "Blacksmithing", 136241, 1, 75, 2, 10 end
                return "Cooking", 133971, 1, 75, 1, 20
            end
            _G.C_SpellBook.GetSpellBookItemInfo = function()
                spellbookReads = spellbookReads + 1
                return { spellID = 2018, name = "Blacksmithing" }
            end
        end })
    end

    after_each(function()
        _G.GetProfessions, _G.GetProfessionInfo = nil, nil
        wow.uninstall()
    end)

    it("shows the first profession's icon", function()
        load()
        local icon
        local tex = _G.TankForgeUIProfessionsButton.icon
        rawset(tex, "SetTexture", function(_, t) icon = t end)
        A.fire("SKILL_LINES_CHANGED")
        wow.advance(0)
        assert.are.equal(136241, icon)
    end)

    it("reads the icon once per burst of skill changes, without reading the spellbook", function()
        load()
        spellbookReads, infoReads = 0, 0
        for _ = 1, 5 do A.fire("SKILL_LINES_CHANGED") end
        assert.are.equal(0, infoReads)
        wow.advance(0)
        assert.are.equal(1, infoReads)
        assert.are.equal(0, spellbookReads)
    end)
end)
