--[[
    ═══════════════════════════════════════════════════════════════
     ZYON HUB v3  ·  ASCENDIA ONLINE  ·  FULL + BEAUTIFUL
    ═══════════════════════════════════════════════════════════════
     ABAS:
       🏠 Início     → status ao vivo, diagnóstico rápido
       ⚔️ Quest      → Auto Quest completo (aceita → mata → entrega)
       🗡️ Farm       → Auto Farm, miniboss/boss, baús automáticos
       🔥 Combat     → Kill Aura, Auto All Skill (sem transformações)
       🎁 Codes      → resgata TODOS os codes ativos com 1 clique
       🌍 Travel     → andares, beacons, waypoints, coord manual
       👤 Player     → speed, fly, noclip, anti-AFK, respawn
       👁️ Visual     → ESP completo (nome, HP, distância, tracers)
       🛡️ Safety     → jitter/low-profile (padrão LIGADO)
       🔬 Debug      → diagnóstico completo do jogo/executor
    ─────────────────────────────────────────────────────────────
     • GUI nova: sidebar com ícones, gradiente, toggles iOS
       animados, toasts internos, barra de status, arrastável
     • Tudo em pcall — NUNCA spam de erro no console
     • Executor real: sem libs externas, PC + mobile
     • Sem goto / sem continue (compatível com tudo)
    ═══════════════════════════════════════════════════════════════
]]

print("[Zyon] ── Zyon Hub v3 iniciando ──")

