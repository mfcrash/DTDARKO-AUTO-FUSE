-- ============================================================
-- DARKO FUSE  (nessun invio esterno - 100% locale)
-- ============================================================

local DEBUG_PASSWORD = "cyan_2025"

-- ===== TEMA COLORI (ciano/teal) =====
local T = {
    BG         = Color3.fromRGB(14, 22, 28),
    TITLE      = Color3.fromRGB(18, 92, 110),
    BTN        = Color3.fromRGB(28, 70, 88),
    LBL_BG     = Color3.fromRGB(20, 40, 50),
    DEBUG_BG   = Color3.fromRGB(8, 14, 18),
    ACCENT     = Color3.fromRGB(0, 210, 200),
    GREEN      = Color3.fromRGB(46, 196, 150),
    ORANGE     = Color3.fromRGB(232, 148, 46),
    RED        = Color3.fromRGB(220, 70, 90),
    WHITE      = Color3.fromRGB(230, 245, 250),
}

local P   = game:GetService("Players")
local RS  = game:GetService("ReplicatedStorage")
local plr = P.LocalPlayer

-- ANTI-AFK
do
    local vu = game:GetService("VirtualUser")
    if plr.Idled then
        plr.Idled:Connect(function()
            pcall(function()
                vu:CaptureController()
                vu:ClickButton2(Vector2.new())
            end)
        end)
    end
    task.spawn(function()
        while true do
            task.wait(600)
            pcall(function()
                local char = plr.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                if hum then hum.Jump = true end
            end)
        end
    end)
end

local MAX         = 135
local RESUME      = 130
local RESET_T     = 60
local ROLL_DELAY  = 0.6
local BACKOFF_MAX = 8
local CLAIM_DELAY = 60
local CLAIM_GAP   = 2
local LOG_MAX     = 60

local OGS = {
    {"Skibidi Toilet","Skibidi"},
    {"John Pork","John Pork"},
    {"Meowl","Meowl"},
    {"Strawberry Elephant","Strawberry"},
    {"Headless Horseman","Headless"},
    {"Spyder Elephant","Spyder El."},
    {"Krampus","Krampus"},
    {"Bananito","Bananito"},
    {"Kitsune","Kitsune"},
}
local OGS_LOWER = {}
for i,v in ipairs(OGS) do OGS_LOWER[i] = {v[1]:lower(), v[1]} end

local S = {
    fuseOn=false, rollOn=false, paused=false,
    fuseRun=false, rollRun=false,
    fuseBusy=false,
    ok=0, fail=0, secret=0, og=0,
    total=0, est=0,
    rolls=0, rollFail=0,
    seenS={}, seenO={}, ogMap={},
}
for _,v in ipairs(OGS) do S.ogMap[v[1]]=0 end

local claimTimer = { attivo=false, rimanente=0 }
local logs, U, ogU = {}, {}, {}
U.debugUnlocked = false
local _lastLogUI = -1e9

