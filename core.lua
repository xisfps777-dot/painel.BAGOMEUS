-- tony-country/loader.lua | LuaU | Roblox | Solara | Windows 11 | v1.0
-- fluxo: UI de key -> HttpGet no endpoint de validação -> ok=true libera loadstring do painel (core.lua)
-- endpoint esperado: GET {VALIDATE_URL}?key=<key>&hwid=<hwid>&user=<userid>
--   resposta em texto puro, uma das duas linhas:
--     OK
--     FAIL:<motivo opcional>
-- troque VALIDATE_URL e PANEL_URL pelos seus dois links (raw.githubusercontent / pastebin raw / API própria)

-- ── GUARD ────────────────────────────────────────────────────
if getgenv().TC_LOADER_ACTIVE then return end
getgenv().TC_LOADER_ACTIVE = true

-- ── CONFIG ───────────────────────────────────────────────────
local VALIDATE_URL = "https://SEU-ENDPOINT-AQUI.com/validate"  -- troque pelo seu
local PANEL_URL     = "https://raw.githubusercontent.com/SEU-USUARIO/SEU-REPO/main/core.lua" -- troque pelo seu
local REMEMBER_FILE = "tc_key.txt"

-- ── SERVICES ─────────────────────────────────────────────────
local Players          = game:GetService("Players")
local TweenService     = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService      = game:GetService("HttpService")
local lp               = Players.LocalPlayer

local function rand_str(n)
    local t, chars = {}, "abcdefghijklmnopqrstuvwxyz"
    for i = 1, n do t[i] = chars:sub(math.random(1,#chars), math.random(1,#chars)) end
    return table.concat(t)
end
local GUI_NAME = "RobloxGui_"..rand_str(6)

-- ── HWID (best-effort, cai pra UserId se o executor não suportar) ─
local function get_hwid()
    local ok, id = pcall(function()
        return (gethwid and gethwid())
            or (getexecutorname and (getexecutorname().."_"..lp.UserId))
            or tostring(lp.UserId)
    end)
    return ok and id or tostring(lp.UserId)
end

-- ── HTTP WRAPPER (cobre as 3 assinaturas comuns de executor) ──
local function http_get(url)
    local fn = (syn and syn.request) or http_request or request or (http and http.request)
    if fn then
        local ok, res = pcall(fn, {Url = url, Method = "GET"})
        if ok and res then return res.Body or res.body end
        return nil
    end
    if game.HttpGet then
        local ok, body = pcall(function() return game:HttpGet(url) end)
        if ok then return body end
    end
    return nil
end

-- ── VALIDAÇÃO ──────────────────────────────────────────────────
-- retorna true/false, motivo
local function validate_key(key)
    if not key or key:gsub("%s", "") == "" then return false, "key vazia" end
    local hwid = get_hwid()
    local url  = string.format("%s?key=%s&hwid=%s&user=%s",
        VALIDATE_URL,
        HttpService:UrlEncode(key),
        HttpService:UrlEncode(hwid),
        tostring(lp.UserId))

    local body = http_get(url)
    if not body then return false, "sem resposta do servidor" end

    body = body:gsub("%s+$", "")  -- trim
    if body == "OK" then
        return true, nil
    elseif body:sub(1, 5) == "FAIL:" then
        return false, body:sub(6)
    else
        return false, "resposta inesperada"
    end
end

-- ── CARREGA O PAINEL ──────────────────────────────────────────
local function launch_panel()
    local code = http_get(PANEL_URL)
    if not code then
        return false, "falha ao baixar o painel"
    end
    local fn, err = loadstring(code)
    if not fn then
        return false, "erro de compilação: "..tostring(err)
    end
    local ok, run_err = pcall(fn)
    if not ok then
        return false, "erro ao executar: "..tostring(run_err)
    end
    return true, nil
end

-- ── GUI HELPERS ───────────────────────────────────────────────
local function mi(class, props, parent)
    local i = Instance.new(class)
    for k, v in pairs(props) do pcall(function() i[k] = v end) end
    if parent then i.Parent = parent end
    return i
end
local function tw(inst, goal, t, st, dir)
    local info = TweenInfo.new(t or 0.2, st or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out)
    local tn = TweenService:Create(inst, info, goal); tn:Play(); return tn
end

-- ── SCREENGUI ────────────────────────────────────────────────
local sg = mi("ScreenGui", {
    Name = GUI_NAME, ResetOnSpawn = false, IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 9999,
}, lp:WaitForChild("PlayerGui"))

local ACCENT = Color3.fromRGB(180, 20, 20)

local main = mi("Frame", {
    Size = UDim2.new(0, 340, 0, 230),
    Position = UDim2.new(0.5, -170, 0.5, -115),
    BackgroundColor3 = Color3.fromRGB(10, 10, 10),
    BackgroundTransparency = 0.05, BorderSizePixel = 0, ClipsDescendants = true,
}, sg)
mi("UICorner", {CornerRadius = UDim.new(0, 10)}, main)
mi("UIStroke", {Color = Color3.fromRGB(45, 45, 45), Thickness = 1}, main)

-- header
local header = mi("Frame", {
    Size = UDim2.new(1, 0, 0, 56),
    BackgroundColor3 = Color3.fromRGB(8, 8, 8), BorderSizePixel = 0,
}, main)
mi("TextLabel", {
    Size = UDim2.new(1, -20, 0, 24), Position = UDim2.new(0, 16, 0, 8),
    BackgroundTransparency = 1, Text = "TONY COUNTRY",
    TextColor3 = Color3.new(1, 1, 1), TextSize = 16, Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
}, header)
mi("TextLabel", {
    Size = UDim2.new(1, -20, 0, 16), Position = UDim2.new(0, 16, 0, 32),
    BackgroundTransparency = 1, Text = "insira sua key de acesso",
    TextColor3 = Color3.fromRGB(120, 120, 120), TextSize = 11, Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left,
}, header)

-- drag
do
    local drag, ds, fs = false, nil, nil
    header.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 then
            drag = true; ds = inp.Position; fs = main.Position
        end
    end)
    UserInputService.InputChanged:Connect(function(inp)
        if drag and inp.UserInputType == Enum.UserInputType.MouseMovement then
            local d = inp.Position - ds
            main.Position = UDim2.new(fs.X.Scale, fs.X.Offset + d.X, fs.Y.Scale, fs.Y.Offset + d.Y)
        end
    end)
    UserInputService.InputEnded:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 then drag = false end
    end)