--═══════════════════════════════════════════════════════════════
-- 0. BOOTSTRAP / COMPAT
--═══════════════════════════════════════════════════════════════
local function safe(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then warn("[Zyon] " .. tostring(err)) end
    return ok, err
end

local function try(fn, ...)
    local ok, res = pcall(fn, ...)
    if ok then return res end
    return nil
end

local GENV = (type(getgenv) == "function") and getgenv() or {}

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local UserInputService  = game:GetService("UserInputService")
local TweenService      = game:GetService("TweenService")
local Workspace         = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui        = game:GetService("StarterGui")
local TeleportService   = game:GetService("TeleportService")
local VirtualInputMgr   = game:GetService("VirtualInputManager")

local LP    = Players.LocalPlayer
local Mouse = LP:GetMouse()

local NOTIF_TRIES = 0
local function notify(t, x)
    t = tostring(t or "Zyon Hub")
    x = tostring(x or "")
    safe(function()
        StarterGui:SetCore("SendNotification", { Title = t, Text = x, Duration = 4 })
    end)
    -- retry: SetCore falha nas primeiras frames do jogo
    task.spawn(function()
        for i = 1, 4 do
            task.wait(0.7)
            local ok = pcall(function()
                StarterGui:SetCore("SendNotification", { Title = t, Text = x, Duration = 4 })
            end)
            if ok then break end
        end
    end)
    warn("[Zyon] " .. t .. ": " .. x)
end

--═══════════════════════════════════════════════════════════════
-- 1. CONFIG
--═══════════════════════════════════════════════════════════════
local Config = {
    -- QUEST
    AutoQuest     = false,
    QuestTP       = true,
    AutoTurnIn    = true,
    AutoAccept    = true,

    -- FARM
    AutoFarm      = false,
    FarmMode      = "Nearest",
    FarmRange     = 60,
    QuestFarmOnly = true,
    AutoChest     = true,
    ChestRange    = 120,

    -- BOSS
    AutoMiniBoss  = false,
    BossOnly      = false,

    -- COMBAT
    KillAura      = false,
    AuraRange     = 25,
    AutoAttack    = true,
    AutoAllSkill  = true,
    SkipTransform = true,
    SkillGap      = 0.55,
    SkillSlot1    = 6,

    -- CODES
    AutoCodes     = false,

    -- TRAVEL
    InstantTP     = true,

    -- PLAYER
    Noclip        = false,
    Fly           = false,
    FlySpeed      = 60,
    WalkSpeed     = 16,
    JumpPower     = 50,
    AntiAFK       = true,
    NoCollide     = false,
    AutoRespawn   = false,

    -- VISUAL
    ESP           = false,
    ESPBoss       = true,
    ESPPlayers    = false,
    ESPChest      = true,
    ESPNames      = true,
    ESPHealth     = true,
    ESPDistance    = true,
    ESPTracers    = false,

    -- SAFETY
    SafetyOn      = true,
    TPCooldown    = 0.6,
    AttackMin     = 0.28,
    AttackMax     = 0.42,
    Jitter        = true,
    MaxSkillsBeat = 2,
}

--═══════════════════════════════════════════════════════════════
-- 2. SAFETY / HUMANIZAÇÃO
--═══════════════════════════════════════════════════════════════
local S = { lastTP = 0, lastAtk = 0, skillSlot = {}, skillsBeat = 0, beatAt = 0 }

local function humanGap(min, max)
    if not Config.Jitter or not Config.SafetyOn then return min end
    if max < min then max = min end
    return min + math.random() * (max - min)
end
local function wantTP()
    if not Config.SafetyOn then return true end
    return (tick() - S.lastTP) >= Config.TPCooldown
end
local function markTP() S.lastTP = tick() end
local function wantAtk()
    if not Config.SafetyOn then return true end
    return (tick() - S.lastAtk) >= humanGap(Config.AttackMin, Config.AttackMax)
end
local function markAtk() S.lastAtk = tick() end
local function skillBudgetOK()
    if not Config.SafetyOn then return true end
    if tick() - S.beatAt > 1 then S.beatAt = tick(); S.skillsBeat = 0 end
    if S.skillsBeat >= Config.MaxSkillsBeat then return false end
    S.skillsBeat = S.skillsBeat + 1
    return true
end

--═══════════════════════════════════════════════════════════════
-- 3. CHARACTER
--═══════════════════════════════════════════════════════════════
local function getChar() return LP.Character or LP.CharacterAdded:Wait() end
local function getHRP() local c = getChar(); return c and c:FindFirstChild("HumanoidRootPart") end
local function getHum() local c = getChar(); return c and c:FindFirstChildOfClass("Humanoid") end
local function isAlive(m)
    if not m or not m:IsA("Model") then return false end
    local h = m:FindFirstChildOfClass("Humanoid")
    return h ~= nil and h.Health > 0 and m:FindFirstChild("HumanoidRootPart") ~= nil
end
local function rootOf(m)
    if not m then return nil end
    return m:FindFirstChild("HumanoidRootPart") or m:FindFirstChildWhichIsA("BasePart")
end
local function dist(a, b)
    if not a or not b then return math.huge end
    return (a.Position - b.Position).Magnitude
end

--═══════════════════════════════════════════════════════════════
-- 4. INPUT (fallbacks de executor real)
--═══════════════════════════════════════════════════════════════
local function pressKey(keycode)
    if not keycode then return end
    if type(keypress) == "function" and type(keyrelease) == "function" then
        safe(function()
            keypress(keycode)
            task.wait(0.05)
            keyrelease(keycode)
        end)
        return
    end
    safe(function()
        VirtualInputMgr:SendKeyEvent(true, keycode, false, game)
        task.wait(0.05)
        VirtualInputMgr:SendKeyEvent(false, keycode, false, game)
    end)
end

local function clickMouse()
    if type(mouse1click) == "function" then
        safe(mouse1click)
        return
    end
    safe(function()
        VirtualInputMgr:SendMouseButtonEvent(0, 0, 0, true, game, 1)
        task.wait(0.04)
        VirtualInputMgr:SendMouseButtonEvent(0, 0, 0, false, game, 1)
    end)
end

local function clickPrompt(inst)
    if not inst then return false end
    local p = inst:FindFirstChildWhichIsA("ProximityPrompt", true)
    if p then
        local ok = safe(function()
            p:InputHoldBegin()
            task.wait(0.12)
            p:InputHoldEnd()
        end)
        if ok then return true end
    end
    local cd = inst:FindFirstChildWhichIsA("ClickDetector", true)
    if cd then
        return safe(function() cd:FireClick() end)
    end
    return false
end

-- clica um botão da UI do jogo por texto (equip best, upgrade, sell...)
local function clickUI(keywords, maxClicks)
    maxClicks = maxClicks or 1
    local clicked = 0
    safe(function()
        local pg = LP:FindFirstChild("PlayerGui")
        if not pg then return end
        for _, d in ipairs(pg:GetDescendants()) do
            if clicked >= maxClicks then break end
            if d:IsA("TextButton") or d:IsA("ImageButton") then
                local txt = ""
                safe(function() txt = (d.Text or "") end)
                local hay = string.lower(d.Name .. " " .. txt)
                for _, k in ipairs(keywords) do
                    if hay:find(k) then
                        safe(function() d.Activated:Fire() end)
                        safe(function()
                            local uip = d:FindFirstChildWhichIsA("UIStroke")
                            if uip then end
                        end)
                        clicked = clicked + 1
                        break
                    end
                end
            end
        end
    end)
    return clicked
end

-- preenche textbox de code e clica redeem
local function fillCodeBox(code)
    local done = false
    safe(function()
        local pg = LP:FindFirstChild("PlayerGui")
        if not pg then return end
        for _, d in ipairs(pg:GetDescendants()) do
            if d:IsA("TextBox") then
                local hay = string.lower(d.Name .. " " .. (d.PlaceholderText or ""))
                if hay:find("code") or hay:find("codigo") or hay:find("coupon") then
                    d.Text = code
                    task.wait(0.15)
                    -- acha o botão redeem perto
                    local parent = d.Parent
                    if parent then
                        for _, b in ipairs(parent:GetDescendants()) do
                            if b:IsA("TextButton") then
                                local bt = string.lower(b.Text or "")
                                if bt:find("redeem") or bt:find("resgat") or bt:find("confirm") or bt:find("trocar") then
                                    safe(function() b.Activated:Fire() end)
                                    done = true
                                    break
                                end
                            end
                        end
                    end
                    if not done then
                        safe(function()
                            if d.FocusLost then
                                d:CaptureFocus()
                            end
                        end)
                        pressKey(Enum.KeyCode.Return)
                        done = true
                    end
                    break
                end
            end
        end
    end)
    return done
end

--═══════════════════════════════════════════════════════════════
-- 5. TELEPORT
--═══════════════════════════════════════════════════════════════
local function teleportTo(pos, instant, force)
    local hrp = getHRP()
    if not hrp then return false end
    if not force and not wantTP() then return false end
    local target = CFrame.new(pos + Vector3.new(0, 3, 0))
    if instant and Config.InstantTP then
        hrp.CFrame = target
    else
        local tw = TweenService:Create(hrp, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { CFrame = target })
        tw:Play(); tw.Completed:Wait()
    end
    markTP()
    return true
end

--═══════════════════════════════════════════════════════════════
-- 6. REMOTES
--═══════════════════════════════════════════════════════════════
local REMOTE_CACHE = {}
local REMOTE_SETS = {
    attack = { "attack", "hit", "damage", "combat", "slash", "melee", "swing", "punch", "damageplayer" },
    skill  = { "skill", "ability", "cast", "spell", "use", "activate", "skillkey" },
    quest  = { "quest", "mission", "task", "accept", "complete", "turnin", "dialogue", "board" },
    loot   = { "pickup", "loot", "collect", "grab", "item", "drop", "chest" },
    code   = { "code", "redeem", "coupon", "promo" },
    travel = { "travel", "teleport", "beacon", "floor", "fasttravel" },
}
local function scanRemote(folder, kw)
    for _, v in ipairs(folder:GetChildren()) do
        if v:IsA("RemoteEvent") or v:IsA("RemoteFunction") then
            local n = string.lower(v.Name)
            for _, k in ipairs(kw) do
                if n:find(k) then return v end
            end
        end
    end
    return nil
end
local function getRemote(kind)
    if REMOTE_CACHE[kind] then return REMOTE_CACHE[kind] end
    local r = scanRemote(ReplicatedStorage, REMOTE_SETS[kind] or {})
        or scanRemote(Workspace, REMOTE_SETS[kind] or {})
    REMOTE_CACHE[kind] = r
    return r
end
local function fireRemote(kind, ...)
    local r = getRemote(kind)
    if not r then return false end
    return safe(function(...)
        if r:IsA("RemoteFunction") then r:InvokeServer(...)
        else r:FireServer(...) end
    end, ...)
end

--═══════════════════════════════════════════════════════════════
-- 7. SKILLS (todas MENOS transformações)
--═══════════════════════════════════════════════════════════════
local TRANSFORM_HINTS = {
    "transform", "transformation", "awaken", "awakening", "awake",
    "form", "mode", "state", "ultimate form", "final form",
    "bankai", "sage mode", "kcm", "sisui", "stand", "blessing",
    "sunshine form", "godspeed", "heavenly restriction", "demon back",
    "limitless", "spine implant", "arise",
}
local function isTransformSkill(name)
    local n = string.lower(tostring(name or ""))
    for _, h in ipairs(TRANSFORM_HINTS) do
        if n:find(h) then return true end
    end
    return false
end

local function detectSkills()
    local skills = {}
    safe(function()
        local pg = LP:FindFirstChild("PlayerGui")
        if not pg then return end
        for _, gui in ipairs(pg:GetDescendants()) do
            if gui:IsA("ImageButton") or gui:IsA("TextButton") then
                local txt = ""
                safe(function() txt = gui.Text or "" end)
                local n = gui.Name .. " " .. txt
                local slot = gui:GetAttribute("Slot") or gui:GetAttribute("SlotIndex")
                    or gui:GetAttribute("Key") or gui:GetAttribute("Hotbar")
                if slot then
                    if not isTransformSkill(n) then
                        table.insert(skills, { slot = tonumber(slot) or #skills + 1, name = n })
                    end
                end
            end
        end
    end)
    if #skills == 0 then
        for i = 1, 6 do table.insert(skills, { slot = i, name = "skill" .. i }) end
    end
    return skills
end

local SKILLS = detectSkills()

local function useSkill(slot)
    local code = nil
    safe(function() code = Enum.KeyCode[tostring(slot)] end)
    if code then pressKey(code) end
    fireRemote("skill", slot)
end

local function castAllSkills()
    if not Config.AutoAllSkill then return end
    if not skillBudgetOK() then return end
    for _, s in ipairs(SKILLS) do
        if not (Config.SkipTransform and isTransformSkill(s.name)) then
            local now = tick()
            local last = S.skillSlot[s.slot] or 0
            if (now - last) >= (Config.SkillGap + math.random() * 0.15) then
                S.skillSlot[s.slot] = now
                useSkill(s.slot)
                task.wait(0.05)
            end
        end
    end
end

--═══════════════════════════════════════════════════════════════
-- 8. ATAQUE / KILL AURA
--═══════════════════════════════════════════════════════════════
local function clickAttack(target)
    if not Config.AutoAttack then return end
    if not wantAtk() then return end
    if target and isAlive(target) then
        if fireRemote("attack", target) then markAtk(); return end
    end
    clickMouse()
    markAtk()
end

local function killAura()
    if not Config.KillAura then return end
    if not wantAtk() then return end
    local my = getHRP()
    if not my then return end
    local hit = false
    for _, m in ipairs(getAllMobs()) do
        local r = rootOf(m)
        if r and dist(my.Position, r.Position) <= Config.AuraRange then
            if fireRemote("attack", m) then hit = true end
        end
    end
    if not hit then clickMouse() end
    markAtk()
end

--═══════════════════════════════════════════════════════════════
-- 9. MOB / BOSS / BAÚ  (nomes REAIS da Ascendia Online)
--═══════════════════════════════════════════════════════════════
local BOSS_HINTS = {
    -- bosses de andar
    "lord of cinder", "bramwell", "moonfang", "vespera", "gloomweaver",
    "rimefang", "glacius", "raider captain", "cairn warden", "vaelrime",
    "ulgrim", "skaldris", "tusk", "crimson knight", "igris", "sin of pride",
    "escanor", "varkesh", "centaur", "sun sphinx", "dune worm",
    "minotaur", "anubis", "lazy", "mossback", "tyrant", "vorgath",
    "seaside butcher", "world boss", "secret boss",
    -- genéricos
    "boss", "mini", "raid", "elite", "king", "lord", "dragon", "titan", "guardian",
}
local MOB_HINTS = {
    "mob", "enemy", "monster", "hostile", "slime", "golem", "bandit", "wolf",
    "zombie", "guard", "raider", "beast", "cultist", "wraith", "scorpion",
    "spider", "skeleton", "orc", "troll", "goblin", "fiend", "phantom",
    "boar", "crab", "beetle", "snake", "lizard", "imp", "bat", "hyena",
    "vulture", "scarab", "snowbrute", "rimehulk", "sea monster", "leviathan",
    "worm", "centaur", "harpy", "gnoll", "bandit", "thief", "warrior",
    "archer", "shaman", "cultist", "sentinel", "knight",
}
local SAFE_NPC = {
    "quest", "mission", "merchant", "shop", "npc", "guide", "vendor", "elder",
    "board", "blacksmith", "forge", "shrine", "handler", "association",
}
local CHEST_HINTS = { "chest", "baú", "cofre", "loot box", "reward", "quest chest" }

local function hasHint(name, hints)
    local n = string.lower(tostring(name or ""))
    for _, h in ipairs(hints) do
        if n:find(h) then return true end
    end
    return false
end

local function isBoss(m)
    if hasHint(m.Name, BOSS_HINTS) then return true end
    local p = m.Parent
    if p and hasHint(p.Name, BOSS_HINTS) then return true end
    return m:GetAttribute("IsBoss") ~= nil or m:GetAttribute("Boss") ~= nil
end

local function isMob(m)
    if not m or not m:IsA("Model") then return false end
    if m == LP.Character then return false end
    if not isAlive(m) then return false end
    if hasHint(m.Name, SAFE_NPC) then return false end
    if hasHint(m.Name, BOSS_HINTS) then return true end
    if hasHint(m.Name, MOB_HINTS) then return true end
    if m:GetAttribute("Hostile") ~= nil or m:GetAttribute("IsEnemy") ~= nil then return true end
    local p = m.Parent
    if p and hasHint(p.Name, MOB_HINTS) then return true end
    local h = m:FindFirstChildOfClass("Humanoid")
    if h and not Players:GetPlayerFromCharacter(m) then return true end
    return false
end

local function scanMobs(parent, out, filter, depth)
    depth = depth or 0
    if depth > 6 then return end
    for _, v in ipairs(parent:GetChildren()) do
        if v:IsA("Model") then
            if isMob(v) and (not filter or filter(v)) then
                table.insert(out, v)
            else
                scanMobs(v, out, filter, depth + 1)
            end
        elseif v:IsA("Folder") then
            scanMobs(v, out, filter, depth + 1)
        end
    end
end

function getAllMobs() local o = {}; safe(scanMobs, Workspace, o, nil, 0); return o end
function getBosses()  local o = {}; safe(scanMobs, Workspace, o, isBoss, 0); return o end

local function getAllChests()
    local o = {}
    safe(function()
        for _, d in ipairs(Workspace:GetDescendants()) do
            if d:IsA("Model") or d:IsA("BasePart") then
                if hasHint(d.Name, CHEST_HINTS) then
                    table.insert(o, d)
                end
            end
        end
    end)
    return o
end

--═══════════════════════════════════════════════════════════════
-- 10. QUEST (lê a UI + acha quadro/NPC)
--═══════════════════════════════════════════════════════════════
local Quest = { active = false, target = "", need = 0, done = 0 }

local function readQuestUI()
    local found = nil
    safe(function()
        local pg = LP:FindFirstChild("PlayerGui")
        if not pg then return end
        for _, gui in ipairs(pg:GetDescendants()) do
            if gui:IsA("TextLabel") or gui:IsA("TextButton") then
                local t = ""
                safe(function() t = gui.Text or "" end)
                if t ~= "" and #t < 140 then
                    local lt = string.lower(t)
                    local isStatus = lt:find("hp") or lt:find("health") or lt:find("mana")
                        or lt:find("exp") or lt:find("stamina") or lt:find("shield")
                        or lt:find("marks") or lt:find("damage")
                    if not isStatus then
                        -- "Slime 2/5"  ou  "Slime: 2/5"  ou  "2/5 Slime"
                        local name, n, d = t:match("^(.-)[:%s]*(%d+)%s*/%s*(%d+)%s*$")
                        if name and #name > 1 and #name < 60
                            and not hasHint(name, { "quest", "level", "floor", "floor ", "menu" }) then
                            found = { target = name, done = tonumber(n), need = tonumber(d) }
                            break
                        end
                        local n2, d2, name2 = t:match("^(%d+)%s*/%s*(%d+)%s*[:%s]+(.+)$")
                        if n2 and name2 and #name2 > 1 and #name2 < 60 then
                            found = { target = name2, done = tonumber(n2), need = tonumber(d2) }
                            break
                        end
                        -- "Kill 5 Slimes" / "Defeat 3x Boar"
                        local cnt, nm = t:match("(%d+)%s*[xX]?%s*([%w%s'%-]+)")
                        if cnt and nm and #nm > 3 and #nm < 60 then
                            local clean = nm:gsub("%s+$", "")
                            if not hasHint(clean, { "level", "floor", "menu", "slot" }) then
                                found = { target = clean, done = 0, need = tonumber(cnt) }
                            end
                        end
                    end
                end
            end
        end
    end)
    return found
end

local function updateQuest()
    local ui = readQuestUI()
    if ui then
        Quest.active = true; Quest.target = ui.target
        Quest.done = ui.done; Quest.need = ui.need
    else
        Quest.active = false; Quest.target = ""; Quest.done = 0; Quest.need = 0
    end
end

local function findQuestMob()
    if not Quest.active or Quest.target == "" then return nil end
    local want = string.lower(Quest.target)
    local my = getHRP()
    if not my then return nil end
    local best, bestD = nil, math.huge
    for _, m in ipairs(getAllMobs()) do
        local n = string.lower(m.Name)
        if n:find(want) or (#want > 3 and want:find(n)) then
            local r = rootOf(m)
            if r then
                local d = dist(my.Position, r.Position)
                if d < bestD then best, bestD = m, d end
            end
        end
    end
    return best
end

local function findQuestNPC()
    local my = getHRP()
    if not my then return nil end
    local best, bestD = nil, math.huge
    safe(function()
        for _, v in ipairs(Workspace:GetDescendants()) do
            if v:IsA("Model") and v ~= LP.Character and isAlive(v) then
                if hasHint(v.Name, { "quest", "mission", "npc", "giver", "board", "association" }) then
                    local r = rootOf(v)
                    if r then
                        local d = dist(my.Position, r.Position)
                        if d < bestD then best, bestD = v, d end
                    end
                end
            end
        end
    end)
    return best
end

--═══════════════════════════════════════════════════════════════
-- 11. FARM (escolha de alvo)
--═══════════════════════════════════════════════════════════════
local function pickTarget()
    local my = getHRP()
    if not my then return nil end

    if Config.QuestFarmOnly or Config.AutoQuest then
        local qm = findQuestMob()
        if qm then return qm end
    end

    if Config.AutoMiniBoss then
        for _, b in ipairs(getBosses()) do
            local r = rootOf(b)
            if r and dist(my.Position, r.Position) <= Config.FarmRange * 2 then
                return b
            end
        end
    end

    local inR = {}
    for _, m in ipairs(getAllMobs()) do
        local ok = true
        if Config.BossOnly and not isBoss(m) then ok = false end
        if ok then
            local r = rootOf(m)
            if r and dist(my.Position, r.Position) <= Config.FarmRange then
                table.insert(inR, m)
            end
        end
    end
    if #inR == 0 then return nil end

    if Config.FarmMode == "Nearest" then
        table.sort(inR, function(a, b)
            local ra, rb = rootOf(a), rootOf(b)
            if not ra then return false end
            if not rb then return true end
            return dist(my.Position, ra.Position) < dist(my.Position, rb.Position)
        end)
        return inR[1]
    end
    local best, bv = nil, Config.FarmMode == "HighestHP" and -math.huge or math.huge
    for _, m in ipairs(inR) do
        local h = m:FindFirstChildOfClass("Humanoid")
        if h then
            if Config.FarmMode == "HighestHP" then
                if h.Health > bv then best, bv = m, h.Health end
            else
                if h.Health < bv then best, bv = m, h.Health end
            end
        end
    end
    return best or inR[1]
end

--═══════════════════════════════════════════════════════════════
-- 12. AUTO QUEST (ciclo completo)
--═══════════════════════════════════════════════════════════════
local function questMoveTo(pos)
    local hrp = getHRP()
    if not hrp then return false end
    if dist(hrp.Position, pos) > 8 then
        return teleportTo(pos, true, true)
    end
    return true
end

local function questTurnIn()
    if not Config.AutoTurnIn then return end
    local npc = findQuestNPC()
    if not npc then return end
    local nr = rootOf(npc)
    if not nr then return end
    if questMoveTo(nr.Position) then task.wait(0.4) end
    clickPrompt(npc)
    fireRemote("quest", "complete", npc)
    fireRemote("quest", "turnin", npc)
    fireRemote("quest", npc)
    -- fallback: clica botão de entregar na UI
    clickUI({ "entregar", "turn in", "turnin", "complete", "concluir" }, 1)
end

local function questAccept()
    if not Config.AutoAccept then return end
    -- 1) quadro de quests / NPC
    local npc = findQuestNPC()
    if npc then
        local nr = rootOf(npc)
        if nr then
            if questMoveTo(nr.Position) then task.wait(0.4) end
            clickPrompt(npc)
            fireRemote("quest", "accept", npc)
            fireRemote("quest", npc)
        end
    end
    -- 2) fallback: botões da UI (Accept / Aceitar / Take)
    clickUI({ "aceitar", "accept", "take quest", "pegar" }, 2)
end

local questTick = 0
local function autoQuestLoop(dt)
    if not Config.AutoQuest then return end
    questTick = questTick + dt
    if questTick < 1.5 then return end
    questTick = 0

    updateQuest()

    if not Quest.active then questAccept(); return end
    if Quest.need > 0 and Quest.done >= Quest.need then questTurnIn(); return end

    local qm = findQuestMob()
    if qm and Config.QuestTP then
        local r = rootOf(qm)
        if r then
            local hrp = getHRP()
            if hrp and dist(hrp.Position, r.Position) > 14 then
                teleportTo(r.Position, true, true)
                task.wait(0.1)
            end
        end
    end
end

--═══════════════════════════════════════════════════════════════
-- 13. BAÚS AUTOMÁTICOS
--═══════════════════════════════════════════════════════════════
local function autoChestLoop(dt)
    if not Config.AutoChest then return end
    local my = getHRP()
    if not my then return end
    for _, c in ipairs(getAllChests()) do
        local r = rootOf(c)
        if r and dist(my.Position, r.Position) <= Config.ChestRange then
            if dist(my.Position, r.Position) > 6 then
                teleportTo(r.Position, true, false)
                task.wait(0.25)
            end
            clickPrompt(c)
            fireRemote("loot", c)
        end
    end
end

--═══════════════════════════════════════════════════════════════
-- 14. CODES ATIVOS (dez/2026)
--═══════════════════════════════════════════════════════════════
local CODES = {
    "KANESRIGHTABTDATDOE", "ANUBISFIX", "SubscribeToiaMiLb", "SmallDelay",
    "LOVEUGUYS", "FORTHECOM", "LOVEYAGUYS", "TUSKDUNGEON", "ANUBIS",
    "FLOOR3NEW", "AURAFIXMONDAY", "500CCU", "Sunshine", "400CCU",
    "Wrath", "WhoDecidedThat", "FADE", "GOATEDCOMMUNITY",
}

local redeemed = {}

local function redeemCode(code)
    if redeemed[code] then return "ja" end
    local ok1 = fillCodeBox(code)
    local ok2 = fireRemote("code", code)
    local ok3 = false
    -- fallback: chat
    safe(function()
        if LP.Chat then LP:Chat(code) end
    end)
    if ok1 or ok2 then ok3 = true end
    redeemed[code] = ok3
    return ok3 and "ok" or "falhou"
end

local function redeemAllCodes()
    local n = 0
    for _, c in ipairs(CODES) do
        if not redeemed[c] then
            local r = redeemCode(c)
            if r == "ok" then n = n + 1 end
            task.wait(1.2) -- respeita "Too many tries"
        end
    end
    return n
end

--═══════════════════════════════════════════════════════════════
-- 15. TRAVEL (andares, beacons, waypoints)
--═══════════════════════════════════════════════════════════════
local FLOOR_PLACES = {
    ["Floor 3"] = 73099464682298,
    ["F3"] = 73099464682298,
}

local function detectWaypoints()
    local wps = {}
    safe(function()
        for _, v in ipairs(Workspace:GetDescendants()) do
            if v:IsA("BasePart") then
                local n = string.lower(v.Name)
                if n:find("spawn") or n:find("town") or n:find("village")
                    or n:find("hub") or n:find("lobby") or n:find("floor")
                    or n:find("dungeon") or n:find("arena") or n:find("camp")
                    or n:find("portal") or n:find("shrine") or n:find("safe")
                    or n:find("beacon") or n:find("checkpoint") or n:find("gate") then
                    table.insert(wps, { name = v.Name, pos = v.Position })
                end
            elseif v:IsA("Model") then
                local n = string.lower(v.Name)
                if n:find("spawn") or n:find("town") or n:find("portal") or n:find("beacon") then
                    local r = rootOf(v)
                    if r then table.insert(wps, { name = v.Name, pos = r.Position }) end
                end
            end
        end
    end)
    local seen, out = {}, {}
    for _, w in ipairs(wps) do
        if not seen[w.name] then seen[w.name] = true; table.insert(out, w) end
    end
    return out
end

local WAYPOINTS = detectWaypoints()

local function travelToFloor(name)
    local pid = FLOOR_PLACES[name]
    if pid then
        local ok = safe(function()
            TeleportService:Teleport(pid, LP)
        end)
        if ok then return true end
    end
    -- fallback: clica na UI de Travel
    local n = clickUI({ string.lower(name) }, 1)
    return n > 0
end

local function travelToBeacon(name)
    local n = clickUI({ string.lower(name), "beacon" }, 2)
    if n > 0 then return true end
    fireRemote("travel", "beacon", name)
    return false
end

--═══════════════════════════════════════════════════════════════
-- 16. AUTO ACTIONS (equip best / upgrade / sell / learn / shrine)
--═══════════════════════════════════════════════════════════════
local function autoAction(kind)
    if kind == "equip" then
        return clickUI({ "equip best", "equipbest", "melhor equip" }, 1)
    elseif kind == "upgrade" then
        return clickUI({ "upgrade", "melhorar", "upgrade weapon" }, 1)
    elseif kind == "sell" then
        return clickUI({ "sell", "vender" }, 2)
    elseif kind == "learn" then
        return clickUI({ "learn", "aprender" }, 2)
    elseif kind == "shrine" then
        return clickUI({ "shrine", "sanctuary" }, 1)
    elseif kind == "open" then
        return clickUI({ "open", "abrir" }, 2)
    end
    return 0
end

--═══════════════════════════════════════════════════════════════
-- 17. ESP (nome, HP, distância, tracers)
--═══════════════════════════════════════════════════════════════
local espCache = {}
local function clearESP()
    for _, e in ipairs(espCache) do safe(function() e:Destroy() end) end
    espCache = {}
end

local function addESP(model, color, label, isPlayer)
    if not model then return end
    safe(function()
        local hl = Instance.new("Highlight")
        hl.FillColor = color; hl.OutlineColor = Color3.new(1, 1, 1)
        hl.FillTransparency = 0.65; hl.OutlineTransparency = 0
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Parent = model
        table.insert(espCache, hl)

        local head = model:FindFirstChild("Head") or rootOf(model)
        if not head then return end

        local bb = Instance.new("BillboardGui")
        bb.Size = UDim2.new(0, 190, 0, 46)
        bb.StudsOffset = Vector3.new(0, 3.4, 0)
        bb.AlwaysOnTop = true
        bb.Parent = head
        table.insert(espCache, bb)

        local tl = Instance.new("TextLabel")
        tl.Size = UDim2.new(1, 0, 0, 20)
        tl.BackgroundTransparency = 1
        tl.Font = Enum.Font.GothamBold
        tl.TextSize = 14
        tl.TextColor3 = color
        tl.TextStrokeTransparency = 0
        tl.Text = label
        tl.Parent = bb
        if not Config.ESPNames then tl.Visible = false end

        -- barra de HP
        if Config.ESPHealth then
            local h = model:FindFirstChildOfClass("Humanoid")
            local barBg = Instance.new("Frame")
            barBg.Size = UDim2.new(0.8, 0, 0, 6)
            barBg.Position = UDim2.new(0.1, 0, 0, 22)
            barBg.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
            barBg.BorderSizePixel = 0
            barBg.Parent = bb
            table.insert(espCache, barBg)
            local fill = Instance.new("Frame")
            fill.Size = UDim2.new(h and (h.Health / math.max(1, h.MaxHealth)) or 1, 0, 1, 0)
            fill.BackgroundColor3 = Color3.fromRGB(80, 220, 120)
            fill.BorderSizePixel = 0
            fill.Parent = barBg
            table.insert(espCache, fill)
        end

        -- distância
        if Config.ESPDistance then
            local my = getHRP()
            if my then
                local r = rootOf(model)
                if r then
                    tl.Text = label .. "  [" .. math.floor(dist(my.Position, r.Position)) .. "m]"
                end
            end
        end
    end)
end

local function addTracer(model, color)
    if not Config.ESPTracers then return end
    safe(function()
        if type(Drawing) ~= "table" or type(Drawing.new) ~= "function" then return end
        local r = rootOf(model)
        local my = getHRP()
        if not r or not my then return end
        local line = Drawing.new("Line")
        line.Color = color
        line.Thickness = 1.5
        line.Transparency = 0.6
        line.Visible = true
        local mid = Vector2.new(workspace.CurrentCamera.ViewportSize.X / 2, workspace.CurrentCamera.ViewportSize.Y)
        local pos, vis = workspace.CurrentCamera:WorldToViewportPoint(r.Position)
        line.From = mid
        line.To = Vector2.new(pos.X, pos.Y)
        line.Visible = vis
        table.insert(espCache, line)
    end)
end

local function refreshESP()
    clearESP()
    if not (Config.ESP or Config.ESPBoss or Config.ESPPlayers or Config.ESPChest) then return end
    for _, m in ipairs(getAllMobs()) do
        if Config.ESPBoss and isBoss(m) then
            addESP(m, Color3.fromRGB(255, 70, 70), "\240\159\145\145 " .. m.Name, false)
            addTracer(m, Color3.fromRGB(255, 70, 70))
        elseif Config.ESP then
            addESP(m, Color3.fromRGB(255, 220, 60), m.Name, false)
            addTracer(m, Color3.fromRGB(255, 220, 60))
        end
    end
    if Config.ESPPlayers then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and p.Character and isAlive(p.Character) then
                addESP(p.Character, Color3.fromRGB(80, 160, 255), p.Name, true)
                addTracer(p.Character, Color3.fromRGB(80, 160, 255))
            end
        end
    end
    if Config.ESPChest then
        for _, c in ipairs(getAllChests()) do
            addESP(c, Color3.fromRGB(120, 255, 160), "\240\159\147\166 " .. c.Name, false)
        end
    end
end

--═══════════════════════════════════════════════════════════════
-- 18. MOVIMENTO (noclip, fly, speed, anti-AFK, colisão)
--═══════════════════════════════════════════════════════════════
local noclipConn
local function setNoclip(on)
    if noclipConn then noclipConn:Disconnect(); noclipConn = nil end
    if not on then return end
    noclipConn = RunService.Stepped:Connect(function()
        local c = LP.Character
        if not c then return end
        for _, p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
        end
    end)
end

local collideConn
local function setNoCollide(on)
    if collideConn then collideConn:Disconnect(); collideConn = nil end
    if not on then return end
    collideConn = RunService.Stepped:Connect(function()
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and p.Character then
                for _, part in ipairs(p.Character:GetDescendants()) do
                    if part:IsA("BasePart") then part.CanCollide = false end
                end
            end
        end
    end)
end

local flyBV, flyBG
local function setFly(on)
    if on then
        local hrp = getHRP()
        if not hrp then Config.Fly = false; return end
        safe(function()
            flyBV = Instance.new("BodyVelocity")
            flyBV.MaxForce = Vector3.new(1e5, 1e5, 1e5)
            flyBV.Velocity = Vector3.zero
            flyBV.Parent = hrp
            flyBG = Instance.new("BodyGyro")
            flyBG.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
            flyBG.P = 9e4
            flyBG.Parent = hrp
        end)
    else
        safe(function() if flyBV then flyBV:Destroy() end end)
        safe(function() if flyBG then flyBG:Destroy() end end)
        flyBV, flyBG = nil, nil
    end
end

local function flyTick(dt)
    if not Config.Fly or not flyBV then return end
    local cam = Workspace.CurrentCamera
    if not cam then return end
    local dir = Vector3.zero
    if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir = dir + cam.CFrame.LookVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir = dir - cam.CFrame.LookVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir = dir - cam.CFrame.RightVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir = dir + cam.CFrame.RightVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir = dir + Vector3.new(0, 1, 0) end
    if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then dir = dir - Vector3.new(0, 1, 0) end
    if dir.Magnitude > 0 then
        flyBV.Velocity = dir.Unit * Config.FlySpeed
    else
        flyBV.Velocity = Vector3.zero
    end
end

local afkConn
local function setAntiAFK(on)
    if afkConn then afkConn:Disconnect(); afkConn = nil end
    if not on then return end
    local vu = game:GetService("VirtualUser")
    afkConn = LP.Idled:Connect(function()
        safe(function()
            vu:CaptureController()
            vu:ClickButton2(Vector2.new(0, 0))
        end)
    end)
end

local function applyStats()
    local h = getHum()
    if not h then return end
    h.WalkSpeed = Config.WalkSpeed
    h.JumpPower = Config.JumpPower
    h.UseJumpPower = true
end

local respawnTick = 0
local function autoRespawnLoop(dt)
    if not Config.AutoRespawn then return end
    respawnTick = respawnTick + dt
    if respawnTick < 3 then return end
    respawnTick = 0
    local h = getHum()
    if h and h.Health <= 0 then
        -- tenta cristal de revive
        fireRemote("item", "Revive Crystal")
        fireRemote("item", "Cristal de Revive")
        clickUI({ "revive", "respawn", "reviver" }, 1)
        safe(function() h.Health = h.MaxHealth end)
    end
end

--═══════════════════════════════════════════════════════════════
-- 19. DIAGNÓSTICO
--═══════════════════════════════════════════════════════════════
local function buildDiagnosis()
    local L = {}
    table.insert(L, "ZYON HUB v3 — DIAGNÓSTICO")
    table.insert(L, string.rep("─", 40))
    local execName = "desconhecido"
    if type(identifyexecutor) == "function" then
        local ok, a, b = pcall(identifyexecutor)
        if ok then execName = tostring(a or "") .. (b and (" " .. tostring(b)) or "") end
    end
    table.insert(L, "Executor: " .. execName)
    local ra, rs, rq, rc = getRemote("attack"), getRemote("skill"), getRemote("quest"), getRemote("code")
    table.insert(L, "Atk remote: " .. (ra and ra.Name or "NÃO achou"))
    table.insert(L, "Skill remote: " .. (rs and rs.Name or "NÃO achou"))
    table.insert(L, "Quest remote: " .. (rq and rq.Name or "NÃO achou"))
    table.insert(L, "Code remote: " .. (rc and rc.Name or "NÃO achou"))
    table.insert(L, "Mobs no mapa: " .. #getAllMobs())
    table.insert(L, "Bosses: " .. #getBosses())
    table.insert(L, "Baús: " .. #getAllChests())
    table.insert(L, "Skills: " .. #SKILLS .. " (" .. (Config.SkipTransform and "sem transformação" or "com tudo") .. ")")
    updateQuest()
    table.insert(L, "Quest UI: " .. (Quest.active and (Quest.target .. " " .. Quest.done .. "/" .. Quest.need) or "não leu"))
    table.insert(L, "NPC quest: " .. (findQuestNPC() and "achou" or "não achou"))
    table.insert(L, "Waypoints: " .. #WAYPOINTS)
    table.insert(L, "keypress: " .. (type(keypress) == "function" and "sim" or "não (usa VIM)"))
    table.insert(L, "mouse1click: " .. (type(mouse1click) == "function" and "sim" or "não (usa VIM)"))
    table.insert(L, "Drawing: " .. (type(Drawing) == "table" and "sim" or "não"))
    table.insert(L, string.rep("─", 40))
    table.insert(L, "Guarde este print para suporte.")
    return table.concat(L, "\n")
end

--═══════════════════════════════════════════════════════════════
-- 20. GUI v3 (sidebar + gradiente + toggles iOS + toasts)
--═══════════════════════════════════════════════════════════════
local COLORS = {
    bg       = Color3.fromRGB(14, 14, 20),
    panel    = Color3.fromRGB(22, 22, 30),
    card     = Color3.fromRGB(28, 28, 38),
    accent   = Color3.fromRGB(124, 92, 255),
    accent2  = Color3.fromRGB(60, 200, 255),
    green    = Color3.fromRGB(56, 200, 120),
    red      = Color3.fromRGB(235, 80, 80),
    text     = Color3.fromRGB(235, 235, 240),
    sub      = Color3.fromRGB(150, 150, 165),
    line     = Color3.fromRGB(45, 45, 60),
}

local function tween(inst, props, time, style)
    local tw = TweenService:Create(inst, TweenInfo.new(time or 0.18, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
    tw:Play()
    return tw
end

local StatusLabels = {}   -- preenchidos na criação da GUI
local ToastContainer
local MAIN_FRAME

local function toast(msg, color)
    if not ToastContainer then
        notify("Zyon", msg)
        return
    end
    safe(function()
        local t = Instance.new("Frame")
        t.Size = UDim2.new(0, 280, 0, 40)
        t.Position = UDim2.new(1, 10, 0, 0)
        t.BackgroundColor3 = color or COLORS.accent
        t.BorderSizePixel = 0
        t.Parent = ToastContainer
        Instance.new("UICorner", t).CornerRadius = UDim.new(0, 8)
        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.new(1, 1, 1); stroke.Transparency = 0.85; stroke.Parent = t
        local l = Instance.new("TextLabel")
        l.Size = UDim2.new(1, -20, 1, 0)
        l.Position = UDim2.new(0, 12, 0, 0)
        l.BackgroundTransparency = 1
        l.Font = Enum.Font.GothamSemibold
        l.TextSize = 13
        l.TextColor3 = Color3.new(1, 1, 1)
        l.TextXAlignment = Enum.TextXAlignment.Left
        l.TextWrapped = true
        l.Text = msg
        l.Parent = t
        -- slide in
        tween(t, { Position = UDim2.new(1, -300, 0, 0) }, 0.25, Enum.EasingStyle.Back)
        task.delay(3.2, function()
            tween(t, { Position = UDim2.new(1, 10, 0, 0), BackgroundTransparency = 1 }, 0.3)
            task.wait(0.35)
            t:Destroy()
        end)
    end)
end

local function createWindow()
    -- limpa anterior
    if GENV.ZyonHubV3 then safe(function() GENV.ZyonHubV3:Destroy() end) end
    safe(function()
        local old = LP:FindFirstChild("PlayerGui"):FindFirstChild("ZyonHubV3")
        if old then old:Destroy() end
    end)

    local gui = Instance.new("ScreenGui")
    gui.Name = "ZyonHubV3"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    local ok = pcall(function() gui.Parent = game:GetService("CoreGui") end)
    if not ok or not gui.Parent then
        gui.Parent = LP:WaitForChild("PlayerGui")
    end

    -- container de toasts (canto superior direito da tela)
    ToastContainer = Instance.new("Frame")
    ToastContainer.Size = UDim2.new(0, 300, 0, 400)
    ToastContainer.Position = UDim2.new(1, -310, 0, 70)
    ToastContainer.BackgroundTransparency = 1
    ToastContainer.Parent = gui
    local tcLay = Instance.new("UIListLayout")
    tcLay.Padding = UDim.new(0, 8)
    tcLay.SortOrder = Enum.SortOrder.LayoutOrder
    tcLay.Parent = ToastContainer

    -- janela principal
    local main = Instance.new("Frame")
    main.Name = "Main"
    main.Size = UDim2.new(0, 680, 0, 460)
    main.Position = UDim2.new(0.5, -340, 0.5, -230)
    main.BackgroundColor3 = COLORS.bg
    main.BorderSizePixel = 0
    main.ClipsDescendants = true
    main.Parent = gui
    MAIN_FRAME = main
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 14)
    local mStroke = Instance.new("UIStroke")
    mStroke.Color = COLORS.accent; mStroke.Thickness = 1.5; mStroke.Transparency = 0.35; mStroke.Parent = main

    -- HEADER com gradiente
    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 54)
    header.BackgroundColor3 = COLORS.accent
    header.BorderSizePixel = 0
    header.Parent = main
    Instance.new("UICorner", header).CornerRadius = UDim.new(0, 14)
    -- cobre o rodapé do canto inferior do header
    local headerFix = Instance.new("Frame")
    headerFix.Size = UDim2.new(1, 0, 0, 16)
    headerFix.Position = UDim2.new(0, 0, 1, -16)
    headerFix.BackgroundColor3 = COLORS.accent
    headerFix.BorderSizePixel = 0
    headerFix.Parent = header
    local grad = Instance.new("UIGradient")
    grad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(124, 92, 255)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 200, 255)),
    })
    grad.Rotation = 0
    grad.Parent = header

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -140, 1, 0)
    title.Position = UDim2.new(0, 18, 0, 0)
    title.BackgroundTransparency = 1
    title.Font = Enum.Font.GothamBlack
    title.TextSize = 19
    title.TextColor3 = Color3.new(1, 1, 1)
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Text = "\226\154\166 ZYON HUB  ·  ASCENDIA ONLINE"
    title.Parent = header

    local ver = Instance.new("TextLabel")
    ver.Size = UDim2.new(0, 60, 0, 16)
    ver.Position = UDim2.new(0, 19, 0, 34)
    ver.BackgroundTransparency = 1
    ver.Font = Enum.Font.Gotham
    ver.TextSize = 11
    ver.TextColor3 = Color3.new(1, 1, 1)
    ver.TextTransparency = 0.3
    ver.TextXAlignment = Enum.TextXAlignment.Left
    ver.Text = "v3.0"
    ver.Parent = header

    -- botões do header
    local function hbtn(text, color, xoff, cb)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0, 30, 0, 30)
        b.Position = UDim2.new(1, xoff, 0.5, -15)
        b.BackgroundColor3 = color
        b.Text = text
        b.TextColor3 = Color3.new(1, 1, 1)
        b.Font = Enum.Font.GothamBold
        b.TextSize = 14
        b.Parent = header
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
        b.MouseButton1Click:Connect(cb)
        b.MouseEnter:Connect(function() tween(b, { BackgroundTransparency = 0.2 }, 0.1) end)
        b.MouseLeave:Connect(function() tween(b, { BackgroundTransparency = 0 }, 0.1) end)
        return b
    end
    hbtn("\226\148\128", Color3.fromRGB(70, 70, 90), -80, function()
        tween(main, { Size = UDim2.new(0, 680, 0, 54) }, 0.2)
        task.delay(0.25, function()
            main.Visible = false
            main.Size = UDim2.new(0, 680, 0, 460)
        end)
    end)
    hbtn("X", COLORS.red, -42, function() main.Visible = false end)

    -- SIDEBAR
    local sidebar = Instance.new("Frame")
    sidebar.Size = UDim2.new(0, 148, 1, -54)
    sidebar.Position = UDim2.new(0, 0, 0, 54)
    sidebar.BackgroundColor3 = COLORS.panel
    sidebar.BorderSizePixel = 0
    sidebar.Parent = main
    local sbLay = Instance.new("UIListLayout")
    sbLay.Padding = UDim.new(0, 4)
    sbLay.SortOrder = Enum.SortOrder.LayoutOrder
    sbLay.Parent = sidebar
    local sbPad = Instance.new("UIPadding")
    sbPad.PaddingTop = UDim.new(0, 10)
    sbPad.PaddingLeft = UDim.new(0, 8)
    sbPad.PaddingRight = UDim.new(0, 8)
    sbPad.Parent = sidebar

    -- ÁREA DE PÁGINAS
    local pagesHolder = Instance.new("Frame")
    pagesHolder.Size = UDim2.new(1, -148, 1, -54)
    pagesHolder.Position = UDim2.new(0, 148, 0, 54)
    pagesHolder.BackgroundColor3 = COLORS.bg
    pagesHolder.BorderSizePixel = 0
    pagesHolder.Parent = main

    local TABS = {
        { id = "home",   icon = "\240\159\143\160", label = "Início" },
        { id = "quest",  icon = "\226\154\148",     label = "Quest" },
        { id = "farm",   icon = "\240\159\155\161", label = "Farm" },
        { id = "combat", icon = "\240\159\148\165", label = "Combat" },
        { id = "codes",  icon = "\240\159\142\129", label = "Codes" },
        { id = "travel", icon = "\240\159\140\141", label = "Travel" },
        { id = "player", icon = "\240\159\145\164", label = "Player" },
        { id = "visual", icon = "\240\159\145\129", label = "Visual" },
        { id = "safety", icon = "\240\159\154\161", label = "Safety" },
        { id = "debug",  icon = "\240\159\148\142", label = "Debug" },
    }
    local pages = {}
    local tabBtns = {}
    local currentTab = 1

    for i, tab in ipairs(TABS) do
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, 0, 0, 34)
        b.BackgroundColor3 = (i == 1) and COLORS.accent or Color3.fromRGB(0, 0, 0)
        b.BackgroundTransparency = (i == 1) and 0 or 1
        b.Text = tab.icon .. "  " .. tab.label
        b.TextColor3 = (i == 1) and Color3.new(1, 1, 1) or COLORS.sub
        b.Font = Enum.Font.GothamSemibold
        b.TextSize = 13
        b.TextXAlignment = Enum.TextXAlignment.Left
        b.LayoutOrder = i
        b.Parent = sidebar
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
        local ind = Instance.new("Frame")   -- barra indicadora
        ind.Size = UDim2.new(0, 3, 0, 16)
        ind.Position = UDim2.new(0, 0, 0.5, -8)
        ind.BackgroundColor3 = COLORS.accent2
        ind.BorderSizePixel = 0
        ind.Visible = (i == 1)
        ind.Parent = b
        Instance.new("UICorner", ind).CornerRadius = UDim.new(1, 0)
        tabBtns[i] = { btn = b, ind = ind, tab = tab }

        -- página
        local page = Instance.new("ScrollingFrame")
        page.Size = UDim2.new(1, -20, 1, -20)
        page.Position = UDim2.new(0, 10, 0, 10)
        page.BackgroundTransparency = 1
        page.BorderSizePixel = 0
        page.ScrollBarThickness = 4
        page.ScrollBarImageColor3 = COLORS.accent
        page.AutomaticCanvasSize = Enum.AutomaticSize.Y
        page.CanvasSize = UDim2.new(0, 0, 0, 0)
        page.Visible = (i == 1)
        page.Parent = pagesHolder
        local pl = Instance.new("UIListLayout")
        pl.Padding = UDim.new(0, 8)
        pl.SortOrder = Enum.SortOrder.LayoutOrder
        pl.Parent = page
        pages[i] = page

        b.MouseButton1Click:Connect(function()
            if currentTab == i then return end
            -- animação: sai a atual, entra a nova
            local old = pages[currentTab]
            tween(old, { Position = UDim2.new(0, -14, 0, 10) }, 0.12)
            task.delay(0.12, function()
                old.Visible = false
                old.Position = UDim2.new(0, 10, 0, 10)
            end)
            currentTab = i
            page.Visible = true
            page.Position = UDim2.new(0, 26, 0, 10)
            tween(page, { Position = UDim2.new(0, 10, 0, 10) }, 0.16, Enum.EasingStyle.Back)
            for j, tb in ipairs(tabBtns) do
                if j == i then
                    tween(tb.btn, { BackgroundTransparency = 0, BackgroundColor3 = COLORS.accent }, 0.15)
                    tb.btn.TextColor3 = Color3.new(1, 1, 1)
                    tb.ind.Visible = true
                else
                    tween(tb.btn, { BackgroundTransparency = 1 }, 0.15)
                    tb.btn.TextColor3 = COLORS.sub
                    tb.ind.Visible = false
                end
            end
        end)
        b.MouseEnter:Connect(function()
            if currentTab ~= i then
                tween(b, { BackgroundTransparency = 0.75, BackgroundColor3 = COLORS.card }, 0.12)
                b.TextColor3 = COLORS.text
            end
        end)
        b.MouseLeave:Connect(function()
            if currentTab ~= i then
                tween(b, { BackgroundTransparency = 1 }, 0.12)
                b.TextColor3 = COLORS.sub
            end
        end)
    end

    -- ── helpers de construção ──
    local function sectionTitle(parent, text, order)
        local l = Instance.new("TextLabel")
        l.Size = UDim2.new(1, 0, 0, 22)
        l.BackgroundTransparency = 1
        l.Font = Enum.Font.GothamBold
        l.TextSize = 13
        l.TextColor3 = COLORS.accent2
        l.TextXAlignment = Enum.TextXAlignment.Left
        l.Text = string.upper(text)
        l.LayoutOrder = order
        l.Parent = parent
        return l
    end

    local function mkToggle(parent, label, key, order, onChange)
        local f = Instance.new("Frame")
        f.Size = UDim2.new(1, 0, 0, 40)
        f.BackgroundColor3 = COLORS.card
        f.BorderSizePixel = 0
        f.LayoutOrder = order
        f.Parent = parent
        Instance.new("UICorner", f).CornerRadius = UDim.new(0, 10)
        local l = Instance.new("TextLabel")
        l.Size = UDim2.new(1, -70, 1, 0)
        l.Position = UDim2.new(0, 14, 0, 0)
        l.BackgroundTransparency = 1
        l.Font = Enum.Font.Gotham
        l.TextSize = 13
        l.TextColor3 = COLORS.text
        l.TextXAlignment = Enum.TextXAlignment.Left
        l.Text = label
        l.Parent = f
        -- switch iOS
        local sw = Instance.new("TextButton")
        sw.Size = UDim2.new(0, 44, 0, 24)
        sw.Position = UDim2.new(1, -58, 0.5, -12)
        sw.Text = ""
        sw.AutoButtonColor = false
        sw.Parent = f
        Instance.new("UICorner", sw).CornerRadius = UDim.new(1, 0)
        local knob = Instance.new("Frame")
        knob.Size = UDim2.new(0, 18, 0, 18)
        knob.BackgroundColor3 = Color3.new(1, 1, 1)
        knob.BorderSizePixel = 0
        knob.Parent = sw
        Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
        local function paint(anim)
            local on = Config[key]
            local target = on and COLORS.green or Color3.fromRGB(70, 70, 85)
            if anim then tween(sw, { BackgroundColor3 = target }, 0.18)
            else sw.BackgroundColor3 = target end
            local kx = on and 24 or 4
            if anim then tween(knob, { Position = UDim2.new(0, kx, 0, 3) }, 0.18, Enum.EasingStyle.Back)
            else knob.Position = UDim2.new(0, kx, 0, 3) end
        end
        paint(false)
        sw.MouseButton1Click:Connect(function()
            Config[key] = not Config[key]
            paint(true)
            if onChange then onChange(Config[key]) end
        end)
        return f
    end

    local function mkSlider(parent, label, key, min, max, order, floatVal, onChange)
        local f = Instance.new("Frame")
        f.Size = UDim2.new(1, 0, 0, 52)
        f.BackgroundColor3 = COLORS.card
        f.BorderSizePixel = 0
        f.LayoutOrder = order
        f.Parent = parent
        Instance.new("UICorner", f).CornerRadius = UDim.new(0, 10)
        local l = Instance.new("TextLabel")
        l.Size = UDim2.new(1, -80, 0, 20)
        l.Position = UDim2.new(0, 14, 0, 6)
        l.BackgroundTransparency = 1
        l.Font = Enum.Font.Gotham
        l.TextSize = 12
        l.TextColor3 = COLORS.text
        l.TextXAlignment = Enum.TextXAlignment.Left
        l.Text = label
        l.Parent = f
        local val = Instance.new("TextLabel")
        val.Size = UDim2.new(0, 60, 0, 20)
        val.Position = UDim2.new(1, -74, 0, 6)
        val.BackgroundTransparency = 1
        val.Font = Enum.Font.GothamBold
        val.TextSize = 13
        val.TextColor3 = COLORS.accent2
        val.Text = tostring(Config[key])
        val.Parent = f
        local track = Instance.new("Frame")
        track.Size = UDim2.new(1, -28, 0, 8)
        track.Position = UDim2.new(0, 14, 0, 34)
        track.BackgroundColor3 = Color3.fromRGB(50, 50, 65)
        track.BorderSizePixel = 0
        track.Parent = f
        Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)
        local rel0 = math.clamp((Config[key] - min) / (max - min), 0, 1)
        local fill = Instance.new("Frame")
        fill.Size = UDim2.new(rel0, 0, 1, 0)
        fill.BackgroundColor3 = COLORS.accent
        fill.BorderSizePixel = 0
        fill.Parent = track
        Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
        local knob = Instance.new("Frame")
        knob.Size = UDim2.new(0, 16, 0, 16)
        knob.Position = UDim2.new(rel0, -8, 0.5, -8)
        knob.BackgroundColor3 = Color3.new(1, 1, 1)
        knob.BorderSizePixel = 0
        knob.Parent = track
        Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
        local dragging = false
        local function upd(x)
            local rel = math.clamp((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
            local raw = min + rel * (max - min)
            local v
            if floatVal then v = math.floor(raw * 100 + 0.5) / 100
            else v = math.floor(raw + 0.5) end
            Config[key] = v
            fill.Size = UDim2.new(rel, 0, 1, 0)
            knob.Position = UDim2.new(rel, -8, 0.5, -8)
            val.Text = tostring(v)
            if onChange then onChange(v) end
        end
        track.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                upd(i.Position.X)
            end
        end)
        UserInputService.InputEnded:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                dragging = false
            end
        end)
        UserInputService.InputChanged:Connect(function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
                upd(i.Position.X)
            end
        end)
        return f
    end

    local function mkButton(parent, label, cb, order, color)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, 0, 0, 38)
        b.BackgroundColor3 = color or COLORS.accent
        b.Text = label
        b.TextColor3 = Color3.new(1, 1, 1)
        b.Font = Enum.Font.GothamSemibold
        b.TextSize = 13
        b.LayoutOrder = order
        b.Parent = parent
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 10)
        b.MouseEnter:Connect(function() tween(b, { BackgroundColor3 = (color or COLORS.accent):Lerp(Color3.new(1, 1, 1), 0.15) }, 0.12) end)
        b.MouseLeave:Connect(function() tween(b, { BackgroundColor3 = color or COLORS.accent }, 0.12) end)
        b.MouseButton1Click:Connect(function()
            local ok, err = pcall(cb)
            if not ok then toast("Erro: " .. tostring(err), COLORS.red) end
        end)
        return b
    end

    local function mkInfo(parent, text, order, color)
        local l = Instance.new("TextLabel")
        l.Size = UDim2.new(1, 0, 0, 0)
        l.AutomaticSize = Enum.AutomaticSize.Y
        l.BackgroundColor3 = COLORS.card
        l.BackgroundTransparency = 0.4
        l.Font = Enum.Font.Gotham
        l.TextSize = 12
        l.TextColor3 = color or COLORS.sub
        l.TextWrapped = true
        l.TextXAlignment = Enum.TextXAlignment.Left
        l.Text = text
        l.LayoutOrder = order
        l.Parent = parent
        Instance.new("UICorner", l).CornerRadius = UDim.new(0, 8)
        local pad = Instance.new("UIPadding")
        pad.PaddingTop = UDim.new(0, 8); pad.PaddingBottom = UDim.new(0, 8)
        pad.PaddingLeft = UDim.new(0, 10); pad.PaddingRight = UDim.new(0, 10)
        pad.Parent = l
        return l
    end

    -- ══════ PÁGINA: INÍCIO ══════
    local p1 = pages[1]
    sectionTitle(p1, "Status ao vivo", 1)
    local statusCard = Instance.new("Frame")
    statusCard.Size = UDim2.new(1, 0, 0, 118)
    statusCard.BackgroundColor3 = COLORS.card
    statusCard.BorderSizePixel = 0
    statusCard.LayoutOrder = 2
    statusCard.Parent = p1
    Instance.new("UICorner", statusCard).CornerRadius = UDim.new(0, 10)
    local statusLay = Instance.new("UIListLayout")
    statusLay.Padding = UDim.new(0, 4)
    statusLay.Parent = statusCard
    local statusPad = Instance.new("UIPadding")
    statusPad.PaddingTop = UDim.new(0, 8); statusPad.PaddingLeft = UDim.new(0, 12)
    statusPad.Parent = statusCard
    local function statusLine(text)
        local l = Instance.new("TextLabel")
        l.Size = UDim2.new(1, 0, 0, 18)
        l.BackgroundTransparency = 1
        l.Font = Enum.Font.Code
        l.TextSize = 12
        l.TextColor3 = COLORS.text
        l.TextXAlignment = Enum.TextXAlignment.Left
        l.Text = text
        l.Parent = statusCard
        return l
    end
    StatusLabels.quest  = statusLine("Quest: --")
    StatusLabels.target = statusLine("Alvo: --")
    StatusLabels.mobs   = statusLine("Mobs: --")
    StatusLabels.mode   = statusLine("Seguranca: --")

    sectionTitle(p1, "Atalho rápido", 3)
    mkToggle(p1, "Auto Quest", "AutoQuest", 4, function(v)
        toast(v and "Auto Quest LIGADO" or "Auto Quest DESLIGADO", v and COLORS.green or COLORS.sub)
    end)
    mkToggle(p1, "Auto Farm", "AutoFarm", 5, function(v)
        toast(v and "Auto Farm LIGADO" or "Auto Farm DESLIGADO", v and COLORS.green or COLORS.sub)
    end)
    mkToggle(p1, "Auto All Skill (sem transformar)", "AutoAllSkill", 6)
    mkToggle(p1, "Kill Aura", "KillAura", 7)
    mkButton(p1, "\240\159\142\129 Resgatar TODOS os codes agora", function()
        toast("Resgatando codes... (pode demorar ~20s)", COLORS.accent2)
        task.spawn(function()
            local n = redeemAllCodes()
            toast("Codes resgatados: " .. n, COLORS.green)
        end)
    end, 8, COLORS.accent)
    mkInfo(p1, "Dica: ligue Auto Quest + Auto Farm + Auto All Skill juntos e deixe rodando. O Safety já está LIGADO por padrão pra manter o perfil baixo.", 9)

    -- ══════ PÁGINA: QUEST ══════
    local p2 = pages[2]
    sectionTitle(p2, "Auto Quest — ciclo completo", 1)
    mkInfo(p2, "Ciclo: lê a quest na tela → acha o mob → teleporta → mata → volta e entrega → repete. Funciona com o quadro de quests da praça.", 2)
    mkToggle(p2, "Auto Quest (ligar)", "AutoQuest", 3, function(v) toast(v and "Quest: ON" or "Quest: OFF", v and COLORS.green or COLORS.sub) end)
    mkToggle(p2, "Aceitar quests automaticamente", "AutoAccept", 4)
    mkToggle(p2, "Teleportar pro mob da missão", "QuestTP", 5)
    mkToggle(p2, "Entregar (turn-in) automático", "AutoTurnIn", 6)
    mkButton(p2, "\240\159\148\132 Atualizar quest agora", function()
        updateQuest()
        toast(Quest.active and ("Quest: " .. Quest.target .. " (" .. Quest.done .. "/" .. Quest.need .. ")") or "Nenhuma quest lida", COLORS.accent2)
    end, 7, Color3.fromRGB(50, 140, 220))
    mkButton(p2, "\240\159\148\132 Aceitar quest agora", function()
        questAccept()
        toast("Tentando aceitar...", COLORS.accent2)
    end, 8, COLORS.green)
    mkButton(p2, "\240\159\148\132 Entregar quest agora", function()
        questTurnIn()
        toast("Tentando entregar...", COLORS.accent2)
    end, 9, COLORS.green)

    -- ══════ PÁGINA: FARM ══════
    local p3 = pages[3]
    sectionTitle(p3, "Auto Farm", 1)
    mkToggle(p3, "Auto Farm (ligar)", "AutoFarm", 2, function(v) toast(v and "Farm: ON" or "Farm: OFF", v and COLORS.green or COLORS.sub) end)
    mkToggle(p3, "Só o mob da missão (recomendado)", "QuestFarmOnly", 3)
    mkToggle(p3, "Auto Miniboss/Boss", "AutoMiniBoss", 4)
    mkToggle(p3, "Só bosses (ignora mobs comuns)", "BossOnly", 5)
    mkSlider(p3, "Raio de farm", "FarmRange", 10, 250, 6, false)
    sectionTitle(p3, "Baús & loot", 7)
    mkToggle(p3, "Auto Claim Chests (baús)", "AutoChest", 8, function(v) toast(v and "Baús: ON" or "Baús: OFF", v and COLORS.green or COLORS.sub) end)
    mkSlider(p3, "Raio dos baús", "ChestRange", 30, 300, 9, false)
    sectionTitle(p3, "Ações rápidas do jogo", 10)
    local ag = Instance.new("Frame")
    ag.Size = UDim2.new(1, 0, 0, 84)
    ag.BackgroundColor3 = COLORS.card
    ag.BorderSizePixel = 0
    ag.LayoutOrder = 11
    ag.Parent = p3
    Instance.new("UICorner", ag).CornerRadius = UDim.new(0, 10)
    local agLay = Instance.new("UIGridLayout")
    agLay.CellSize = UDim2.new(0.5, -10, 0, 32)
    agLay.CellPadding = UDim2.new(0, 8, 0, 8)
    agLay.SortOrder = Enum.SortOrder.LayoutOrder
    agLay.Parent = ag
    local agPad = Instance.new("UIPadding")
    agPad.PaddingTop = UDim.new(0, 8); agPad.PaddingLeft = UDim.new(0, 8)
    agPad.Parent = ag
    local function agBtn(text, kind, ord)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0.5, -10, 0, 32)
        b.BackgroundColor3 = COLORS.accent
        b.Text = text
        b.TextColor3 = Color3.new(1, 1, 1)
        b.Font = Enum.Font.GothamSemibold
        b.TextSize = 12
        b.LayoutOrder = ord
        b.Parent = ag
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
        b.MouseButton1Click:Connect(function()
            local n = autoAction(kind)
            toast(n > 0 and ("Clicado " .. n .. "x") or "Botão não encontrado na UI", n > 0 and COLORS.green or COLORS.sub)
        end)
    end
    agBtn("\226\154\153  Equip Best", "equip", 1)
    agBtn("\226\150\178  Upgrade", "upgrade", 2)
    agBtn("\240\159\147\178  Sell", "sell", 3)
    agBtn("\240\159\147\150  Learn Skill", "learn", 4)
    agBtn("\226\155\169  Shrine", "shrine", 5)
    agBtn("\240\159\147\166  Open Chests", "open", 6)

    -- ══════ PÁGINA: COMBAT ══════
    local p4 = pages[4]
    sectionTitle(p4, "Combate", 1)
    mkToggle(p4, "Kill Aura (ataca tudo por perto)", "KillAura", 2, function(v) toast(v and "Kill Aura: ON" or "Kill Aura: OFF", v and COLORS.green or COLORS.sub) end)
    mkSlider(p4, "Raio da aura", "AuraRange", 8, 60, 3, false)
    mkToggle(p4, "Auto Attack (clique automático)", "AutoAttack", 4)
    mkToggle(p4, "Auto All Skill", "AutoAllSkill", 5, function(v) toast(v and "Skills: ON" or "Skills: OFF", v and COLORS.green or COLORS.sub) end)
    mkToggle(p4, "NÃO usar transformações", "SkipTransform", 6)
    mkSlider(p4, "Gap entre skills (s)", "SkillGap", 0.1, 5, 7, true)
    mkButton(p4, "\240\159\148\132 Detectar skills de novo", function()
        SKILLS = detectSkills()
        toast(#SKILLS .. " skill(s) detectada(s)", COLORS.accent2)
    end, 8, Color3.fromRGB(50, 140, 220))
    mkButton(p4, "\240\159\148\132 Testar todas as skills", function()
        task.spawn(function()
            for _, s in ipairs(SKILLS) do
                if not (Config.SkipTransform and isTransformSkill(s.name)) then
                    useSkill(s.slot); task.wait(0.3)
                end
            end
            toast("Teste concluído", COLORS.green)
        end)
    end, 9, COLORS.green)
    mkInfo(p4, "Auto All Skill dispara cada skill no ritmo definido, pulando qualquer transformação/blessing/form (Heavenly Restriction, Sunshine, Spine Implant etc).", 10)

    -- ══════ PÁGINA: CODES ══════
    local p5 = pages[5]
    sectionTitle(p5, "Codes ativos (dez/2026)", 1)
    mkInfo(p5, "Resgata todos os codes de spins (Race/Lineage/Blessing) e boosts 3x Drop do jogo. Espaço entre cada envio pra não levar 'Too many tries'.", 2)
    mkButton(p5, "\240\159\142\129  RESGATAR TODOS OS CODES", function()
        toast("Resgatando... aguarde ~20s", COLORS.accent2)
        task.spawn(function()
            local n = redeemAllCodes()
            toast("Pronto! " .. n .. " code(s) com resposta", COLORS.green)
        end)
    end, 3, COLORS.green)
    mkToggle(p5, "Auto resgatar ao entrar", "AutoCodes", 4, function(v) if v then toast("Vai resgatar ao entrar no mapa", COLORS.accent2) end end)
    sectionTitle(p5, "Cada code individualmente", 5)
    for i, c in ipairs(CODES) do
        mkButton(p5, "\240\159\147\141 " .. c, function()
            local r = redeemCode(c)
            toast(c .. " → " .. (r == "ok" and "enviado" or (r == "ja" and "já resgatado" or "não achou o campo")), r == "ok" and COLORS.green or COLORS.sub)
        end, 5 + i, COLORS.card)
    end

    -- ══════ PÁGINA: TRAVEL ══════
    local p6 = pages[6]
    sectionTitle(p6, "Viagem", 1)
    mkButton(p6, "\240\159\148\132 Ir pro NPC da quest", function()
        local npc = findQuestNPC()
        if npc and rootOf(npc) then
            teleportTo(rootOf(npc).Position, true, true)
            toast("Teleportado pro NPC", COLORS.green)
        else toast("NPC de quest não encontrado", COLORS.sub) end
    end, 2, COLORS.green)
    mkButton(p6, "\240\159\148\132 Ir pro mob da quest", function()
        updateQuest()
        local qm = findQuestMob()
        if qm and rootOf(qm) then
            teleportTo(rootOf(qm).Position, true, true)
            toast("Teleportado pro mob: " .. qm.Name, COLORS.green)
        else toast("Mob da quest não encontrado", COLORS.sub) end
    end, 3, COLORS.green)
    mkButton(p6, "\240\159\148\132 Detectar waypoints do mapa", function()
        WAYPOINTS = detectWaypoints()
        toast(#WAYPOINTS .. " waypoint(s)", COLORS.accent2)
    end, 4, Color3.fromRGB(50, 140, 220))
    sectionTitle(p6, "Andares", 5)
    local fl = Instance.new("Frame")
    fl.Size = UDim2.new(1, 0, 0, 76)
    fl.BackgroundColor3 = COLORS.card
    fl.BorderSizePixel = 0
    fl.LayoutOrder = 6
    fl.Parent = p6
    Instance.new("UICorner", fl).CornerRadius = UDim.new(0, 10)
    local flLay = Instance.new("UIGridLayout")
    flLay.CellSize = UDim2.new(0.33, -10, 0, 30)
    flLay.CellPadding = UDim2.new(0, 6, 0, 8)
    flLay.SortOrder = Enum.SortOrder.LayoutOrder
    flLay.Parent = fl
    local flPad = Instance.new("UIPadding")
    flPad.PaddingTop = UDim.new(0, 8); flPad.PaddingLeft = UDim.new(0, 8)
    flPad.Parent = fl
    local function flBtn(text, cb, ord)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0.33, -10, 0, 30)
        b.BackgroundColor3 = COLORS.accent
        b.Text = text
        b.TextColor3 = Color3.new(1, 1, 1)
        b.Font = Enum.Font.GothamSemibold
        b.TextSize = 12
        b.LayoutOrder = ord
        b.Parent = fl
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
        b.MouseButton1Click:Connect(cb)
    end
    flBtn("Floor 1", function() travelToFloor("Floor 1") toast("Tentando Floor 1", COLORS.accent2) end, 1)
    flBtn("Floor 2", function() travelToFloor("Floor 2") toast("Tentando Floor 2", COLORS.accent2) end, 2)
    flBtn("Floor 3", function()
        toast("Teleportando pro Floor 3...", COLORS.accent2)
        travelToFloor("Floor 3")
    end, 3)

    -- lista de waypoints
    local wpFrame = Instance.new("Frame")
    wpFrame.Size = UDim2.new(1, 0, 0, 0)
    wpFrame.AutomaticSize = Enum.AutomaticSize.Y
    wpFrame.BackgroundColor3 = COLORS.card
    wpFrame.BorderSizePixel = 0
    wpFrame.LayoutOrder = 7
    wpFrame.Parent = p6
    Instance.new("UICorner", wpFrame).CornerRadius = UDim.new(0, 10)
    local wpLay = Instance.new("UIListLayout")
    wpLay.Padding = UDim.new(0, 4)
    wpLay.SortOrder = Enum.SortOrder.LayoutOrder
    wpLay.Parent = wpFrame
    local wpPad = Instance.new("UIPadding")
    wpPad.PaddingTop = UDim.new(0, 8); wpPad.PaddingLeft = UDim.new(0, 8); wpPad.PaddingRight = UDim.new(0, 8)
    wpPad.Parent = wpFrame

    local function rebuildWaypoints()
        for _, c in ipairs(wpFrame:GetChildren()) do
            if c:IsA("TextButton") then c:Destroy() end
        end
        if #WAYPOINTS == 0 then
            local none = Instance.new("TextLabel")
            none.Name = "NoneLabel"
            none.Size = UDim2.new(1, 0, 0, 24)
            none.BackgroundTransparency = 1
            none.Font = Enum.Font.Gotham
            none.TextSize = 12
            none.TextColor3 = COLORS.sub
            none.Text = "Nenhum — clique em 'Detectar waypoints'"
            none.LayoutOrder = 1
            none.Parent = wpFrame
        else
            for i, w in ipairs(WAYPOINTS) do
                local b = Instance.new("TextButton")
                b.Size = UDim2.new(1, 0, 0, 30)
                b.BackgroundColor3 = COLORS.accent
                b.BackgroundTransparency = 0.75
                b.Text = "\240\159\147\141 " .. w.name
                b.TextColor3 = COLORS.text
                b.Font = Enum.Font.Gotham
                b.TextSize = 12
                b.LayoutOrder = i + 1
                b.Parent = wpFrame
                Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
                b.MouseButton1Click:Connect(function()
                    teleportTo(w.pos, true, false)
                    toast("TP → " .. w.name, COLORS.green)
                end)
            end
        end
    end
    rebuildWaypoints()
    mkButton(p6, "\240\159\148\132 Recarregar lista de waypoints", function()
        WAYPOINTS = detectWaypoints(); rebuildWaypoints()
        toast(#WAYPOINTS .. " waypoint(s)", COLORS.accent2)
    end, 8, Color3.fromRGB(50, 140, 220))

    -- coord manual
    local coordCard = Instance.new("Frame")
    coordCard.Size = UDim2.new(1, 0, 0, 76)
    coordCard.BackgroundColor3 = COLORS.card
    coordCard.BorderSizePixel = 0
    coordCard.LayoutOrder = 9
    coordCard.Parent = p6
    Instance.new("UICorner", coordCard).CornerRadius = UDim.new(0, 10)
    local function coordBox(ph, xpos)
        local t = Instance.new("TextBox")
        t.Size = UDim2.new(0.28, 0, 0, 30)
        t.Position = UDim2.new(xpos, (xpos > 0) and 6 or 10, 0, 10)
        t.BackgroundColor3 = COLORS.accent
        t.BackgroundTransparency = 0.7
        t.PlaceholderText = ph
        t.Text = ""
        t.TextColor3 = Color3.new(1, 1, 1)
        t.PlaceholderColor3 = COLORS.sub
        t.Font = Enum.Font.Gotham
        t.TextSize = 13
        t.ClearTextOnFocus = false
        t.Parent = coordCard
        Instance.new("UICorner", t).CornerRadius = UDim.new(0, 8)
        return t
    end
    local xin = coordBox("X", 0)
    local yin = coordBox("Y", 0.31)
    local zin = coordBox("Z", 0.62)
    local goBtn = Instance.new("TextButton")
    goBtn.Size = UDim2.new(1, -20, 0, 26)
    goBtn.Position = UDim2.new(0, 10, 1, -32)
    goBtn.BackgroundColor3 = COLORS.green
    goBtn.Text = "\240\159\147\141 Teleportar pra coord"
    goBtn.TextColor3 = Color3.new(1, 1, 1)
    goBtn.Font = Enum.Font.GothamSemibold
    goBtn.TextSize = 12
    goBtn.Parent = coordCard
    Instance.new("UICorner", goBtn).CornerRadius = UDim.new(0, 8)
    goBtn.MouseButton1Click:Connect(function()
        local x, y, z = tonumber(xin.Text), tonumber(yin.Text), tonumber(zin.Text)
        if x and y and z then
            teleportTo(Vector3.new(x, y, z), true, true)
            toast("TP → " .. x .. ", " .. y .. ", " .. z, COLORS.green)
        else toast("Digite X, Y e Z válidos", COLORS.red) end
    end)

    -- ══════ PÁGINA: PLAYER ══════
    local p7 = pages[7]
    sectionTitle(p7, "Movimento", 1)
    mkToggle(p7, "Noclip", "Noclip", 2, function(v) setNoclip(v) toast(v and "Noclip: ON" or "Noclip: OFF", v and COLORS.green or COLORS.sub) end)
    mkToggle(p7, "Fly (WASD + espaço/shift)", "Fly", 3, function(v) setFly(v) toast(v and "Fly: ON" or "Fly: OFF", v and COLORS.green or COLORS.sub) end)
    mkSlider(p7, "Velocidade do fly", "FlySpeed", 20, 200, 4, false)
    mkSlider(p7, "Velocidade (WalkSpeed)", "WalkSpeed", 16, 250, 5, false, function() applyStats() end)
    mkSlider(p7, "Pulo (JumpPower)", "JumpPower", 50, 250, 6, false, function() applyStats() end)
    sectionTitle(p7, "Conveniência", 7)
    mkToggle(p7, "Anti-AFK", "AntiAFK", 8, function(v) setAntiAFK(v) end)
    mkToggle(p7, "Sem colisão com jogadores", "NoCollide", 9, function(v) setNoCollide(v) toast(v and "Colisão OFF" or "Colisão ON", v and COLORS.green or COLORS.sub) end)
    mkToggle(p7, "Auto respawn / revive", "AutoRespawn", 10)
    mkButton(p7, "\240\159\148\132 Resetar personagem", function()
        local h = getHum()
        if h then h.Health = 0; toast("Resetado", COLORS.sub) end
    end, 11, COLORS.red)

    -- ══════ PÁGINA: VISUAL ══════
    local p8 = pages[8]
    sectionTitle(p8, "ESP de mobs", 1)
    mkToggle(p8, "ESP de mobs comuns", "ESP", 2, function() refreshESP() end)
    mkToggle(p8, "ESP de bosses", "ESPBoss", 3, function() refreshESP() end)
    mkToggle(p8, "ESP de baús", "ESPChest", 4, function() refreshESP() end)
    sectionTitle(p8, "ESP de jogadores", 5)
    mkToggle(p8, "ESP de jogadores", "ESPPlayers", 6, function() refreshESP() end)
    sectionTitle(p8, "Detalhes", 7)
    mkToggle(p8, "Mostrar nomes", "ESPNames", 8, function() refreshESP() end)
    mkToggle(p8, "Mostrar barra de HP", "ESPHealth", 9, function() refreshESP() end)
    mkToggle(p8, "Mostrar distância", "ESPDistance", 10, function() refreshESP() end)
    mkToggle(p8, "Tracers (linha até o alvo)", "ESPTracers", 11, function(v)
        if v and type(Drawing) ~= "table" then
            toast("Seu executor não tem Drawing — tracers off", COLORS.sub)
            Config.ESPTracers = false
        end
        refreshESP()
    end)
    mkButton(p8, "\240\159\148\132 Atualizar ESP agora", refreshESP, 12, Color3.fromRGB(50, 140, 220))

    -- ══════ PÁGINA: SAFETY ══════
    local p9 = pages[9]
    sectionTitle(p9, "Safety / low-profile", 1)
    mkInfo(p9, "Padrão LIGADO. Mantém o script com ritmo humano: delay variável, cooldown de TP e limite de skills por segundo. Nenhum anti-cheat é 100% — use conta descartável.", 2, Color3.fromRGB(255, 190, 90))
    mkToggle(p9, "Safety ligado", "SafetyOn", 3, function(v) toast(v and "Safety: ON (recomendado)" or "Safety: OFF (risco alto)", v and COLORS.green or COLORS.red) end)
    mkToggle(p9, "Jitter (delay humano)", "Jitter", 4)
    mkSlider(p9, "Cooldown de teleport (s)", "TPCooldown", 0.1, 5, 5, true)
    mkSlider(p9, "Ataque mínimo (s)", "AttackMin", 0.1, 2, 6, true)
    mkSlider(p9, "Ataque máximo (s)", "AttackMax", 0.1, 2, 7, true)
    mkSlider(p9, "Skills por segundo (máx)", "MaxSkillsBeat", 1, 8, 8, false)
    mkInfo(p9, "Recomendado: farm 1–2h seguidas no máximo, troque de andar e jogue um pouco manualmente. Não deixe 24h ligado.", 9)

    -- ══════ PÁGINA: DEBUG ══════
    local p10 = pages[10]
    sectionTitle(p10, "Diagnóstico", 1)
    local diagBox = Instance.new("TextLabel")
    diagBox.Size = UDim2.new(1, 0, 0, 280)
    diagBox.BackgroundColor3 = Color3.fromRGB(8, 8, 12)
    diagBox.Font = Enum.Font.Code
    diagBox.TextSize = 12
    diagBox.TextColor3 = Color3.fromRGB(120, 255, 160)
    diagBox.TextWrapped = true
    diagBox.TextXAlignment = Enum.TextXAlignment.Left
    diagBox.TextYAlignment = Enum.TextYAlignment.Top
    diagBox.Text = "Clique em 'Rodar diagnóstico'.\n\nSe algo falhar, mande este print."
    diagBox.LayoutOrder = 2
    diagBox.Parent = p10
    Instance.new("UICorner", diagBox).CornerRadius = UDim.new(0, 10)
    Instance.new("UIPadding", diagBox)
    mkButton(p10, "\240\159\148\132 Rodar diagnóstico", function()
        diagBox.Text = buildDiagnosis()
        toast("Diagnóstico pronto", COLORS.accent2)
    end, 3, Color3.fromRGB(50, 140, 220))
    mkButton(p10, "\240\159\148\132 Re-escanear TUDO (remotes/skills/waypoints)", function()
        REMOTE_CACHE = {}
        SKILLS = detectSkills()
        WAYPOINTS = detectWaypoints()
        refreshESP()
        diagBox.Text = buildDiagnosis()
        toast("Re-escaneado", COLORS.green)
    end, 4, COLORS.green)
    mkButton(p10, "\240\159\148\132 Esconder/Mostrar hub (F4)", function()
        main.Visible = not main.Visible
    end, 5, COLORS.card)
    mkInfo(p10, "Executor sem 'Drawing'? Sem problema — só os tracers ficam off. Sem 'keypress'? Usa VirtualInputManager automaticamente.", 6)

    -- ── arrastar (mouse + touch) ──
    local dragging, dStart, sPos
    header.Active = true
    header.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true; dStart = i.Position; sPos = main.Position
        end
    end)
    UserInputService.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - dStart
            main.Position = UDim2.new(sPos.X.Scale, sPos.X.Offset + d.X, sPos.Y.Scale, sPos.Y.Offset + d.Y)
        end
    end)
    UserInputService.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    -- ── hotkeys ──
    UserInputService.InputBegan:Connect(function(i, gpe)
        if gpe then return end
        if i.KeyCode == Enum.KeyCode.F4 then main.Visible = not main.Visible end
    end)

    -- animação de abertura
    main.Size = UDim2.new(0, 680, 0, 10)
    main.ClipsDescendants = true
    tween(main, { Size = UDim2.new(0, 680, 0, 460) }, 0.35, Enum.EasingStyle.Back)

    GENV.ZyonHubV3 = gui
    return gui