local function log(...)
    local n = select('#', ...)
    local l = "["..os.date("%H:%M:%S").."]"
    for i = 1, n do
        l = l .. " " .. tostring((select(i, ...)))
    end
    if #logs >= LOG_MAX then table.remove(logs, 1) end
    logs[#logs+1] = l
    print("[DARKO]", l)
    if U.debugUnlocked and U.logL and os.clock() - _lastLogUI > 0.3 then
        _lastLogUI = os.clock()
        local m, t = #logs, {}
        for i = math.max(1, m-8), m do t[#t+1] = logs[i] end
        U.logL.Text = table.concat(t, "\n")
    end
end

local _stripCache, _stripCacheSize = {}, 0
local function strip(s)
    if not s then return "" end
    local c = _stripCache[s]
    if c then return c end
    local r = s:gsub("<[^>]->","")
    if _stripCacheSize < 100 and #s < 300 then
        _stripCache[s] = r
        _stripCacheSize = _stripCacheSize + 1
    end
    return r
end

local function detectOG(raw)
    if not raw then return nil end
    local c = strip(raw):lower()
    for _,v in ipairs(OGS_LOWER) do
        if c:find(v[1],1,true) then return v[2] end
    end
end

local function getPG() return plr:FindFirstChild("PlayerGui") end

local _fmCache, _fmCacheT = nil, 0
local function getFM()
    if _fmCache and _fmCache.Parent and _fmCacheT > os.clock() - 0.2 then return _fmCache end
    local pg = getPG()
    local fm = pg and pg:FindFirstChild("FuseMachine")
    if fm then _fmCache = fm _fmCacheT = os.clock() end
    return fm
end

local _fmInnerCache, _fmInnerCacheT = nil, 0
local function getFMInner()
    if _fmInnerCache and _fmInnerCache.Parent and _fmInnerCacheT > os.clock() - 0.2 then return _fmInnerCache end
    local fm = getFM()
    if not fm then return nil end
    local inner = fm:FindFirstChild("FuseMachine", true)
    if inner then _fmInnerCache = inner _fmInnerCacheT = os.clock() end
    return inner
end

local _listCache, _listCacheT = nil, 0
local function getList()
    if _listCache and _listCache.Parent and _listCacheT > os.clock() - 0.2 then return _listCache end
    local pg = getPG()
    local pk = pg and pg:FindFirstChild("FusePicker")
    if not pk then return nil end
    local l = pk:FindFirstChild("Picker", true)
    if l then l = l:FindFirstChild("Content", true) end
    if l then l = l:FindFirstChild("Holder", true) end
    if l then l = l:FindFirstChild("List", true) end
    if l then _listCache = l _listCacheT = os.clock() end
    return l
end

local rfRoll
local function getRFRoll()
    if rfRoll and rfRoll.Parent then return rfRoll end
    local pk  = RS:FindFirstChild("Packages")
    local net = pk and pk:FindFirstChild("Net")
    rfRoll = net and net:FindFirstChild("RF_RollAnimal")
    return rfRoll
end

local function fireClick(btn)
    if not btn or not firesignal then return false end
    if btn.Activated then pcall(function() firesignal(btn.Activated) end) return true end
    return false
end

local function openFM()
    local pg = getPG() if not pg then return false end
    if pg:FindFirstChild("FuseMachine") then return true end
    if keypress then
        pcall(function() keypress(0x45) task.wait(0.1) keyrelease(0x45) end)
        task.wait(0.5)
        return pg:FindFirstChild("FuseMachine") ~= nil
    end
    return false
end

local function claimFuseMachine()
    local inner = getFMInner()
    if not inner then log("CLAIM: FuseMachine non trovata") return false end
    local buy = inner:FindFirstChild("Buy")
    if not buy or not buy:IsA("ImageButton") then return false end
    local price = buy:FindFirstChild("Price")
    if not price or not price:IsA("TextLabel") then return false end
    if not price.Visible or not price.Text:upper():find("CLAIM", 1, true) then return false end
    return pcall(function() firesignal(buy.Activated) end)
end

local function readInv()
    local list = getList()
    if not list then return nil end
    local pc = 0
    for _,c in ipairs(list:GetChildren()) do
        if c:IsA("ImageButton") and c.Name~="Template" then pc=pc+1 end
    end
    local sc = 0
    local fm = getFMInner() local br = fm and fm:FindFirstChild("Brainrots")
    if br then
        for i=1,4 do
            local sl = br:FindFirstChild("Slot"..i)
            local nl = sl and sl:FindFirstChild("BrainrotName")
            if nl and nl.Text~="+ Add Brainrot" and nl.Text~="" then sc=sc+1 end
        end
    end
    return pc+sc
end

local _lastOG = {}
local function updateOGUI()
    for k,lbl in pairs(ogU) do
        local c = S.ogMap[k] or 0
        if _lastOG[k] ~= c then
            _lastOG[k] = c
            local sh = k
            for _,v in ipairs(OGS) do if v[1]==k then sh=v[2] break end end
            lbl.Text = sh..": "..c
            lbl.TextColor3 = c>0 and T.ACCENT or Color3.fromRGB(110,130,140)
        end
    end
end

local _lastC = {secret=-1, og=-1, total=-1}
local function refreshCounters()
    if U.secretL and _lastC.secret ~= S.secret then U.secretL.Text="Secret: "..S.secret _lastC.secret = S.secret end
    if U.ogL and _lastC.og ~= S.og then U.ogL.Text="OG: "..S.og _lastC.og = S.og end
    if U.totalL and _lastC.total ~= S.total then U.totalL.Text="Totale: "..S.total.."/"..MAX _lastC.total = S.total end
end

local function scanInv()
    local list = getList()
    if not list then return {secrets={},nonOG={}} end
    local secrets, nonOG = {}, {}
    for _,c in ipairs(list:GetChildren()) do
        if c:IsA("ImageButton") and c.Name~="Template" then
            local rl = c:FindFirstChild("RarityLabel",true)
            local r  = rl and rl:IsA("TextLabel") and rl.Text or "?"
            local nl = c:FindFirstChild("NameLabel",true)
            local raw = nl and nl.Text or "?"
            if r=="Secret" then
                secrets[#secrets+1]=c.Name
                if not S.seenS[c.Name] then S.seenS[c.Name]=true S.secret=S.secret+1 end
            elseif r=="OG" then
                if not S.seenO[c.Name] then
                    S.seenO[c.Name]=true
                    S.og=S.og+1
                    local k=detectOG(raw)
                    if k then S.ogMap[k]=S.ogMap[k]+1 updateOGUI() end
                end
            else nonOG[#nonOG+1]=c.Name end
        end
    end
    return {secrets=secrets,nonOG=nonOG}
end

local function doFuse()
    if not getFM() then if not openFM() then return false,"no FM" end end
    if not getList() then
        local fm=getFMInner() local br=fm and fm:FindFirstChild("Brainrots")
        local s1=br and br:FindFirstChild("Slot1")
        local c1=s1 and s1:FindFirstChild("Click")
        if c1 then fireClick(c1) task.wait(0.8) end
    end
    if not getList() then return false,"no picker" end
    local inv = scanInv()
    local pets, tipo
    if #inv.secrets>=4 then pets={} for i=1,4 do pets[i]=inv.secrets[i] end tipo="Secret"
    elseif #inv.nonOG>=4 then pets={} for i=1,4 do pets[i]=inv.nonOG[i] end tipo="non-OG"
    else return false,"pet insuff" end
    local fm=getFMInner() local br=fm and fm:FindFirstChild("Brainrots")
    if not br then return false,"no brainrots" end
    for i=1,4 do
        local sl=br:FindFirstChild("Slot"..i)
        if sl then
            local cb=sl:FindFirstChild("Click")
            if cb then fireClick(cb) task.wait(0.3) end
            local list=getList()
            if list then
                local pet=list:FindFirstChild(pets[i])
                if pet then fireClick(pet) task.wait(0.3) end
            end
        end
    end
    local buy=fm and fm:FindFirstChild("Buy")
    if buy then
        S.fuseBusy = true
        fireClick(buy)
        task.wait(3)  -- tempo per completare il fuse lato server
        S.fuseBusy = false
    end
    return true,"OK ("..tipo..")"
end

local function startFuse()
    if S.fuseRun then return end
    S.fuseRun=true
    task.spawn(function()
        while S.fuseRun and S.fuseOn do
            local ok,res = doFuse()
            if ok then S.ok=S.ok+1 S.est=math.max(0,S.est-3) else S.fail=S.fail+1 end
            if U.status then U.status.Text=string.format("FUSE | OK:%d FAIL:%d | %s",S.ok,S.fail,res or "-") end
            refreshCounters()
            task.wait(1.0)
        end
        S.fuseRun=false
    end)
end

local function childCount(d)
    local n = 0
    for _, c in ipairs(d:GetChildren()) do
        if not c.ClassName:find("^UI") and c.Name ~= "Template" then n = n + 1 end
    end
    return n
end

local function readInventoryFolder()
    local f = plr:FindFirstChild("Inventory")
    if not f then return nil end
    return childCount(f)
end
local invReader = readInventoryFolder

local function startRoll()
    if S.rollRun then return end
    S.rollRun = true
    task.spawn(function()
        local failStreak = 0
        local function syncReal()
            local r = invReader()
            if r then S.est = r S.synced = true end
        end
        syncReal()
        log("[inv] parto da", S.est, "animali")
        while S.rollOn do
            while S.fuseBusy do task.wait(0.1) end
            syncReal()
            local c = S.est
            S.total = c
            if c >= MAX then
                S.autoStopped = true
                log("[roll] STOP automatico a", c, "(riparte a", RESUME, ")")
                if U.rollStatus then U.rollStatus.Text = string.format("ROLL | OFF (inv %d/%d) | riparte a %d", c, MAX, RESUME) end
                if U.setRoll then U.setRoll(false) else S.rollOn = false end
                break
            end
            local wait_t = ROLL_DELAY
            local rf = getRFRoll()
            if not rf then
                log("[roll] RF_RollAnimal non trovato")
                wait_t = 2
            else
                local t0 = os.clock()
                local ok, res = pcall(rf.InvokeServer, rf)
                if ok and res ~= false then
                    S.rolls = S.rolls + 1
                    failStreak = 0
                    if type(res) == "table" then
                        if res.AutoDeleted ~= true then S.est = S.est + 1 end
                        log("[roll]", tostring(res.Name), tostring(res.Rarity), "del="..tostring(res.AutoDeleted))
                    else log("[roll] RF_RollAnimal ->", res) end
                else
                    S.rollFail = S.rollFail + 1
                    failStreak = failStreak + 1
                    log("[roll] ERRORE ->", res)
                end
                local penalty = failStreak > 0 and math.min(BACKOFF_MAX, 0.5 * 2 ^ failStreak) or 0
                wait_t = math.max(0.05, ROLL_DELAY - (os.clock() - t0)) + penalty
            end
            if U.rollStatus then U.rollStatus.Text = string.format("ROLL | ON | Inv:%d/%d | ok:%d err:%d", S.est, MAX, S.rolls, S.rollFail) end
            S.total = S.est
            refreshCounters()
            task.wait(wait_t)
        end
        S.rollRun = false
    end)
end

local function startWatch()
    task.spawn(function()
        while U.sg and U.sg.Parent do
            task.wait(1)
            if S.autoStopped and not S.claiming and not S.rollOn and not S.rollRun then
                local r = invReader()
                if r then S.est = r end
                S.total = S.est
                refreshCounters()
                if S.est <= RESUME then
                    S.autoStopped = false
                    log("[roll] RIPARTE automatico a", S.est)
                    if U.setRoll then U.setRoll(true) end
                end
            end
        end
    end)
end

local function forzaAutoOn(reason)
    local changes = {}
    if not S.fuseOn then
        S.fuseOn = true
        if U.fuseBtn then U.fuseBtn.Text = "FUSE: ON" U.fuseBtn.BackgroundColor3 = T.GREEN end
        if not S.fuseRun then startFuse() end
        changes[#changes+1] = "FUSE"
    end
    if not S.rollOn then
        S.rollOn = true
        if U.rollBtn then U.rollBtn.Text = "ROLL: ON" U.rollBtn.BackgroundColor3 = T.ORANGE end
        if not S.rollRun then startRoll() end
        changes[#changes+1] = "ROLL"
    end
    if S.autoStopped then
        local r = invReader()
        if r then S.est = r end
        S.total = S.est
        refreshCounters()
        if S.est <= RESUME then
            S.autoStopped = false
            changes[#changes+1] = "roll-riavvio(inv="..S.est..")"
        end
    end
    if #changes > 0 and reason then log("["..reason.."] forzato: "..table.concat(changes, ", ")) end
end

local function doReset()
    logs = {} _lastLogUI = -1e9
    S.ok=0 S.fail=0 S.secret=0 S.og=0 S.rolls=0 S.rollFail=0
    S.seenS={} S.seenO={}
    for _,v in ipairs(OGS) do S.ogMap[v[1]]=0 end
    local r = invReader()
    if r then S.est = r S.synced = true end
    S.total = S.est
    _lastC.secret=-1 _lastC.og=-1 _lastC.total=-1
    _lastOG = {}
    updateOGUI() refreshCounters()
    if U.status then U.status.Text = "FUSE | OK:0 FAIL:0 | reset statistiche" end
    log("[reset] statistiche azzerate; FUSE="..tostring(S.fuseOn).." ROLL="..tostring(S.rollOn).." inv="..S.est)
end

local function startReset()
    task.spawn(function()
        while true do
            task.wait(RESET_T)
            if not (U.sg and U.sg.Parent) then break end
            pcall(function()
                local r = invReader()
                if r then S.est = r S.synced = true S.total = r refreshCounters() end
            end)
        end
    end)
end

local function aggiornaTimerClaim()
    if U.claimTimerLbl then
        U.claimTimerLbl.Text = claimTimer.attivo and ("CLAIM tra: " .. claimTimer.rimanente .. "s") or "CLAIM: pronto"
    end
    if U.claimBar then
        local fraz = math.clamp(claimTimer.attivo and (claimTimer.rimanente / CLAIM_DELAY) or 0, 0, 1)
        U.claimBar.Size = UDim2.new(fraz, 0, 1, 0)
        U.claimBar.BackgroundColor3 = fraz > 0.5 and T.GREEN or (fraz > 0.25 and T.ORANGE or T.RED)
    end
end

local function StartClaimLoop()
    if claimTimer.attivo then
        claimTimer.attivo = false
        if U.claimBtn then U.claimBtn.Text = "AVVIA CLAIM" U.claimBtn.BackgroundColor3 = T.ORANGE end
        log("[claim] stop richiesto")
        return
    end
    claimTimer.attivo = true
    claimTimer.rimanente = CLAIM_DELAY
    if U.claimBtn then U.claimBtn.Text = "STOP CLAIM" U.claimBtn.BackgroundColor3 = T.RED end
    aggiornaTimerClaim()
    log("[claim] LOOP avviato ("..CLAIM_DELAY.."s)")
    forzaAutoOn("claim-start")
    claimTimer.giro = (claimTimer.giro or 0) + 1
    local mio = claimTimer.giro
    local function valido() return claimTimer.attivo and claimTimer.giro == mio end
    task.spawn(function()
        while valido() do
            for i = CLAIM_DELAY, 1, -1 do
                if not valido() then break end
                claimTimer.rimanente = i
                aggiornaTimerClaim()
                task.wait(1)
            end
            if not valido() then break end
            claimTimer.rimanente = 0
            aggiornaTimerClaim()
            local wasFuse, wasRoll = S.fuseOn, S.rollOn
            S.claiming = true
            S.fuseOn = false S.rollOn = false
            local t0 = os.clock()
            while (S.fuseRun or S.rollRun) and os.clock() - t0 < 5 do task.wait(0.1) end
            if not getFM() then openFM() task.wait(0.5) end
            local ok = claimFuseMachine()
            log(ok and "[claim] SUCCESSO" or "[claim] FALLITO")
            task.wait(0.5)
            S.fuseOn = wasFuse S.rollOn = wasRoll
            S.claiming = false
            if S.fuseOn and not S.fuseRun then startFuse() end
            if S.rollOn and not S.rollRun then startRoll() end
            if U.fuseBtn then
                U.fuseBtn.Text = S.fuseOn and "FUSE: ON" or "FUSE: OFF"
                U.fuseBtn.BackgroundColor3 = S.fuseOn and T.GREEN or T.BTN
            end
            if U.rollBtn then
                U.rollBtn.Text = S.rollOn and "ROLL: ON" or "ROLL: OFF"
                U.rollBtn.BackgroundColor3 = S.rollOn and T.ORANGE or T.BTN
            end
            task.wait(CLAIM_GAP)
        end
        if claimTimer.giro ~= mio then return end
        claimTimer.attivo = false
        claimTimer.rimanente = 0
        if U.claimBtn then U.claimBtn.Text = "AVVIA CLAIM" U.claimBtn.BackgroundColor3 = T.ORANGE end
        aggiornaTimerClaim()
    end)
end

-- ============================================================
-- GUI
-- ============================================================
local UIS = game:GetService("UserInputService")

local W, H, HEAD = 380, 663, 44       -- H aumentato per 3 voci OG in più
local SCALE_MIN, SCALE_MAX = 0.4, 1.6

local TS = game:GetService("TweenService")
local rgb = Color3.fromRGB

T.BG, T.TITLE, T.BTN      = rgb(68,53,106), rgb(76,60,118), rgb(92,74,142)
T.LBL_BG, T.DEBUG_BG      = rgb(58,45,94),  rgb(34,26,58)
T.ACCENT, T.GREEN         = rgb(0,234,255), rgb(16,200,125)
T.ORANGE, T.RED           = rgb(255,150,30), rgb(242,60,105)
T.WHITE                   = rgb(240,246,255)

local function tween(o, t, props, stile)
    local tw = TS:Create(o, TweenInfo.new(t, stile or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
    tw:Play()
    return tw
end

local function sfuma(obj, a, b, rot)
    local gr = Instance.new("UIGradient")
    gr.Color = ColorSequence.new(a, b) gr.Rotation = rot or 90 gr.Parent = obj
    return gr
end

local function contenitore()
    if gethui then
        local ok, h = pcall(gethui)
        if ok and h then return h end
    end
    local ok, cg = pcall(function()
        local c = game:GetService("CoreGui")
        local prova = Instance.new("Folder") prova.Parent = c prova:Destroy()
        return c
    end)
    if ok and cg then return cg end
    return plr:WaitForChild("PlayerGui")
end

local function isPress(i)
    return i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch
end

local function round(obj, r)
    local c = Instance.new("UICorner") c.CornerRadius = UDim.new(0, r or 12) c.Parent = obj
end

local function stroke(obj, color, trasp)
    local s = Instance.new("UIStroke") s.Color = color or T.ACCENT s.Thickness = 1.5
    s.Transparency = trasp or 0.6
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border s.Parent = obj
end

local function box(parent, x, y, w, h, color)
    local f = Instance.new("Frame")
    f.Position = UDim2.new(0,x,0,y) f.Size = UDim2.new(0,w,0,h)
    f.BackgroundColor3 = color f.BorderSizePixel = 0 f.Parent = parent
    return f
end

local function mkBtn(parent, x, y, w, h, text, bg)
    local holder = box(parent, x, y, w, h, T.BG)
    holder.BackgroundTransparency = 1

    local shadow = box(holder, 0, 4, w, h-4, T.BG)
    round(shadow, 14)

    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0,w,0,h-4) b.BackgroundColor3 = bg or T.BTN b.BorderSizePixel = 0
    b.AutoButtonColor = false b.Text = text b.TextColor3 = T.WHITE
    b.Font = Enum.Font.GothamBold b.TextSize = 13 b.Parent = holder
    round(b, 14)
    stroke(b, Color3.new(1,1,1), 0.75)

    sfuma(b, Color3.new(1,1,1), rgb(165,165,185))
    b.TextStrokeTransparency = 0.7
    local zoom = Instance.new("UIScale") zoom.Parent = b
    b.MouseEnter:Connect(function() tween(zoom, 0.12, {Scale=1.03}) end)
    b.MouseLeave:Connect(function() tween(zoom, 0.12, {Scale=1}) end)

    local function tinta()
        local c = b.BackgroundColor3
        shadow.BackgroundColor3 = Color3.new(c.R*0.5, c.G*0.5, c.B*0.5)
    end
    b:GetPropertyChangedSignal("BackgroundColor3"):Connect(tinta)
    tinta()

    local function su() b.Position = UDim2.new(0,0,0,0) end
    b.InputBegan:Connect(function(i) if isPress(i) then b.Position = UDim2.new(0,0,0,3) end end)
    b.InputEnded:Connect(function(i) if isPress(i) then su() end end)
    b.MouseLeave:Connect(su)
    return b
end

local function mkLbl(parent, x, y, w, h, text, fg, bg)
    local l = Instance.new("TextLabel")
    l.Position = UDim2.new(0,x,0,y) l.Size = UDim2.new(0,w,0,h)
    l.BackgroundColor3 = bg or T.LBL_BG l.BorderSizePixel = 0
    l.Text = text l.TextColor3 = fg or T.WHITE l.Font = Enum.Font.GothamBold l.TextSize = 12
    round(l, 12)
    l.Parent = parent
    return l
end

local function mkBox(parent, x, y, w, h, hint)
    local t = Instance.new("TextBox")
    t.Position = UDim2.new(0,x,0,y) t.Size = UDim2.new(0,w,0,h)
    t.BackgroundColor3 = Color3.fromRGB(10,25,32) t.BorderSizePixel = 0
    t.PlaceholderText = hint or "" t.Text = ""
    t.TextColor3 = T.WHITE t.PlaceholderColor3 = Color3.fromRGB(120,150,160)
    t.Font = Enum.Font.GothamBold t.TextSize = 13 t.ClearTextOnFocus = false
    round(t, 10) stroke(t)
    t.Parent = parent
    return t
end

local function buildUI()
    local pg = contenitore()
    for _,dove in ipairs({pg, plr:WaitForChild("PlayerGui")}) do
        for _,nome in ipairs({"CyanFuseTool","DarkoFuse"}) do
            local old = dove:FindFirstChild(nome) if old then old:Destroy() end
        end
    end
    local sg = Instance.new("ScreenGui")
    sg.Name = "DarkoFuse" sg.ResetOnSpawn = false sg.DisplayOrder = 999
    sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    sg.Parent = pg U.sg = sg

    local f = box(sg, 20, 20, W, H, Color3.new(1,1,1))
    f.Active = true f.ClipsDescendants = true
    round(f, 22)
    sfuma(f, rgb(92,72,140), rgb(52,40,88), 115)
    local bordo = Instance.new("UIStroke")
    bordo.Thickness = 2.5 bordo.Color = Color3.new(1,1,1) bordo.Parent = f
    local giro = sfuma(bordo, T.ACCENT, T.ACCENT, 0)
    giro.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, T.ACCENT),
        ColorSequenceKeypoint.new(0.5, rgb(170,80,255)),
        ColorSequenceKeypoint.new(1, rgb(255,70,170)),
    })
    TS:Create(giro, TweenInfo.new(4, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), {Rotation=360}):Play()
    local scale = Instance.new("UIScale") scale.Parent = f

    -- ===== BARRA TITOLO =====
    local head = box(f, 0, 0, W, HEAD, T.TITLE)
    head.Active = true head.BackgroundTransparency = 1
    local riga = box(f, 14, HEAD+1, W-28, 2, Color3.new(1,1,1))
    sfuma(riga, T.ACCENT, rgb(255,70,170), 0)

    local title = mkLbl(head, 14, 0, 176, HEAD, "⚡ DARKO FUSE")
    title.BackgroundTransparency = 1 title.TextSize = 15
    title.TextXAlignment = Enum.TextXAlignment.Left

    local pctB   = mkBtn(head, 270, 6, 62, 34, "100%", T.BTN)
    local hideB  = mkBtn(head, 338, 6, 34, 34, "▼", T.RED)

    -- ===== GRANDEZZA E POSIZIONE =====
    local ridotta, manuale = false, false

    local function schermo()
        local s = sg.AbsoluteSize
        if s.X < 100 or s.Y < 100 then
            local cam = workspace.CurrentCamera
            s = cam and cam.ViewportSize or Vector2.new(800,600)
        end
        return s
    end

    local function tieniDentro(x, y)
        local s = schermo()
        local maxX = math.max(0, s.X - W*scale.Scale)
        local maxY = math.max(0, s.Y - HEAD*scale.Scale)
        f.Position = UDim2.new(0, math.clamp(x, 0, maxX), 0, math.clamp(y, 0, maxY))
    end

    local function setScale(v)
        scale.Scale = math.clamp(v, SCALE_MIN, SCALE_MAX)
        pctB.Text = math.floor(scale.Scale*100 + 0.5).."%"
        tieniDentro(f.Position.X.Offset, f.Position.Y.Offset)
    end

    local function adatta()
        manuale = false
        local s = schermo()
        setScale(math.min(1, (s.X-20)/W, (s.Y-20)/H))
        tieniDentro(10, 10)
    end

    pctB.MouseButton1Click:Connect(adatta)
    hideB.MouseButton1Click:Connect(function()
        ridotta = not ridotta
        tween(f, 0.25, {Size = UDim2.new(0, W, 0, ridotta and HEAD or H)})
        hideB.Text = ridotta and "▲" or "▼"
    end)
    sg:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
        if manuale then setScale(scale.Scale) else adatta() end
    end)

    local freccia = Instance.new("TextButton")
    freccia.Position = UDim2.new(0, W-52, 0, H-38) freccia.Size = UDim2.new(0,40,0,32)
    freccia.BackgroundColor3 = T.ACCENT freccia.BorderSizePixel = 0 freccia.AutoButtonColor = false
    freccia.Text = ""
    freccia.Parent = f
    round(freccia, 10)
    local function barra(x, y, w, h) return box(freccia, x, y, w, h, T.BG) end
    barra(12, 8, 11, 3)  barra(12, 8, 3, 11)
    barra(17, 21, 11, 3) barra(25, 13, 3, 11)
    local asta = barra(0, 0, 20, 3)
    asta.AnchorPoint = Vector2.new(0.5, 0.5) asta.Position = UDim2.new(0,20,0,16) asta.Rotation = 45
    local aiuto = mkLbl(f, 12, H-36, 302, 28, "Trascina la freccia per la grandezza", Color3.fromRGB(205,190,245))
    aiuto.BackgroundTransparency = 1 aiuto.TextSize = 11 aiuto.TextXAlignment = Enum.TextXAlignment.Right

    local drag, modo, dragStart, startPos, startScale = nil, nil, nil, nil, nil
    local function inizia(i, m)
        if isPress(i) then drag=i modo=m dragStart=i.Position startPos=f.Position startScale=scale.Scale end
    end
    head.InputBegan:Connect(function(i) inizia(i, "sposta") end)
    freccia.InputBegan:Connect(function(i) inizia(i, "misura") end)
    local c1 = UIS.InputChanged:Connect(function(i)
        if not drag then return end
        if i~=drag and i.UserInputType~=Enum.UserInputType.MouseMovement then return end
        local d = i.Position - dragStart
        if modo == "sposta" then
            tieniDentro(startPos.X.Offset + d.X, startPos.Y.Offset + d.Y)
        else
            manuale = true
            setScale(startScale + (d.X*W + d.Y*H) / (W*W + H*H))
        end
    end)
    local c2 = UIS.InputEnded:Connect(function(i)
        if drag and isPress(i) then drag=nil end
    end)
    sg.Destroying:Connect(function() c1:Disconnect() c2:Disconnect() end)

    -- ===== CONTENUTO =====
    local tF = mkBtn(f, 12, 52, 174, 46, "FUSE: OFF")
    local tR = mkBtn(f, 194, 52, 174, 46, "ROLL: OFF")
    U.fuseBtn = tF U.rollBtn = tR
    for _,b in ipairs({tF, tR}) do
        b.TextSize = 16 b.Font = Enum.Font.GothamBlack
        local dot = box(b, 14, 16, 10, 10, T.RED) round(dot, 5)
        b:GetPropertyChangedSignal("Text"):Connect(function()
            dot.BackgroundColor3 = b.Text:find("ON$") and T.WHITE or T.RED
        end)
    end

    local function specchio(mostra)
        local l = Instance.new("TextLabel") l.Visible = false l.Text = "" l.Parent = f
        l:GetPropertyChangedSignal("Text"):Connect(function() mostra(l.Text) end)
        return l
    end

    local function scheda(x, nome, colore, fondo)
        local c = box(f, x, 106, 114, 52, fondo)
        round(c, 14) stroke(c, colore, 0.55)
        local t = mkLbl(c, 0, 5, 114, 15, nome, colore) t.BackgroundTransparency = 1 t.TextSize = 10
        local n = mkLbl(c, 0, 20, 114, 28, "0", T.WHITE) n.BackgroundTransparency = 1 n.TextSize = 24
        n.Font = Enum.Font.GothamBlack
        return n
    end
    local nSecret = scheda(12,  "💎 SECRET", rgb(255,100,160), rgb(48,22,48))
    local nOG     = scheda(133, "👑 OG",     rgb(255,210,70),  rgb(50,38,22))
    local nInv    = scheda(254, "🎒 ANIMALI", T.ACCENT,        rgb(14,40,58))
    U.secretL = specchio(function(s) nSecret.Text = s:match("%d+") or "0" end)
    U.ogL     = specchio(function(s) nOG.Text = s:match("%d+") or "0" end)

    local pista = box(f, 12, 164, 356, 8, T.DEBUG_BG) round(pista, 4)
    local riemp = box(pista, 0, 0, 0, 8, Color3.new(1,1,1)) round(riemp, 4)
    local tinta = sfuma(riemp, T.ACCENT, rgb(150,90,255), 0)
    U.totalL = specchio(function(s)
        local n = tonumber(s:match("(%d+)/")) or 0
        nInv.Text = tostring(n)
        tween(riemp, 0.4, {Size = UDim2.new(math.clamp(n/MAX, 0, 1), 0, 1, 0)})
        tinta.Color = n >= RESUME and ColorSequence.new(T.ORANGE, T.RED)
            or ColorSequence.new(T.ACCENT, rgb(150,90,255))
    end)

    -- ===== GRIGLIA OG (ora 9 voci = 3 righe) =====
    for i,v in ipairs(OGS) do
        local col, row = (i-1)%3, math.floor((i-1)/3)
        local lbl = mkLbl(f, 12+col*120, 180+row*29, 116, 25, v[2]..": 0", Color3.fromRGB(110,130,140), Color3.fromRGB(20,40,48))
        lbl.TextSize = 11 ogU[v[1]] = lbl
        local orlo = Instance.new("UIStroke")
        orlo.Color = rgb(255,210,70) orlo.Thickness = 1.5 orlo.Transparency = 1
        orlo.ApplyStrokeMode = Enum.ApplyStrokeMode.Border orlo.Parent = lbl
        lbl:GetPropertyChangedSignal("Text"):Connect(function()
            orlo.Transparency = (lbl.Text:match(": 0$") and 1) or 0
        end)
    end

    -- ===== STATO (spostato in giù di 29px per la 3a riga OG) =====
    U.status = mkLbl(f, 12, 269, 356, 27, "FUSE: pronto.", T.WHITE, T.DEBUG_BG)
    U.rollStatus = mkLbl(f, 12, 301, 356, 27, "ROLL: pronto.", T.WHITE, T.DEBUG_BG)
    for _,l in ipairs({U.status, U.rollStatus}) do
        l.TextSize = 11 l.Font = Enum.Font.Gotham l.TextTruncate = Enum.TextTruncate.AtEnd
    end

    U.logL = mkLbl(f, 12, 334, 356, 110, "🔒 Log protetti da password", Color3.fromRGB(170,210,220), T.DEBUG_BG)
    U.logL.TextSize = 11 U.logL.Font = Enum.Font.Gotham

    local tBtn = mkBtn(f, 12, 452, 114, 38, "TEST COUNT", Color3.fromRGB(140,60,200))
    local rBtn = mkBtn(f, 133, 452, 114, 38, "RESET ORA", T.RED)
    local lBtn = mkBtn(f, 254, 452, 114, 38, "🔓 LOG", Color3.fromRGB(180,140,60))

    local ib = mkBox(f, 12, 496, 356, 32, "Inventario attuale (es. 120) + Invio")
    ib.FocusLost:Connect(function()
        local n = tonumber(ib.Text)
        if n then S.est=math.floor(n) S.total=S.est S.synced=true _lastC.total=-1 refreshCounters() ib.Text="" end
    end)

    U.claimTimerLbl = mkLbl(f, 12, 534, 356, 25, "CLAIM: pronto", Color3.fromRGB(255,220,80), Color3.fromRGB(45,40,25))
    local barCont = box(f, 12, 564, 356, 8, Color3.fromRGB(30,55,65)) round(barCont, 4)
    U.claimBar = box(barCont, 0, 0, 0, 0, T.GREEN) round(U.claimBar, 4)
    U.claimBar.Size = UDim2.new(0,0,1,0)

    U.claimBtn = mkBtn(f, 12, 579, 356, 44, "AVVIA CLAIM", T.ORANGE)
    U.claimBtn.MouseButton1Click:Connect(StartClaimLoop)

    -- ===== POPUP =====
    local overlay
    local function closePopup()
        if overlay then overlay:Destroy() overlay = nil end
    end

    local function popup(domanda, hint)
        closePopup()
        overlay = Instance.new("TextButton")
        overlay.Position = UDim2.new(0,0,0,HEAD) overlay.Size = UDim2.new(0,W,0,H-HEAD)
        overlay.BackgroundColor3 = Color3.new(0,0,0) overlay.BackgroundTransparency = 0.4
        overlay.Text = "" overlay.AutoButtonColor = false overlay.BorderSizePixel = 0
        overlay.ZIndex = 10 overlay.Parent = f
        round(overlay, 18)

        local m = box(overlay, 20, 150, W-40, 156, Color3.fromRGB(18,42,52))
        round(m, 16) stroke(m)
        mkLbl(m, 12, 10, W-64, 34, domanda, T.WHITE, T.TITLE)
        return m, mkBox(m, 12, 54, W-64, 36, hint)
    end

    U.askPassword = function()
        local m, pwd = popup("Password per sbloccare i log", "Password...")
        local okb = mkBtn(m, 12, 102, 154, 42, "SBLOCCA", T.GREEN)
        local cnb = mkBtn(m, 174, 102, 154, 42, "ANNULLA", T.RED)

        local function verify()
            if pwd.Text ~= DEBUG_PASSWORD then
                pwd.Text = "" pwd.PlaceholderText = "Password errata!"
                return
            end
            U.debugUnlocked = true
            U.logL.TextXAlignment = Enum.TextXAlignment.Left
            U.logL.TextYAlignment = Enum.TextYAlignment.Bottom
            U.logL.TextSize = 9
            U.logL.Font = Enum.Font.Code
            U.logL.TextColor3 = Color3.fromRGB(150,230,220)
            U.logL.TextTruncate = Enum.TextTruncate.AtEnd
            lBtn.Text = "📋 COPIA"
            lBtn.BackgroundColor3 = T.GREEN
            closePopup()
            _lastLogUI = -1e9
            log("[debug] Log sbloccati con successo")
        end

        okb.MouseButton1Click:Connect(verify)
        cnb.MouseButton1Click:Connect(closePopup)
        pwd.FocusLost:Connect(function(enter) if enter then verify() end end)
    end

    U.askInv = function()
        local m, inv = popup("Quanti animali hai?", "es. 120")
        local okb = mkBtn(m, 12, 102, W-64, 42, "CONFERMA", T.GREEN)
        local function confirm()
            local n = tonumber(inv.Text)
            if n and n >= 0 then
                S.est = math.floor(n) S.total = S.est S.synced = true
                _lastC.total=-1 refreshCounters() closePopup()
            end
        end
        okb.MouseButton1Click:Connect(confirm)
        inv.FocusLost:Connect(function(enter) if enter then confirm() end end)
    end

    lBtn.MouseButton1Click:Connect(function()
        if U.debugUnlocked then
            if setclipboard then setclipboard(table.concat(logs,"\n")) log("log copiato negli appunti") end
            return
        end
        U.askPassword()
    end)

    tF.MouseButton1Click:Connect(function()
        S.fuseOn = not S.fuseOn
        if S.fuseOn then tF.Text="FUSE: ON" tF.BackgroundColor3=T.GREEN startFuse()
        else tF.Text="FUSE: OFF" tF.BackgroundColor3=T.BTN end
    end)

    U.setRoll = function(on)
        S.rollOn = on
        if on then tR.Text="ROLL: ON" tR.BackgroundColor3=T.ORANGE startRoll()
        else tR.Text="ROLL: OFF" tR.BackgroundColor3=T.BTN end
    end

    tR.MouseButton1Click:Connect(function()
        if not S.synced and not S.rollOn then U.askInv() return end
        S.autoStopped=false U.setRoll(not S.rollOn)
    end)

    tBtn.MouseButton1Click:Connect(function()
        local real = readInv() log("=== TEST ===", "est:", S.est, "picker:", real or "n/d")
        _lastC.secret=-1 _lastC.og=-1 _lastC.total=-1 refreshCounters()
    end)

    rBtn.MouseButton1Click:Connect(function() pcall(doReset) end)

    adatta()
    local finale = scale.Scale
    scale.Scale = finale*0.85
    tween(scale, 0.4, {Scale = finale}, Enum.EasingStyle.Back)
    local first = invReader()
    if first then S.est = first S.total = first S.synced = true _lastC.total=-1 else U.askInv() end
    updateOGUI() refreshCounters() aggiornaTimerClaim()
end

-- ============================================================
-- KEY
-- ============================================================
local avvia
local SEGRETO = "52bd42484cbf92462236ee2c402ce0dd"

local function creaKey(userId)
    local t = SEGRETO .. ":" .. string.format("%.0f", userId)
    local a, b = 5381, 52711
    for giro = 1, 3 do
        for i = 1, #t do
            local c = t:byte(i) + giro
            a = (a * 131 + c) % 2147483647
            b = (b * 65599 + c) % 2147483629
        end
    end
    local n = string.format("%06d%06d", a % 1000000, b % 1000000)
    return "DARKO-" .. n:sub(1,4) .. "-" .. n:sub(5,8) .. "-" .. n:sub(9,12)
end

local function verificaKey(key, userId)
    return key == creaKey(userId)
end

local function schermataKey()
    local id = plr.UserId
    local function pulisci(k) return (tostring(k or ""):gsub("%s",""):upper()) end

    local pg = contenitore()
    for _,dove in ipairs({pg, plr:FindFirstChild("PlayerGui")}) do
        for _,nome in ipairs({"DarkoKey","DarkoFuse","CyanFuseTool"}) do
            local old = dove:FindFirstChild(nome) if old then old:Destroy() end
        end
    end
    local sg = Instance.new("ScreenGui")
    sg.Name = "DarkoKey" sg.ResetOnSpawn = false sg.DisplayOrder = 1000
    sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling sg.Parent = pg

    local f = box(sg, 0, 0, 320, 260, Color3.fromRGB(76,60,118))
    f.AnchorPoint = Vector2.new(0.5, 0.5) f.Position = UDim2.new(0.5,0,0.5,0)
    round(f, 18) stroke(f, T.ACCENT, 0.2)

    local t = mkLbl(f, 12, 10, 296, 30, "🔑 DARKO FUSE - KEY")
    t.BackgroundTransparency = 1 t.TextSize = 15
    mkLbl(f, 12, 46, 296, 28, "Il tuo ID: "..id, T.WHITE, T.DEBUG_BG)
    local copia = mkBtn(f, 12, 80, 296, 38, "COPIA ID", T.BTN)
    local campo = mkBox(f, 12, 124, 296, 34, "Incolla qui la key")
    local entra = mkBtn(f, 12, 168, 296, 44, "ENTRA", T.GREEN)
    local msg = mkLbl(f, 12, 218, 296, 30, "Inserisci la tua key", T.WHITE, T.DEBUG_BG)
    msg.TextSize = 11 msg.TextTruncate = Enum.TextTruncate.AtEnd

    copia.MouseButton1Click:Connect(function()
        if setclipboard then setclipboard(tostring(id)) copia.Text = "ID COPIATO" end
    end)
    local fatto = false
    entra.MouseButton1Click:Connect(function()
        if fatto then return end
        local k = pulisci(campo.Text)
        if not verificaKey(k, id) then
            msg.Text = "Key non valida per questo account"
            campo.Text = "" campo.PlaceholderText = "Incolla qui la key"
            return
        end
        fatto = true
        sg:Destroy()
        avvia()
    end)
end

avvia = function()
    buildUI()
    startReset()
    startWatch()
    log("GUI pronta. Debug protetto da password.")
    log("Nessun invio esterno: script 100% locale.")
end

schermataKey()