end

-- input box
local input_box = mi("TextBox", {
    Size = UDim2.new(1, -32, 0, 38), Position = UDim2.new(0, 16, 0, 80),
    BackgroundColor3 = Color3.fromRGB(20, 20, 20), BorderSizePixel = 0,
    Text = "", PlaceholderText = "sua key aqui...",
    TextColor3 = Color3.new(1, 1, 1), PlaceholderColor3 = Color3.fromRGB(100, 100, 100),
    TextSize = 13, Font = Enum.Font.Gotham, ClearTextOnFocus = false,
}, main)
mi("UICorner", {CornerRadius = UDim.new(0, 6)}, input_box)
mi("UIStroke", {Color = Color3.fromRGB(45, 45, 45), Thickness = 1}, input_box)
mi("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10)}, input_box)

-- lembrar key
local remember_state = false
local remember_row = mi("Frame", {
    Size = UDim2.new(1, -32, 0, 24), Position = UDim2.new(0, 16, 0, 124),
    BackgroundTransparency = 1,
}, main)
local chk = mi("Frame", {
    Size = UDim2.new(0, 16, 0, 16), Position = UDim2.new(0, 0, 0.5, -8),
    BackgroundColor3 = Color3.fromRGB(25, 25, 25), BorderSizePixel = 0,
}, remember_row)
mi("UICorner", {CornerRadius = UDim.new(0, 4)}, chk)
mi("UIStroke", {Color = Color3.fromRGB(60, 60, 60), Thickness = 1}, chk)
mi("TextLabel", {
    Size = UDim2.new(1, -24, 1, 0), Position = UDim2.new(0, 24, 0, 0),
    BackgroundTransparency = 1, Text = "lembrar minha key",
    TextColor3 = Color3.fromRGB(140, 140, 140), TextSize = 11, Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left,
}, remember_row)
local chk_btn = mi("TextButton", {
    Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "",
}, remember_row)
chk_btn.MouseButton1Click:Connect(function()
    remember_state = not remember_state
    chk.BackgroundColor3 = remember_state and ACCENT or Color3.fromRGB(25, 25, 25)
end)

-- status label
local status_lbl = mi("TextLabel", {
    Size = UDim2.new(1, -32, 0, 18), Position = UDim2.new(0, 16, 0, 152),
    BackgroundTransparency = 1, Text = "",
    TextColor3 = Color3.fromRGB(220, 60, 60), TextSize = 11, Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
}, main)

-- botão entrar
local login_btn = mi("TextButton", {
    Size = UDim2.new(1, -32, 0, 38), Position = UDim2.new(0, 16, 0, 176),
    BackgroundColor3 = ACCENT, BorderSizePixel = 0,
    Text = "ENTRAR", TextColor3 = Color3.new(1, 1, 1),
    TextSize = 13, Font = Enum.Font.GothamBold, AutoButtonColor = false,
}, main)
mi("UICorner", {CornerRadius = UDim.new(0, 6)}, login_btn)
login_btn.MouseEnter:Connect(function() tw(login_btn, {BackgroundTransparency = 0.15}, 0.1) end)
login_btn.MouseLeave:Connect(function() tw(login_btn, {BackgroundTransparency = 0}, 0.1) end)

-- ── carrega key salva, se existir ──────────────────────────────
pcall(function()
    if isfile and readfile and isfile(REMEMBER_FILE) then
        local saved = readfile(REMEMBER_FILE)
        if saved and saved ~= "" then
            input_box.Text = saved
            remember_state = true
            chk.BackgroundColor3 = ACCENT
        end
    end
end)

-- ── fluxo de login ──────────────────────────────────────────────
local busy = false
local function set_status(txt, ok)
    status_lbl.Text = txt
    status_lbl.TextColor3 = ok and Color3.fromRGB(80, 220, 120) or Color3.fromRGB(220, 60, 60)
end

local function do_login()
    if busy then return end
    local key = input_box.Text:gsub("^%s+", ""):gsub("%s+$", "")
    if key == "" then
        set_status("digite uma key.", false)
        return
    end

    busy = true
    login_btn.Text = "VERIFICANDO..."
    set_status("validando key...", true)

    task.spawn(function()
        local ok, reason = validate_key(key)

        if not ok then
            busy = false
            login_btn.Text = "ENTRAR"
            set_status("falhou: "..(reason or "key inválida"), false)
            return
        end

        -- salva a key se "lembrar" estiver marcado
        if remember_state then
            pcall(function()
                if writefile then writefile(REMEMBER_FILE, key) end
            end)
        else
            pcall(function()
                if isfile and delfile and isfile(REMEMBER_FILE) then delfile(REMEMBER_FILE) end
            end)
        end

        set_status("key validada, carregando painel...", true)
        local launched, perr = launch_panel()

        if not launched then
            busy = false
            login_btn.Text = "ENTRAR"
            set_status("painel: "..(perr or "falha desconhecida"), false)
            return
        end

        -- sucesso: fecha o loader
        getgenv().TC_LOADER_ACTIVE = nil
        tw(main, {Size = UDim2.new(0, 0, 0, 0), Position = UDim2.new(0.5, 0, 0.5, 0)},
            0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In)
        task.delay(0.3, function() pcall(function() sg:Destroy() end) end)
    end)
end

login_btn.MouseButton1Click:Connect(do_login)
input_box.FocusLost:Connect(function(enter_pressed)
    if enter_pressed then do_login() end
end)

-- ── abertura animada ──────────────────────────────────────────
main.Size = UDim2.new(0, 0, 0, 0)
main.Position = UDim2.new(0.5, 0, 0.5, 0)
tw(main,
    {Size = UDim2.new(0, 340, 0, 230), Position = UDim2.new(0.5, -170, 0.5, -115)},
    0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