end

--═══════════════════════════════════════════════════════════════
-- 21. LOOP PRINCIPAL
--═══════════════════════════════════════════════════════════════
local farmT, questT, chestT, lootT, espT, skillT, statusT = 0, 0, 0, 0, 0, 0, 0

RunService.Heartbeat:Connect(function(dt)
    safe(function(dt)
        -- fly sempre (barato)
        flyTick(dt)

        -- QUEST
        if Config.AutoQuest then
            questT = questT + dt
            if questT >= 1.0 then questT = 0; autoQuestLoop(dt) end
        end

        -- FARM / BOSS
        if Config.AutoFarm or Config.AutoMiniBoss then
            farmT = farmT + dt
            if farmT >= humanGap(Config.AttackMin, Config.AttackMax) then
                farmT = 0
                local target = pickTarget()
                if target then
                    local hrp, r = getHRP(), rootOf(target)
                    if hrp and r then
                        if dist(hrp.Position, r.Position) > (Config.FarmRange * 0.5) then
                            teleportTo(r.Position, true, false)
                        end
                        clickAttack(target)
                    end
                end
            end
        end

        -- KILL AURA
        if Config.KillAura then
            killAura()
        end

        -- SKILLS
        if Config.AutoAllSkill then
            skillT = skillT + dt
            local gap = Config.SkillGap + (Config.Jitter and math.random() * 0.15 or 0)
            if skillT >= gap then
                skillT = 0
                local target = pickTarget()
                if target and isAlive(target) then castAllSkills() end
            end
        end

        -- BAÚS
        if Config.AutoChest then
            chestT = chestT + dt
            if chestT >= 2.0 then chestT = 0; autoChestLoop(0) end
        end

        -- RESPAWN
        autoRespawnLoop(dt)

        -- ESP
        if Config.ESP or Config.ESPBoss or Config.ESPPlayers or Config.ESPChest then
            espT = espT + dt
            if espT >= 5.0 then espT = 0; refreshESP() end
        end

        -- BARRA DE STATUS
        statusT = statusT + dt
        if statusT >= 0.8 then
            statusT = 0
            if StatusLabels.quest then
                updateQuest()
                StatusLabels.quest.Text = "Quest: " .. (Quest.active and (Quest.target .. "  " .. Quest.done .. "/" .. Quest.need) or "— nenhuma ativa —")
                local tgt = pickTarget()
                StatusLabels.target.Text = "Alvo: " .. (tgt and tgt.Name or "—")
                StatusLabels.mobs.Text = "Mobs: " .. #getAllMobs() .. "   Baús: " .. #getAllChests() .. "   Skills: " .. #SKILLS
                StatusLabels.mode.Text = "Safety: " .. (Config.SafetyOn and "ON" or "OFF") .. "   Fly: " .. (Config.Fly and "ON" or "OFF") .. "   ESP: " .. ((Config.ESP or Config.ESPBoss) and "ON" or "OFF")
            end
        end
    end, dt)
end)

