-- Core/Style.lua: colors, frame opacity and movers.
local addon = require("support.addon")
local wow = require("support.wow")

describe("Style", function()
    local A, TF, Style
    local function load(db)
        A = addon.load({ db = db })
        TF, Style = A.TF, A.ns.Style
    end
    after_each(function() wow.uninstall() end)

    it("Hex rounds each channel", function()
        load()
        assert.are.equal("ff4d4d", Style.Hex({ 1, 0.3, 0.3 }))
        assert.are.equal("000000", Style.Hex({ 0, 0, 0 }))
        assert.are.equal(Style.Hex(Style.colors.bad), Style.HEX.bad)
    end)

    describe("ShowProtected", function()
        local f, holder, settled
        local function setup(shown)
            load()
            f = CreateFrame("Frame", nil, _G.UIParent)
            f:SetShown(shown)
            holder, settled = {}, 0
        end
        local function apply(show) Style.ShowProtected(f, show, holder, function() settled = settled + 1 end) end

        it("shows and hides at once out of combat", function()
            setup(false)
            apply(true)
            assert.is_true(f:IsShown())
            apply(false)
            assert.is_false(f:IsShown())
            assert.are.equal(0, settled)
        end)

        it("fades a frame that should hide in combat, and settles once after", function()
            setup(true)
            A.combat(true)
            apply(false)
            apply(false)
            assert.is_true(f:IsShown())
            assert.are.equal(0, f:GetAlpha())
            assert.is_true(holder.combatHidden)
            A.combat(false)
            assert.are.equal(1, settled)
        end)

        it("undoes the fade when the frame is wanted again in the same fight", function()
            setup(true)
            A.combat(true)
            apply(false)
            apply(true)
            assert.is_nil(holder.combatHidden)
            assert.is_true(f:IsShown())
        end)

        it("holds back a frame that should appear in combat until it ends", function()
            setup(false)
            A.combat(true)
            apply(true)
            assert.is_false(f:IsShown())
            A.combat(false)
            assert.are.equal(1, settled)
        end)

        it("leaves a hidden frame alone when it should stay hidden", function()
            setup(false)
            A.combat(true)
            apply(false)
            A.combat(false)
            assert.are.equal(0, settled)
        end)
    end)

    it("CopyBox starts hidden and opens holding the text", function()
        load()
        local box = Style.CopyBox("TankForgeUITestCopy", 400, 200, "Copy this")
        assert.is_false(box:IsShown())
        box:Open("hello")
        assert.is_true(box:IsShown())
        assert.are.equal("hello", box.edit:GetText())
        assert.are.equal("Copy this", box.text:GetText())
    end)

    describe("AutoHide", function()
        it("hides the frame after the delay, and only checks while a hide is pending", function()
            load()
            local f = CreateFrame("Frame", nil, _G.UIParent)
            assert.is_nil(f:GetScript("OnUpdate"))
            Style.AutoHide(f, 5)
            assert.is_function(f:GetScript("OnUpdate"))
            wow.advance(4)
            wow.run(f, "OnUpdate", 0.1)
            assert.is_true(f:IsShown())
            wow.advance(2)
            wow.run(f, "OnUpdate", 0.1)
            assert.is_false(f:IsShown())
            assert.is_nil(f:GetScript("OnUpdate"))
            assert.is_nil(f.hideAt)
        end)

        it("waits while the mouse is over it, and nil or 0 cancels", function()
            load()
            local f = CreateFrame("Frame", nil, _G.UIParent)
            local over = true
            rawset(f, "IsMouseOver", function() return over end)
            Style.AutoHide(f, 1)
            wow.advance(2)
            wow.run(f, "OnUpdate", 0.1)
            assert.is_true(f:IsShown())
            over = false
            wow.run(f, "OnUpdate", 0.1)
            assert.is_false(f:IsShown())
            f:Show()
            Style.AutoHide(f, 1)
            Style.AutoHide(f, nil)
            assert.is_nil(f:GetScript("OnUpdate"))
            Style.AutoHide(f, 0)
            assert.is_nil(f:GetScript("OnUpdate"))
        end)
    end)

    it("RoundPortrait has a masked texture and a ring that recolors", function()
        load()
        local p = Style.RoundPortrait(_G.UIParent, 39)
        assert.is_not_nil(p.tex)
        assert.is_not_nil(p.tex.mask)
        assert.are.equal(p.ring, p.borderTextures[1])
        local got
        local set = p.ring.SetVertexColor
        p.ring.SetVertexColor = function(self, r, ...) got = r return set(self, r, ...) end
        Style.SetBorderColor(p, 0.5, 0, 0, 1)
        assert.are.equal(0.5, got)
    end)

    it("PowerColor", function()
        load()
        assert.are.equal(Style.colors.rage, Style.PowerColor(1))
        assert.are.equal(Style.colors.energy, Style.PowerColor(3))
        assert.are.equal(Style.colors.mana, Style.PowerColor(0))
        assert.are.equal(Style.colors.mana, Style.PowerColor(nil))
    end)

    it("SetText only touches the widget when the text changes", function()
        load()
        local fs = wow.NewFrame("FontString")
        local calls = 0
        rawset(fs, "SetText", function() calls = calls + 1 end)
        Style.SetText(fs, "a")
        Style.SetText(fs, "a")
        Style.SetText(fs, nil)
        assert.are.equal(2, calls)
    end)

    it("SetRoleIcon shows known roles, hides the rest, and only redraws on a change", function()
        load()
        local tex = Style.RoleIcon(_G.UIParent, 14)
        assert.is_false(tex:IsShown())
        local calls = 0
        rawset(tex, "SetTexCoord", function() calls = calls + 1 end)
        Style.SetRoleIcon(tex, "TANK")
        Style.SetRoleIcon(tex, "TANK")
        assert.is_true(tex:IsShown())
        assert.are.equal("TANK", tex.role)
        assert.are.equal(1, calls)
        Style.SetRoleIcon(tex, "DAMAGER")
        assert.are.equal(2, calls)
        for _, role in ipairs({ "NONE", "nonsense" }) do
            Style.SetRoleIcon(tex, "HEALER")
            Style.SetRoleIcon(tex, role)
            assert.is_false(tex:IsShown())
        end
        Style.SetRoleIcon(tex, nil)
        assert.is_false(tex:IsShown())
    end)

    it("SetAlertBorder recolors only when the alert turns on or off", function()
        load()
        local f = wow.NewFrame("Frame")
        local tex = wow.NewFrame("Texture")
        f.borderTextures = { tex }
        local calls, last = 0, nil
        tex.SetVertexColor = function(_, r, g, b, a) calls = calls + 1 last = { r, g, b, a } end
        Style.SetAlertBorder(f, false)
        Style.SetAlertBorder(f, nil)
        assert.are.equal(1, calls)
        assert.are.same({ 0, 0, 0, 1 }, last)
        Style.SetAlertBorder(f, true, 0.95)
        Style.SetAlertBorder(f, true, 0.95)
        assert.are.equal(2, calls)
        assert.are.same({ 0.95, 0.15, 0.15, 1 }, last)
        Style.SetAlertBorder(f, false)
        assert.are.equal(3, calls)
    end)

    describe("FrameAlpha", function()
        it("uses the out-of-combat alpha out of combat", function()
            load()
            assert.are.equal(0.6, Style.FrameAlpha({ alpha = 1, oocAlpha = 0.6 }))
            assert.are.equal(0.8, Style.FrameAlpha({ alpha = 0.8 }))
        end)

        it("uses the in-combat alpha in combat", function()
            load()
            A.combat(true)
            assert.are.equal(1, Style.FrameAlpha({ alpha = 1, oocAlpha = 0.6 }))
        end)

        it("is fully opaque while unlocked or without settings", function()
            load()
            assert.are.equal(1, Style.FrameAlpha(nil))
            Style.SetUnlocked(true)
            assert.are.equal(1, Style.FrameAlpha({ alpha = 0.2, oocAlpha = 0.2 }))
        end)
    end)

    describe("movers", function()
        it("places frames at their saved position", function()
            load({ positions = { hud = { "TOP", "TOP", 10, -20 } } })
            local p = { Style.movers.hud:GetPoint(1) }
            assert.are.same({ "TOP", _G.UIParent, "TOP", 10, -20 }, p)
        end)

        it("falls back to the default for an unusable saved position", function()
            load({ positions = { hud = { 1, 2 }, threat = "junk" } })
            assert.are.equal("CENTER", (Style.movers.hud:GetPoint(1)))
            assert.are.equal("CENTER", (Style.movers.threat:GetPoint(1)))
        end)

        it("won't unlock in combat, and locks when combat starts", function()
            load()
            A.combat(true)
            Style.SetUnlocked(true)
            assert.is_false(Style.IsUnlocked())
            A.combat(false)
            Style.SetUnlocked(true)
            assert.is_true(Style.IsUnlocked())
            assert.is_true(Style.movers.hud.box:IsShown())
            A.combat(true)
            assert.is_false(Style.IsUnlocked())
        end)

        it("calls onLock once when locked again", function()
            load()
            local n = 0
            Style.SetUnlocked(true, { onLock = function() n = n + 1 end })
            Style.SetUnlocked(false)
            Style.SetUnlocked(false)
            assert.are.equal(1, n)
        end)

        describe("EdgePoint", function()
            local W, H = 1600, 900
            local cases = {
                { "top left", 30, 850, "TOPLEFT", 30, -50 },
                { "top middle", 750, 850, "TOP", 0, -50 },
                { "top right", 1450, 850, "TOPRIGHT", -50, -50 },
                { "bottom left", 30, 150, "BOTTOMLEFT", 30, 50 },
                { "bottom middle", 750, 150, "BOTTOM", 0, 50 },
                { "bottom right", 1450, 150, "BOTTOMRIGHT", -50, 50 },
                { "left, just above mid-height", 30, 500, "TOPLEFT", 30, -400 },
                { "left, just below mid-height", 30, 480, "BOTTOMLEFT", 30, 380 },
            }
            for _, c in ipairs(cases) do
                it("measures a frame at the " .. c[1] .. " from " .. c[4], function()
                    load()
                    -- a 100x100 frame with its top-left corner at (left, top)
                    assert.are.same({ c[4], c[4], c[5], c[6] }, Style.EdgePoint(c[2], c[3], 100, 100, W, H))
                end)
            end

            it("keeps two frames in the same corner the same distance apart at any screen height", function()
                load()
                -- healer above party, both near the top left (the 85% -> 90% overlap)
                local a = Style.EdgePoint(36, 750, 250, 50, W, H)
                local b = Style.EdgePoint(37, 680, 190, 178, W, H)
                assert.are.equal(a[1], b[1])
                for _, ph in ipairs({ 800, 853, 903, 1080 }) do
                    -- where each top lands on a screen of height ph
                    local topA, topB = ph + a[4], ph + b[4]
                    assert.are.equal(70, topA - topB)
                end
            end)
        end)

        describe("NeedsNormalising", function()
            it("is true for points measured from mid-height or the center", function()
                load()
                assert.is_true(Style.NeedsNormalising({ "LEFT", "LEFT", 37, 145 }))
                assert.is_true(Style.NeedsNormalising({ "RIGHT", "RIGHT", -17, 12 }))
                assert.is_true(Style.NeedsNormalising({ "CENTER", "CENTER", 0, 0 }))
                assert.is_true(Style.NeedsNormalising({ "TOPLEFT", "LEFT", 0, 0 }))
            end)

            it("is false for corner and edge points and for unusable entries", function()
                load()
                for _, point in ipairs({ "TOPLEFT", "TOP", "TOPRIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }) do
                    assert.is_false(Style.NeedsNormalising({ point, point, 1, 2 }))
                end
                assert.is_false(Style.NeedsNormalising(nil))
                assert.is_false(Style.NeedsNormalising("junk"))
                assert.is_false(Style.NeedsNormalising({ 1, 2 }))
            end)
        end)

        describe("normalising saved positions", function()
            -- Load without logging in, give the screen and the party anchor a size
            -- and place, then log in.
            local function loadLaidOut(db, inCombat)
                A = addon.load({ db = db, login = false })
                TF, Style = A.TF, A.ns.Style
                rawset(_G.UIParent, "GetWidth", function() return 1600 end)
                rawset(_G.UIParent, "GetHeight", function() return 900 end)
                local party = Style.movers.party
                rawset(party, "GetLeft", function() return 37 end)
                rawset(party, "GetTop", function() return 700 end)
                rawset(party, "GetWidth", function() return 190 end)
                rawset(party, "GetHeight", function() return 178 end)
                if inCombat then wow.world.inCombat = true end
                A.fire("PLAYER_LOGIN")
            end

            it("re-saves a mid-height position from the nearest corner, where the frame is now", function()
                loadLaidOut({ positions = { party = { "LEFT", "LEFT", 37, 145 }, hud = { "TOPLEFT", "TOPLEFT", 5, -6 } } })
                assert.are.same({ "TOPLEFT", "TOPLEFT", 37, -200 }, TF.db.positions.party)
                assert.are.same({ "TOPLEFT", _G.UIParent, "TOPLEFT", 37, -200 }, { Style.movers.party:GetPoint(1) })
                assert.are.same({ "TOPLEFT", "TOPLEFT", 5, -6 }, TF.db.positions.hud)
            end)

            it("waits for the end of combat", function()
                loadLaidOut({ positions = { party = { "LEFT", "LEFT", 37, 145 } } }, true)
                assert.are.same({ "LEFT", "LEFT", 37, 145 }, TF.db.positions.party)
                A.combat(false)
                assert.are.same({ "TOPLEFT", "TOPLEFT", 37, -200 }, TF.db.positions.party)
            end)

            it("leaves positions alone while the screen has no size", function()
                load({ positions = { party = { "LEFT", "LEFT", 37, 145 } } })
                assert.are.same({ "LEFT", "LEFT", 37, 145 }, TF.db.positions.party)
            end)
        end)

        it("re-places frames when the UI scale changes, after combat", function()
            load({ positions = { hud = { "TOP", "TOP", 10, -20 } } })
            A.combat(true)
            Style.movers.hud:ClearAllPoints()
            A.fire("UI_SCALE_CHANGED")
            assert.are.equal(0, #A.messages("SCREEN_CHANGED"))
            A.combat(false)
            A.fire("DISPLAY_SIZE_CHANGED")
            assert.are.equal(2, #A.messages("SCREEN_CHANGED"))
            assert.are.same({ "TOP", _G.UIParent, "TOP", 10, -20 }, { Style.movers.hud:GetPoint(1) })
        end)

        it("reset forgets saved positions", function()
            load({ positions = { hud = { "TOP", "TOP", 10, -20 } } })
            A.slash("reset")
            assert.are.same({}, TF.db.positions)
            assert.are.equal("CENTER", (Style.movers.hud:GetPoint(1)))
        end)
    end)
end)
