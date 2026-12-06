-- Hide: Blizzard's player frame pieces and action bar art are hidden by moving
-- them under a hidden frame, never by calling their Show/Hide/SetAlpha, hooking
-- those, or writing fields on them (any of which taints Blizzard's code).
local addon = require("support.addon")
local wow = require("support.wow")

describe("Hide", function()
    local A, player, content, portrait, bar, endCaps, border

    local function load(db)
        A = addon.load({ db = db, setup = function(w)
            player = w.NewFrame("Frame", "PlayerFrame", _G.UIParent)
            content = w.NewFrame("Frame", nil, player)
            portrait = w.NewFrame("Texture", nil, player)
            player.GetChildren = function() return content end
            player.GetRegions = function() return portrait end
            bar = w.NewFrame("Frame", "MainActionBar", _G.UIParent)
            endCaps = w.NewFrame("Frame", nil, bar)
            border = w.NewFrame("Frame", nil, bar)
            bar.EndCaps, bar.BorderArt = endCaps, border
        end })
    end
    local function hidden() return A.ns.Style.hiddenParent end

    -- Anything the add-on put on a Blizzard object: a field, or a hooked method.
    local function touched(obj)
        local keys = {}
        for k in pairs(obj) do
            if k ~= "__state" then keys[#keys + 1] = tostring(k) end
        end
        return keys
    end

    after_each(function() wow.uninstall() end)

    it("moves the player frame's pieces and the bar art under the hidden frame", function()
        load()
        assert.are.equal(hidden(), content:GetParent())
        assert.are.equal(hidden(), portrait:GetParent())
        assert.are.equal(hidden(), endCaps:GetParent())
        assert.are.equal(hidden(), border:GetParent())
        assert.are.equal(_G.UIParent, player:GetParent())
        assert.is_true(A.ns.Hide.IsStashed(content))
    end)

    it("never calls, hooks or writes on Blizzard's pieces", function()
        load()
        for _, obj in ipairs({ content, portrait, endCaps, border }) do
            assert.are.same({}, touched(obj))
            assert.is_true(obj:IsShown())
            assert.are.equal(1, obj:GetAlpha())
        end
    end)

    it("puts each piece back where it was when turned off", function()
        load()
        A.slash("frame")
        assert.are.equal(player, content:GetParent())
        assert.are.equal(player, portrait:GetParent())
        assert.are.equal(hidden(), endCaps:GetParent())
        assert.is_false(A.ns.Hide.IsStashed(content))
        A.TF.db.hideBarArt = false
        A.TF:ApplyHiding()
        assert.are.equal(bar, endCaps:GetParent())
        assert.are.equal(bar, border:GetParent())
    end)

    it("leaves pieces alone when hiding is off", function()
        load({ hidePlayerFrame = false, hideBarArt = false })
        assert.are.equal(player, content:GetParent())
        assert.are.equal(bar, endCaps:GetParent())
    end)

    it("waits for combat to end before moving anything", function()
        load({ hidePlayerFrame = false })
        A.combat(true)
        A.TF.db.hidePlayerFrame = true
        A.TF:ApplyHiding()
        A.TF:ApplyHiding()
        assert.are.equal(player, content:GetParent())
        A.combat(false)
        assert.are.equal(hidden(), content:GetParent())
        -- Turned back off in a later fight, and on again before it ends: the last choice wins.
        A.combat(true)
        A.TF.db.hidePlayerFrame = false
        A.TF:ApplyHiding()
        A.TF.db.hidePlayerFrame = true
        A.TF:ApplyHiding()
        A.combat(false)
        assert.are.equal(hidden(), content:GetParent())
    end)
end)