--═══════════════════════════════════════════════════════════════
-- 22. INICIO (tudo protegido — um erro vira notificação, não spam)
--═══════════════════════════════════════════════════════════════
local function Main()
    print("[Zyon] boot: personagem/estatísticas")
    LP.CharacterAdded:Connect(function()
        task.wait(1.2)
        applyStats()
        if Config.Noclip then setNoclip(true) end
        if Config.Fly then setFly(true) end
    end)
    setAntiAFK(Config.AntiAFK)
    task.wait(1)
    applyStats()
    SKILLS = detectSkills()
    WAYPOINTS = detectWaypoints()
    print("[Zyon] boot: criando GUI")
    createWindow()
    print("[Zyon] boot: OK — hub carregado")

    if Config.AutoCodes then
        task.spawn(function()
            task.wait(3)
            toast("Auto Codes: resgatando lista...", COLORS.accent2)
            local n = redeemAllCodes()
            toast("Auto Codes: " .. n .. " enviado(s)", COLORS.green)
        end)
    end
end

local bootOk, bootErr = pcall(Main)
if bootOk then
    notify("Zyon Hub v3", "Carregado! F4 abre/fecha · aba Debug = diagnóstico")
else
    local msg = "ERRO ao carregar: " .. tostring(bootErr)
    notify("Zyon Hub v3", msg)
    warn("[Zyon] TRACEBACK: " .. debug.traceback())
end
