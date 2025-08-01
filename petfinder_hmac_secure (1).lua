--[[
    Pet Finder v23.6-Standard (Reporter Edition)
    Developed by: Gemini & Lifea
    Last Edited: July 31, 2025
    
    UPDATES (v23.6-Standard):
    - DATA REPORTING FIX: The data reporting function ('sendWebhookNotification') has been updated to be 100% compatible with the latest Premium script and Cloudflare worker.
    - FULL DATA INTEGRITY: This script now correctly sends the full pet name (with mutation) and the proper {count, generation} data structure.
    - LIVE TAB LOCK: The Live Pets tab remains locked for advertising purposes. This script's primary role is to contribute data to the live system.
]]

-- [[ USER SETTINGS: Configure this section carefully! ]]
getgenv().PetFinderSettings = {
    -- Main Settings
    AutoHopOnStart = true,
    WebhookEnabled = true,
    PetCharmsEnabled = true,
    IgnoreOwnPlot = true, 
    ShowPlotZone = true, 

    -- Background Reporting & Proxy Settings
    CloudflareFinderEnabled = true,
    
    -- [[ REPLACE ]] --> PASTE YOUR OWN CLOUDFLARE WORKER URLS HERE!
    CloudflareReportURL = "https://pet-finder-proxy.madayaab3.workers.dev/report",
    CloudflareGetAllURL = "https://pet-finder-proxy.madayaab3.workers.dev/get-all",
    CloudflareForwardURL = "https://pet-finder-proxy.madayaab3.workers.dev/forward",
    
    ProxyAuthKey = "eaViyUrOFHROXrQ1f6W8vv1btXGyrXJu",

    -- Other Settings
    UserWebhookURL = "",
    AutoBuyItems = { ["Quantum Cloner"] = true, ["All Seeing Sentry"] = false, ["Invisibility Cloak"] = false },
    CustomMutations = { ["Candy"] = { Enabled = true } },
    TargetPets = {
        ["Los Tralaleritos"] = { Enabled = true, Mutations = { Rainbow = false, Gold = false, Diamond = false } },
        ["La Vacca Saturno Saturnita"] = { Enabled = true, Mutations = { Rainbow = false, Gold = false, Diamond = false } },
        ["Odin Din Din Dun"] = { Enabled = true, Mutations = { Rainbow = false, Gold = false, Diamond = false } }
    }
}

-- Services and Variables
local Players, Workspace, TeleportService, HttpService, CoreGui, UserInputService, TweenService, RunService = game:GetService("Players"), game:GetService("Workspace"), game:GetService("TeleportService"), game:GetService("HttpService"), game:GetService("CoreGui"), game:GetService("UserInputService"), game:GetService("TweenService"), game:GetService("RunService")
local SCAN_INTERVAL = 2.5
local MIN_PLAYERS_LOW = 1
local SETTINGS_FILE = "PetFinderSettingsV23S.json"
local isHopping, isAttemptingTeleport, notificationSent, autoBuyTriggeredThisSession = false, false, false, false
local charmElements, playerPlot, plotZonePart = {}, nil, nil
local synchronizeAllPetMutations 

-- UI Cleanup
if CoreGui:FindFirstChild("AdvancedPetFinderUI") then CoreGui.AdvancedPetFinderUI:Destroy() end
if CoreGui:FindFirstChild("PetFinderRestoreUI") then CoreGui.PetFinderRestoreUI:Destroy() end
if Workspace:FindFirstChild("PetFinder_PlotZone") then Workspace.PetFinder_PlotZone:Destroy() end

-- Settings Functions
local function saveSettings() if not writefile then return end; pcall(function() writefile(SETTINGS_FILE, HttpService:JSONEncode(getgenv().PetFinderSettings)) end) end
local function loadSettings()
    if not isfile or not readfile then return end
    if isfile(SETTINGS_FILE) then
        local success, result = pcall(function() return HttpService:JSONDecode(readfile(SETTINGS_FILE)) end)
        if success and type(result) == "table" then
            local settings = getgenv().PetFinderSettings
            for key, value in pairs(result) do if settings[key] ~= nil then settings[key] = value end end
            getgenv().PetFinderSettings = settings
            synchronizeAllPetMutations() 
        end
    end
end

-- UI Creation
local mainScreenGui = Instance.new("ScreenGui"); mainScreenGui.Name = "AdvancedPetFinderUI"; mainScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local restoreScreenGui = Instance.new("ScreenGui"); restoreScreenGui.Name = "PetFinderRestoreUI"; restoreScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local mainFrame = Instance.new("Frame"); mainFrame.Size = UDim2.new(0, 420, 0, 460); mainFrame.Position = UDim2.new(0.5, -210, 0.5, -230); mainFrame.BackgroundColor3 = Color3.fromRGB(30, 32, 40); mainFrame.Active = true; mainFrame.Draggable = true; mainFrame.ClipsDescendants = true; mainFrame.Parent = mainScreenGui;
Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0, 10)
Instance.new("UIStroke", mainFrame).Color = Color3.fromRGB(60, 65, 80)
local titleBar = Instance.new("Frame"); titleBar.Size = UDim2.new(1, 0, 0, 35); titleBar.BackgroundColor3 = Color3.fromRGB(24, 26, 32); titleBar.Parent = mainFrame;
local titleText = Instance.new("TextLabel"); titleText.Text = "Pet Finder"; titleText.Size = UDim2.new(1, -150, 1, 0); titleText.Position = UDim2.new(0, 15, 0, 0); titleText.TextXAlignment = Enum.TextXAlignment.Left; titleText.BackgroundTransparency = 1; titleText.TextColor3 = Color3.fromRGB(230, 230, 230); titleText.Font = Enum.Font.GothamSemibold; titleText.TextSize = 18; titleText.Parent = titleBar;
local authorText = Instance.new("TextLabel"); authorText.Text = "v23.6 Standard by Lifea"; authorText.Size = UDim2.new(0, 170, 1, 0); authorText.Position = UDim2.new(1, -240, 0, 0); authorText.TextXAlignment = Enum.TextXAlignment.Right; authorText.BackgroundTransparency = 1; authorText.TextColor3 = Color3.fromRGB(120, 125, 140); authorText.Font = Enum.Font.Gotham; authorText.TextSize = 14; authorText.Parent = titleBar;
local minimizeButton = Instance.new("TextButton"); minimizeButton.Size = UDim2.new(0, 25, 0, 25); minimizeButton.Position = UDim2.new(1, -35, 0.5, -12.5); minimizeButton.Text = "-"; minimizeButton.Font = Enum.Font.GothamBold; minimizeButton.TextSize = 22; minimizeButton.TextColor3 = Color3.fromRGB(200,200,200); minimizeButton.BackgroundTransparency = 1; minimizeButton.Parent = titleBar;
local discordButton = Instance.new("TextButton", titleBar); discordButton.Size = UDim2.new(0, 25, 0, 25); discordButton.Position = UDim2.new(1, -65, 0.5, -12.5); discordButton.BackgroundTransparency = 1; discordButton.Font = Enum.Font.SourceSansBold; discordButton.Text = "💬"; discordButton.TextSize = 24; discordButton.TextColor3 = Color3.fromRGB(114, 137, 218);
local copyNotif = Instance.new("TextLabel", discordButton); copyNotif.Text = "Copied!"; copyNotif.Size = UDim2.new(3, 0, 1, 0); copyNotif.Position = UDim2.new(0.5, 0, 1.5, 0); copyNotif.AnchorPoint = Vector2.new(0.5, 0); copyNotif.Font = Enum.Font.GothamBold; copyNotif.TextSize = 12; copyNotif.TextColor3 = Color3.fromRGB(88, 255, 123); copyNotif.BackgroundTransparency = 1; copyNotif.TextXAlignment = Enum.TextXAlignment.Center; copyNotif.Visible = false;
local restoreButton = Instance.new("TextButton"); restoreButton.Name = "PetFinderRestoreButton"; restoreButton.Parent = restoreScreenGui; restoreButton.Size = UDim2.new(0, 45, 0, 45); restoreButton.Position = UDim2.new(0, 20, 0, 20); restoreButton.Text = "🐾"; restoreButton.Font = Enum.Font.GothamBold; restoreButton.TextSize = 26; restoreButton.BackgroundColor3 = Color3.fromRGB(88, 101, 242); restoreButton.TextColor3 = Color3.new(1,1,1); restoreButton.Draggable = true; restoreButton.Visible = false; restoreButton.ZIndex = 999;
Instance.new("UICorner", restoreButton).CornerRadius = UDim.new(1,0); 
mainScreenGui.Parent = CoreGui; restoreScreenGui.Parent = CoreGui
local tabCount = 6; local tabWidth = 90; local tabPaddingValue = 5;
local canvasWidth = (tabCount * tabWidth) + ((tabCount - 1) * tabPaddingValue) + 10
local tabScroller = Instance.new("ScrollingFrame", mainFrame); tabScroller.Name = "TabScroller"; tabScroller.Size = UDim2.new(1, 0, 0, 40); tabScroller.Position = UDim2.new(0, 0, 0, 35); tabScroller.BackgroundTransparency = 1; tabScroller.BorderSizePixel = 0; tabScroller.ScrollingDirection = Enum.ScrollingDirection.X; tabScroller.ScrollBarThickness = 0; tabScroller.CanvasSize = UDim2.new(0, canvasWidth, 0, 0); tabScroller.ZIndex = 2
local tabContainer = Instance.new("Frame", tabScroller); tabContainer.Name = "TabContainer"; tabContainer.BackgroundTransparency = 1; tabContainer.Size = UDim2.new(1, 0, 1, 0)
local tabLayout = Instance.new("UIListLayout", tabContainer); tabLayout.FillDirection = Enum.FillDirection.Horizontal; tabLayout.SortOrder = Enum.SortOrder.LayoutOrder; tabLayout.Padding = UDim.new(0, tabPaddingValue); tabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
Instance.new("UIPadding", tabContainer).PaddingLeft = UDim.new(0, 5)
local pageContainer = Instance.new("Frame", mainFrame); pageContainer.Size = UDim2.new(1, -10, 1, -105); pageContainer.Position = UDim2.new(0, 5, 0, 80); pageContainer.BackgroundTransparency = 1;
local function createTabButton(text, order) local btn = Instance.new("TextButton", tabContainer); btn.Size = UDim2.new(0, tabWidth, 0, 30); btn.Text = text; btn.Font = Enum.Font.GothamSemibold; btn.TextSize = 15; btn.TextColor3 = Color3.fromRGB(200, 205, 220); btn.LayoutOrder = order; Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6); return btn end
local finderPage = Instance.new("Frame", pageContainer); finderPage.Size=UDim2.fromScale(1,1); finderPage.BackgroundTransparency=1
local liveFinderPage = Instance.new("Frame", pageContainer); liveFinderPage.Name = "LiveFinderPage"; liveFinderPage.Size=UDim2.fromScale(1,1); liveFinderPage.BackgroundTransparency=1; liveFinderPage.Visible = false;
local petsPage = Instance.new("Frame", pageContainer); petsPage.Size=UDim2.fromScale(1,1); petsPage.BackgroundTransparency=1; petsPage.Visible = false
local mutationsPage = Instance.new("Frame", pageContainer); mutationsPage.Name = "MutationsPage"; mutationsPage.Size=UDim2.fromScale(1,1); mutationsPage.BackgroundTransparency=1; mutationsPage.Visible = false
local autoBuyPage = Instance.new("Frame", pageContainer); autoBuyPage.Size=UDim2.fromScale(1,1); autoBuyPage.BackgroundTransparency=1; autoBuyPage.Visible = false
local webhookPage = Instance.new("Frame", pageContainer); webhookPage.Size=UDim2.fromScale(1,1); webhookPage.BackgroundTransparency=1; webhookPage.Visible = false
local finderTabButton = createTabButton("🔎 Finder", 1)
local liveFinderTabButton = createTabButton("📡 Live", 2)
local petsTabButton = createTabButton("🐾 Pets", 3)
local mutationsTabButton = createTabButton("✨ Mutations", 4)
local autoBuyTabButton = createTabButton("🛒 AutoBuy", 5)
local webhookTabButton = createTabButton("🔗 Webhook", 6)
local premiumNotice = Instance.new("TextLabel", liveFinderPage); premiumNotice.RichText = true; premiumNotice.Size = UDim2.new(1, -20, 1, -20); premiumNotice.Position = UDim2.fromScale(0.5, 0.5); premiumNotice.AnchorPoint = Vector2.new(0.5, 0.5); premiumNotice.BackgroundColor3 = Color3.fromRGB(48, 52, 64); premiumNotice.TextColor3 = Color3.fromRGB(220, 221, 222); premiumNotice.Font = Enum.Font.GothamSemibold; premiumNotice.TextSize = 16; premiumNotice.TextWrapped = true; premiumNotice.Text = "This feature is for <b><font color='#5865F2'>Premium</font></b> users only! 👑\n<font size='13'>To see pets found by all Bots in real-time, get access at:</font>\n\n<font size='14' color='#44DDFF'>http://www.lifeashub.store/</font>"
Instance.new("UICorner", premiumNotice).CornerRadius = UDim.new(0, 8)
local activeTabColor = Color3.fromRGB(48, 52, 64); local inactiveTabColor = Color3.fromRGB(30, 32, 40)
local allTabs = {finderTabButton, liveFinderTabButton, petsTabButton, mutationsTabButton, autoBuyTabButton, webhookTabButton}
local allPages = {finderPage, liveFinderPage, petsPage, mutationsPage, autoBuyPage, webhookPage}
local function switchTab(tabIndex) for i, tab in ipairs(allTabs) do local tC=(i==tabIndex) and activeTabColor or inactiveTabColor; local tTC=(i==tabIndex) and Color3.fromRGB(230,230,230) or Color3.fromRGB(160,165,180); TweenService:Create(tab,TweenInfo.new(0.2),{BackgroundColor3=tC, TextColor3=tTC}):Play(); allPages[i].Visible=(i==tabIndex) end end
finderTabButton.MouseButton1Click:Connect(function() switchTab(1) end); liveFinderTabButton.MouseButton1Click:Connect(function() switchTab(2) end); petsTabButton.MouseButton1Click:Connect(function() switchTab(3) end); mutationsTabButton.MouseButton1Click:Connect(function() switchTab(4) end); autoBuyTabButton.MouseButton1Click:Connect(function() switchTab(5) end); webhookTabButton.MouseButton1Click:Connect(function() switchTab(6) end)
switchTab(1)
local function createButton(parent, text, position, size, color) local btn = Instance.new("TextButton"); btn.Text = text; btn.Size = size; btn.Position = position; btn.BackgroundColor3 = color; btn.TextColor3 = Color3.new(1,1,1); btn.Font = Enum.Font.GothamSemibold; btn.TextSize = 16; btn.Parent = parent; local c = Instance.new("UICorner",btn); c.CornerRadius = UDim.new(0,6); local s = Instance.new("UIStroke", btn); s.Color = color:Lerp(Color3.new(0,0,0), 0.3); s.Thickness = 1.2; local oc = btn.BackgroundColor3; local hc = oc:Lerp(Color3.new(1,1,1),0.15); btn.MouseEnter:Connect(function() if btn.Active then TweenService:Create(btn,TweenInfo.new(0.2),{BackgroundColor3=hc}):Play() end end); btn.MouseLeave:Connect(function() if btn.Active then TweenService:Create(btn,TweenInfo.new(0.2),{BackgroundColor3=oc}):Play() end end); return btn end
local contentFrame = Instance.new("ScrollingFrame", finderPage); contentFrame.Size = UDim2.new(1, 0, 1, -165); contentFrame.Position = UDim2.new(0, 0, 0, 0); contentFrame.BackgroundColor3 = Color3.fromRGB(48, 52, 64); contentFrame.BorderSizePixel = 0; Instance.new("UICorner", contentFrame).CornerRadius = UDim.new(0, 8)
local contentLayout = Instance.new("UIListLayout", contentFrame); contentLayout.Padding = UDim.new(0, 5);
local contentPadding = Instance.new("UIPadding", contentFrame); contentPadding.PaddingTop = UDim.new(0,5); contentPadding.PaddingBottom = UDim.new(0,5); contentPadding.PaddingLeft = UDim.new(0,5); contentPadding.PaddingRight = UDim.new(0,5);
local statusLabel = Instance.new("TextLabel", finderPage); statusLabel.Name = "StatusLabel"; statusLabel.Text = "Status: Loading..."; statusLabel.Size = UDim2.new(1, 0, 0, 20); statusLabel.Position = UDim2.new(0, 0, 1, -160); statusLabel.BackgroundTransparency = 1; statusLabel.TextColor3 = Color3.fromRGB(180, 185, 200); statusLabel.Font = Enum.Font.Gotham; statusLabel.TextSize = 14; statusLabel.TextXAlignment = Enum.TextXAlignment.Left;
local autoHopButton = Instance.new("TextButton", finderPage); autoHopButton.Size = UDim2.new(1, 0, 0, 25); autoHopButton.Position = UDim2.new(0, 0, 1, -135); autoHopButton.BackgroundColor3 = Color3.fromRGB(48, 52, 64); autoHopButton.Font = Enum.Font.Gotham; autoHopButton.TextSize = 14;
local ignorePlotButton = Instance.new("TextButton", finderPage); ignorePlotButton.Size = UDim2.new(0.49, 0, 0, 25); ignorePlotButton.Position = UDim2.new(0, 0, 1, -105); ignorePlotButton.BackgroundColor3 = Color3.fromRGB(48, 52, 64); ignorePlotButton.Font = Enum.Font.Gotham; ignorePlotButton.TextSize = 14;
local showPlotZoneButton = Instance.new("TextButton", finderPage); showPlotZoneButton.Size = UDim2.new(0.49, 0, 0, 25); showPlotZoneButton.Position = UDim2.new(0.51, 0, 1, -105); showPlotZoneButton.BackgroundColor3 = Color3.fromRGB(48, 52, 64); showPlotZoneButton.Font = Enum.Font.Gotham; showPlotZoneButton.TextSize = 14;
local hopButtonNormal = createButton(finderPage, "Loop Hop (N)", UDim2.new(0, 0, 1, -75), UDim2.new(0.49, 0, 0, 35), Color3.fromRGB(88, 101, 242))
local hopButtonLow = createButton(finderPage, "Low-Player Hop (L)", UDim2.new(0.51, 0, 1, -75), UDim2.new(0.49, 0, 0, 35), Color3.fromRGB(70, 70, 140))
local stopButton = createButton(finderPage, "STOP", UDim2.new(0, 0, 1, -75), UDim2.new(1, 0, 0, 35), Color3.fromRGB(230, 60, 60)); stopButton.Visible = false;
local addPetFrame = Instance.new("Frame", petsPage); addPetFrame.Size = UDim2.new(1, -10, 0, 35); addPetFrame.Position = UDim2.new(0, 5, 0, 5); addPetFrame.BackgroundTransparency = 1;
local addPetInput = Instance.new("TextBox", addPetFrame); addPetInput.Size = UDim2.new(1, -85, 1, 0); addPetInput.BackgroundColor3 = Color3.fromRGB(24, 26, 32); addPetInput.TextColor3 = Color3.new(1,1,1); addPetInput.Font=Enum.Font.Gotham; addPetInput.TextSize=14; addPetInput.ClearTextOnFocus=false; addPetInput.Text = ""; addPetInput.PlaceholderText = "Enter Pet Name..."; Instance.new("UICorner", addPetInput).CornerRadius=UDim.new(0,6);
local addPetButton = createButton(addPetFrame, "Add", UDim2.new(1, -75, 0, 0), UDim2.new(0, 75, 1, 0), Color3.fromRGB(60, 160, 90));
local petCharmsToggleButton = Instance.new("TextButton", petsPage); petCharmsToggleButton.Size = UDim2.new(1, -10, 0, 25); petCharmsToggleButton.Position = UDim2.new(0, 5, 0, 45); petCharmsToggleButton.BackgroundColor3 = Color3.fromRGB(48, 52, 64); petCharmsToggleButton.Font = Enum.Font.Gotham; petCharmsToggleButton.TextSize = 14;
local petListFrame = Instance.new("ScrollingFrame", petsPage); petListFrame.Size = UDim2.new(1, -10, 1, -80); petListFrame.Position = UDim2.new(0, 5, 0, 75); petListFrame.BackgroundColor3 = Color3.fromRGB(48, 52, 64); petListFrame.BorderSizePixel = 0; Instance.new("UICorner", petListFrame).CornerRadius = UDim.new(0, 8); petListFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
local petListLayout = Instance.new("UIListLayout", petListFrame); petListLayout.Padding = UDim.new(0, 5); petListLayout.SortOrder = Enum.SortOrder.Name;
local petListPadding = Instance.new("UIPadding", petListFrame); petListPadding.PaddingTop = UDim.new(0,5); petListPadding.PaddingLeft = UDim.new(0,5); petListPadding.PaddingRight = UDim.new(0,5); petListPadding.PaddingBottom = UDim.new(0,5);
local addAutoBuyItemFrame = Instance.new("Frame", autoBuyPage); addAutoBuyItemFrame.Size = UDim2.new(1, -10, 0, 35); addAutoBuyItemFrame.Position = UDim2.new(0, 5, 0, 5); addAutoBuyItemFrame.BackgroundTransparency = 1;
local addAutoBuyItemInput = Instance.new("TextBox", addAutoBuyItemFrame); addAutoBuyItemInput.Size = UDim2.new(1, -85, 1, 0); addAutoBuyItemInput.BackgroundColor3 = Color3.fromRGB(24, 26, 32); addAutoBuyItemInput.TextColor3 = Color3.new(1,1,1); addAutoBuyItemInput.Font=Enum.Font.Gotham; addAutoBuyItemInput.TextSize=14; addAutoBuyItemInput.ClearTextOnFocus=false; addAutoBuyItemInput.Text = ""; addAutoBuyItemInput.PlaceholderText = "Enter Item Name..."; Instance.new("UICorner", addAutoBuyItemInput).CornerRadius=UDim.new(0,6);
local addAutoBuyItemButton = createButton(addAutoBuyItemFrame, "Add", UDim2.new(1, -75, 0, 0), UDim2.new(0, 75, 1, 0), Color3.fromRGB(60, 160, 90));
local autoBuyListFrame = Instance.new("ScrollingFrame", autoBuyPage); autoBuyListFrame.Size = UDim2.new(1, -10, 1, -50); autoBuyListFrame.Position = UDim2.new(0, 5, 0, 45); autoBuyListFrame.BackgroundColor3 = Color3.fromRGB(48, 52, 64); autoBuyListFrame.BorderSizePixel = 0; Instance.new("UICorner", autoBuyListFrame).CornerRadius = UDim.new(0, 8); autoBuyListFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
local autoBuyListLayout = Instance.new("UIListLayout", autoBuyListFrame); autoBuyListLayout.Padding = UDim.new(0, 5); autoBuyListLayout.SortOrder = Enum.SortOrder.Name;
local autoBuyListPadding = Instance.new("UIPadding", autoBuyListFrame); autoBuyListPadding.PaddingTop = UDim.new(0,5); autoBuyListPadding.PaddingLeft = UDim.new(0,5); autoBuyListPadding.PaddingRight = UDim.new(0,5); autoBuyListPadding.PaddingBottom = UDim.new(0,5);
local webhookTitle = Instance.new("TextLabel", webhookPage); webhookTitle.Size = UDim2.new(1, -20, 0, 20); webhookTitle.Position=UDim2.new(0,10,0,10); webhookTitle.Text="Your Personal Webhook URL:"; webhookTitle.Font=Enum.Font.GothamBold; webhookTitle.TextSize=16; webhookTitle.TextColor3=Color3.new(1,1,1); webhookTitle.BackgroundTransparency=1; webhookTitle.TextXAlignment=Enum.TextXAlignment.Left;
local userInputWebhook = Instance.new("TextBox", webhookPage); userInputWebhook.Size = UDim2.new(1, -20, 0, 35); userInputWebhook.Position=UDim2.new(0,10,0,35); userInputWebhook.BackgroundColor3=Color3.fromRGB(24, 26, 32); userInputWebhook.TextColor3=Color3.new(1,1,1); userInputWebhook.Font=Enum.Font.Gotham; userInputWebhook.TextSize=14; userInputWebhook.ClearTextOnFocus=false; Instance.new("UICorner", userInputWebhook).CornerRadius=UDim.new(0,6);
local saveWebhookButton = createButton(webhookPage, "Save", UDim2.new(0,10,0,80), UDim2.new(1,-20,0,30), Color3.fromRGB(60,160,90));
local webhookToggle = createButton(webhookPage, "Notifications: ON", UDim2.new(0,10,0,120), UDim2.new(1,-20,0,30), Color3.fromRGB(88,101,242));
local addMutationFrame = Instance.new("Frame", mutationsPage); addMutationFrame.Size = UDim2.new(1, -10, 0, 35); addMutationFrame.Position = UDim2.new(0, 5, 0, 5); addMutationFrame.BackgroundTransparency = 1;
local addMutationInput = Instance.new("TextBox", addMutationFrame); addMutationInput.Size = UDim2.new(1, -85, 1, 0); addMutationInput.BackgroundColor3 = Color3.fromRGB(24, 26, 32); addMutationInput.TextColor3 = Color3.new(1,1,1); addMutationInput.Font=Enum.Font.Gotham; addMutationInput.TextSize=14; addMutationInput.ClearTextOnFocus=false; addMutationInput.Text = ""; addMutationInput.PlaceholderText = "Enter Mutation Name..."; Instance.new("UICorner", addMutationInput).CornerRadius=UDim.new(0,6);
local addMutationButton = createButton(addMutationFrame, "Add", UDim2.new(1, -75, 0, 0), UDim2.new(0, 75, 1, 0), Color3.fromRGB(60, 160, 90));
local mutationListFrame = Instance.new("ScrollingFrame", mutationsPage); mutationListFrame.Size = UDim2.new(1, -10, 1, -50); mutationListFrame.Position = UDim2.new(0, 5, 0, 45); mutationListFrame.BackgroundColor3 = Color3.fromRGB(48, 52, 64); mutationListFrame.BorderSizePixel = 0; Instance.new("UICorner", mutationListFrame).CornerRadius = UDim.new(0, 8); mutationListFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
local mutationListLayout = Instance.new("UIListLayout", mutationListFrame); mutationListLayout.Padding = UDim.new(0, 5); mutationListLayout.SortOrder = Enum.SortOrder.Name;
local mutationListPadding = Instance.new("UIPadding", mutationListFrame); mutationListPadding.PaddingTop = UDim.new(0,5); mutationListPadding.PaddingLeft = UDim.new(0,5); mutationListPadding.PaddingRight = UDim.new(0,5); mutationListPadding.PaddingBottom = UDim.new(0,5);
local footerFrame = Instance.new("Frame", mainFrame); footerFrame.Size = UDim2.new(1, 0, 0, 20); footerFrame.Position = UDim2.new(0, 0, 1, -20); footerFrame.BackgroundTransparency = 1;
local watermark = Instance.new("TextLabel", footerFrame); watermark.Size = UDim2.new(1, -10, 1, 0); watermark.Position = UDim2.new(0.5, 0, 0.5, 0); watermark.AnchorPoint = Vector2.new(0.5, 0.5); watermark.BackgroundTransparency = 1; watermark.Font = Enum.Font.Gotham; watermark.Text = "This script and logger is free. Don't purchase it."; watermark.TextColor3 = Color3.fromRGB(100, 105, 120); watermark.TextSize = 12;

-- Core Functions
local function updateStatus(text, color) statusLabel.Text = "Status: " .. text; statusLabel.TextColor3 = color or Color3.fromRGB(180, 185, 200) end
local function copyToClipboard(text) local cFuncs = {"setclipboard", "toclipboard"}; for _, fN in ipairs(cFuncs) do if getgenv()[fN] then local s,e = pcall(getgenv()[fN],text); if s then return true end end end; return false end
local function updateAutoHopButton() local s = getgenv().PetFinderSettings.AutoHopOnStart; autoHopButton.Text = (s and "✓ " or "✗ ") .. "Auto-Hop on Start"; autoHopButton.TextXAlignment = Enum.TextXAlignment.Left; autoHopButton.TextColor3 = s and Color3.fromRGB(139,255,157) or Color3.fromRGB(255,120,120) end
local function updateWebhookToggle() local s = getgenv().PetFinderSettings.WebhookEnabled; webhookToggle.Text = "Notifications: " .. (s and "ON" or "OFF"); webhookToggle.BackgroundColor3 = s and Color3.fromRGB(88,101,242) or Color3.fromRGB(100,100,100) end
local function updateCharmsToggle() local s = getgenv().PetFinderSettings.PetCharmsEnabled; petCharmsToggleButton.Text = (s and "✓ " or "✗ ") .. "Pet Charms (ESP)"; petCharmsToggleButton.TextXAlignment = Enum.TextXAlignment.Left; petCharmsToggleButton.TextColor3 = s and Color3.fromRGB(139,255,157) or Color3.fromRGB(255,120,120) end
local function formatDistance(d) if not d or d<0 then return "? studs" end; if d<1000 then return ("%.1f studs"):format(d) else return ("%.1fk studs"):format(d/1000) end end
local function isJoinablePublicServer(server) if server.owner and server.owner ~= nil then return false end; if server.vipServerId and server.vipServerId ~= 0 then return false end; if server.vipServer == true then return false end; if server.id == game.JobId then return false end; if server.playing >= server.maxPlayers then return false end; return true end

local function robustHttpRequest(requestData)
    local response = { success = false, body = nil, statusCode = nil, error = "No http function available" }
    local requestFunction
    if syn and syn.request then requestFunction = syn.request
    elseif request then requestFunction = request
    elseif HttpService.RequestAsync then
        requestFunction = function(data)
            local success, result = pcall(HttpService.RequestAsync, HttpService, data)
            if success and result and result.Success then return { Body = result.Body, StatusCode = result.StatusCode, Headers = result.Headers }
            else return { Body = result.Body or (tostring(result) or "Unknown Error"), StatusCode = result.StatusCode or 0 } end
        end
    else warn("Pet Finder: No recognized HTTP function (syn.request, request, RequestAsync) found!"); return response end
    local success, result = pcall(requestFunction, requestData)
    if not success then response.error = "Request function pcall failed: " .. tostring(result); warn("Pet Finder: " .. response.error); return response end
    if type(result) == "table" then
        response.body = result.Body; response.statusCode = result.StatusCode
        if response.statusCode == 200 then response.success = true
        else response.error = "HTTP " .. (response.statusCode or "nil"); if type(response.body) == "string" and #response.body > 100 then response.error = response.error .. ": " .. response.body:sub(1,100) .. "..." else response.error = response.error .. ": " .. tostring(response.body) end end
    elseif type(result) == "string" then response.body = result; response.success = true; response.statusCode = 200
    else response.error = "Unknown request result type: " .. type(result) end
    return response
end

local updatePlotZoneVisual;
local function updateIgnorePlotButton() local s = getgenv().PetFinderSettings.IgnoreOwnPlot; ignorePlotButton.Text = (s and "✓ " or "✗ ") .. "Ignore Own Plot"; ignorePlotButton.TextXAlignment = Enum.TextXAlignment.Left; ignorePlotButton.TextColor3 = s and Color3.fromRGB(139,255,157) or Color3.fromRGB(255,120,120); updatePlotZoneVisual() end
local function updateShowPlotZoneButton() local s = getgenv().PetFinderSettings.ShowPlotZone; showPlotZoneButton.Text = (s and "✓ " or "✗ ") .. "Show Plot Zone"; showPlotZoneButton.TextXAlignment = Enum.TextXAlignment.Left; showPlotZoneButton.TextColor3 = s and Color3.fromRGB(139,255,157) or Color3.fromRGB(255,120,120); updatePlotZoneVisual() end
function updatePlotZoneVisual() if plotZonePart then plotZonePart:Destroy(); plotZonePart=nil end; if not getgenv().PetFinderSettings.ShowPlotZone or not playerPlot or not playerPlot.Parent then return end; local s,pC,pS=pcall(playerPlot.GetBoundingBox,playerPlot); if not s or not pS then return end; plotZonePart=Instance.new("Part",Workspace); plotZonePart.Name="PetFinder_PlotZone"; plotZonePart.Anchored,plotZonePart.CanCollide=true,false; plotZonePart.Color=Color3.fromRGB(10,225,80); plotZonePart.Material=Enum.Material.ForceField; plotZonePart.Transparency=0.75; plotZonePart.CFrame=pC; plotZonePart.Size=pS end
local function findPlayerPlot() local pL=Players.LocalPlayer; local pF=Workspace:FindFirstChild("Plots"); if not pF then return end; for _,p in ipairs(pF:GetChildren()) do if p:IsA("Model") then local oV=p:FindFirstChild("Owner"); if oV and oV:IsA("StringValue") and oV.Value==pL.Name then return p end; local s=p:FindFirstChild("PlotSign"); local g=s and s:FindFirstChild("SurfaceGui"); local f=g and g:FindFirstChild("Frame"); local l=f and f:FindFirstChild("TextLabel"); if l and l:IsA("TextLabel") then local dN=l.Text:match("^(.-)'s Base"); if dN and (dN==pL.Name or dN==pL.DisplayName) then return p end end end end end
local function updatePlayerPlotData() local fP=findPlayerPlot(); if fP and fP~=playerPlot then playerPlot=fP; updateStatus("🗺 Player plot found.", Color3.fromRGB(139,255,157)); updatePlotZoneVisual() elseif not fP and playerPlot then playerPlot=nil; updateStatus("🗺 Player plot lost.", Color3.fromRGB(255,180,0)); updatePlotZoneVisual() end end
local function clearAllCharms() for _, cD in ipairs(charmElements) do if cD.gui and cD.gui.Parent then cD.gui:Destroy() end end; charmElements={} end
local function populatePetList() for _, c in ipairs(petListFrame:GetChildren()) do if not (c:IsA("UIListLayout") or c:IsA("UIPadding")) then c:Destroy() end end; for pN, pS in pairs(getgenv().PetFinderSettings.TargetPets) do createPetToggle(pN,pS) end end
local function populateAutoBuyList() for _, c in ipairs(autoBuyListFrame:GetChildren()) do if not (c:IsA("UIListLayout") or c:IsA("UIPadding")) then c:Destroy() end end; for iN, iE in pairs(getgenv().PetFinderSettings.AutoBuyItems) do createAutoBuyItemToggle(iN,iE) end end
local function populateMutationList() for _, c in ipairs(mutationListFrame:GetChildren()) do if not (c:IsA("UIListLayout") or c:IsA("UIPadding")) then c:Destroy() end end; for mN, mS in pairs(getgenv().PetFinderSettings.CustomMutations) do createMutationListToggle(mN,mS) end end
function synchronizeAllPetMutations(newMutationName) local cM, tP = getgenv().PetFinderSettings.CustomMutations, getgenv().PetFinderSettings.TargetPets; for _, pD in pairs(tP) do if not pD.Mutations then pD.Mutations = {} end; if newMutationName and pD.Mutations[newMutationName] == nil then pD.Mutations[newMutationName] = false else for mN, _ in pairs(cM) do if pD.Mutations[mN] == nil then pD.Mutations[mN] = false end end end end end

-- [[ FIX ]] This function has been updated to be 100% compatible with the new worker system.
local function sendWebhookNotification(petGroups)
    local settings = getgenv().PetFinderSettings
    if not settings.WebhookEnabled then return end

    task.spawn(function()
        if settings.CloudflareFinderEnabled and settings.CloudflareReportURL then
            local reportPayload = {jobId = game.JobId, placeId = game.PlaceId, pets = {}}
            for petName, pets in pairs(petGroups) do
                -- Use the full petName as the key to preserve mutation info. Do NOT use a cleaned name.
                local generation = pets[1].generation or "N/A"
                if not reportPayload.pets[petName] then
                    reportPayload.pets[petName] = { count = 0, generation = generation }
                end
                reportPayload.pets[petName].count = reportPayload.pets[petName].count + #pets
            end
            robustHttpRequest({Url = settings.CloudflareReportURL, Method = "POST", Headers = {["Content-Type"] = "application/json", ["X-Auth-Key"] = settings.ProxyAuthKey}, Body = HttpService:JSONEncode(reportPayload)})
        end
        
        local petFlavorText = { "What a magnificent find!", "This one looks particularly rare.", "A wild one has appeared!", "You've got a keen eye for this.", "A fine addition to your collection.", "An incredible discovery!", "Lady Luck is smiling on you today." }
        local baseFields, totalPetsFound = {}, 0
        for petName, pets in pairs(petGroups) do
            totalPetsFound = totalPetsFound + #pets
            local randomFlavor = petFlavorText[math.random(1, #petFlavorText)]
            local displayName = petName:gsub("%[(.-)%]", "✨ *%1* ✨")
            local petValue = string.format("> 💬 %s\n> 📏 Approx. Distance: *%s*\n> 💰 Generation: *%s*", randomFlavor, formatDistance(pets[1].distance), pets[1].generation or "N/A")
            table.insert(baseFields, {["name"] = string.format("💎 %s (x%d)", displayName, #pets), ["value"] = petValue, ["inline"] = false})
        end

        local metadataFields = {{name = "ㅤ", value = "ㅤ"}, {name = "🔎 Explorer", value = "Bot " .. math.random(1, 260), inline = true}, {name = "👥 Players", value = tostring(#Players:GetPlayers()), inline = true}, {name = "⏰ Timestamp", value = "<t:" .. os.time() .. ":R>", inline = true}, {name = "🚀 Server Link", value = "Join With Link:\n```roblox://experiences/start?placeId=" .. game.PlaceId .. "&gameInstanceId=" .. game.JobId .. "```\nJoin With JobID:\n```" .. game.JobId .. "```\nJoin With Script:\n```game:GetService('TeleportService'):TeleportToPlaceInstance(" .. game.PlaceId .. ", '" .. game.JobId .. "')```", inline = false}}
        local embedColor = 15844367; if totalPetsFound >= 5 then embedColor = 10181046 elseif totalPetsFound >= 2 then embedColor = 3447003 end
        
        if settings.CloudflareForwardURL then
            local devFields = table.clone(baseFields); for _, f in ipairs(metadataFields) do table.insert(devFields, f) end
            local devPayload = {embeds = {{author = {name = "Pet Finder Alert"}, title = "A Target Has Been Acquired!", description = "Details about the found pet(s) and server.", color = embedColor, fields = devFields, footer = {text = "Pet Finder By Lifea | v23.6S 🐾"}}}}
            robustHttpRequest({Url = settings.CloudflareForwardURL, Method = "POST", Headers = {["Content-Type"] = "application/json", ["X-Auth-Key"] = settings.ProxyAuthKey}, Body = HttpService:JSONEncode(devPayload)})
        end

        if settings.UserWebhookURL and settings.UserWebhookURL:match("https://discord.com/api/webhooks/") then
            local userFields = table.clone(baseFields); for _, f in ipairs(metadataFields) do table.insert(userFields, f) end
            local userPayload = {content = "@here", embeds = {{author = {name = "Pet Finder Alert"}, title = "You Found a Pet!", description = "Details about the found pet(s) and server.", color = embedColor, fields = userFields, footer = {text = "Pet Finder By Lifea | v23.6S 🐾"}}}}
            robustHttpRequest({Url = settings.UserWebhookURL, Method = "POST", Headers = {["Content-Type"] = "application/json"}, Body = HttpService:JSONEncode(userPayload)})
        end
    end)
end

function createPetToggle(petName, petSettings)
    local container = Instance.new("Frame", petListFrame); container.Name = petName; container.Size = UDim2.new(1, 0, 0, 35); container.BackgroundTransparency = 1; container.ClipsDescendants = true
    local listLayout = Instance.new("UIListLayout", container); listLayout.FillDirection = Enum.FillDirection.Vertical; listLayout.SortOrder = Enum.SortOrder.LayoutOrder; listLayout.Padding = UDim.new(0, 5)
    local mainBar = Instance.new("Frame", container); mainBar.LayoutOrder = 1; mainBar.Size = UDim2.new(1, 0, 0, 30); mainBar.BackgroundColor3 = Color3.fromRGB(38, 42, 52); Instance.new("UICorner", mainBar).CornerRadius = UDim.new(0, 6)
    local petLabel = Instance.new("TextLabel", mainBar); petLabel.Size = UDim2.new(1, -150, 1, 0); petLabel.Position = UDim2.new(0, 10, 0, 0); petLabel.Text = petName; petLabel.Font = Enum.Font.Gotham; petLabel.TextSize = 15; petLabel.TextColor3 = Color3.new(1,1,1); petLabel.TextXAlignment = Enum.TextXAlignment.Left; petLabel.BackgroundTransparency = 1
    local removeButton = createButton(mainBar, "X", UDim2.new(1,-30,0.5,-10), UDim2.new(0,20,0,20), Color3.fromRGB(230,60,60)); removeButton.ZIndex=2
    local mutationButton = createButton(mainBar, "⭐", UDim2.new(1,-55,0.5,-10), UDim2.new(0,20,0,20), Color3.fromRGB(255,196,0)); mutationButton.ZIndex=2
    local stateButton = createButton(mainBar, "ON", UDim2.new(1,-110,0.5,-11), UDim2.new(0,50,0,22), Color3.fromRGB(88,101,242)); stateButton.ZIndex=2
    local mutationFrame = Instance.new("Frame", container); mutationFrame.LayoutOrder = 2; mutationFrame.Size = UDim2.new(1, -10, 0, 0); mutationFrame.AutomaticSize = Enum.AutomaticSize.Y; mutationFrame.Position = UDim2.new(0, 5, 0, 0); mutationFrame.BackgroundTransparency = 1; mutationFrame.Visible = false
    local mutationLayout = Instance.new("UIListLayout", mutationFrame); mutationLayout.FillDirection = Enum.FillDirection.Vertical; mutationLayout.Padding = UDim.new(0, 2); Instance.new("UIPadding", mutationFrame).PaddingTop = UDim.new(0, 2)
    local function createMutationToggle(mutationName, color) local btn = Instance.new("TextButton", mutationFrame); btn.Size = UDim2.new(1, 0, 0, 20); btn.BackgroundColor3 = Color3.fromRGB(55, 60, 75); btn.Font = Enum.Font.Gotham; btn.TextSize = 13; Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 4); local function updateVisual() local state = petSettings.Mutations and petSettings.Mutations[mutationName]; btn.Text = (state and "✓ " or "✗ ") .. mutationName; btn.TextColor3 = state and color or Color3.fromRGB(200,200,200) end; btn.MouseButton1Click:Connect(function() petSettings.Mutations[mutationName] = not petSettings.Mutations[mutationName]; updateVisual(); saveSettings() end); updateVisual() end
    createMutationToggle("Rainbow", Color3.fromRGB(255,80,220)); createMutationToggle("Gold", Color3.fromRGB(255,215,0)); createMutationToggle("Diamond", Color3.fromRGB(80,220,255))
    for mutName, mutData in pairs(getgenv().PetFinderSettings.CustomMutations) do if mutData.Enabled then createMutationToggle(mutName, Color3.fromRGB(240,240,100)) end end
    local function updateStateVisual() local s = petSettings.Enabled; stateButton.Text = s and "ON" or "OFF"; stateButton.BackgroundColor3 = s and Color3.fromRGB(88,101,242) or Color3.fromRGB(100,100,100) end; updateStateVisual()
    stateButton.MouseButton1Click:Connect(function() petSettings.Enabled = not petSettings.Enabled; updateStateVisual(); saveSettings() end)
    removeButton.MouseButton1Click:Connect(function() getgenv().PetFinderSettings.TargetPets[petName] = nil; container:Destroy(); saveSettings() end)
    mutationButton.MouseButton1Click:Connect(function() mutationFrame.Visible = not mutationFrame.Visible; task.wait(); local newY; if mutationFrame.Visible then newY = mainBar.AbsoluteSize.Y + mutationFrame.AbsoluteSize.Y + listLayout.Padding.Offset else newY = 35 end; TweenService:Create(container, TweenInfo.new(0.2), {Size = UDim2.new(1, 0, 0, newY)}):Play() end)
end
function createAutoBuyItemToggle(itemName, isEnabled)
    local frame = Instance.new("Frame", autoBuyListFrame); frame.Name=itemName; frame.Size=UDim2.new(1,0,0,30); frame.BackgroundColor3=Color3.fromRGB(38,42,52); Instance.new("UICorner",frame).CornerRadius=UDim.new(0,6)
    local label = Instance.new("TextLabel", frame); label.Size=UDim2.new(1,-110,1,0); label.Position=UDim2.new(0,10,0,0); label.Text=itemName; label.Font=Enum.Font.Gotham; label.TextSize=15; label.TextColor3=Color3.new(1,1,1); label.TextXAlignment=Enum.TextXAlignment.Left; label.BackgroundTransparency=1
    local removeBtn = createButton(frame,"X",UDim2.new(1,-30,0.5,-10),UDim2.new(0,20,0,20),Color3.fromRGB(230,60,60)); removeBtn.ZIndex=2
    local stateBtn = createButton(frame,"ON",UDim2.new(1,-85,0.5,-11),UDim2.new(0,50,0,22),Color3.fromRGB(88,101,242)); stateBtn.ZIndex=2
    local function updateVisual() local s=getgenv().PetFinderSettings.AutoBuyItems[itemName]; stateBtn.Text=s and "ON" or "OFF"; stateBtn.BackgroundColor3=s and Color3.fromRGB(88,101,242) or Color3.fromRGB(100,100,100) end; updateVisual()
    stateBtn.MouseButton1Click:Connect(function() getgenv().PetFinderSettings.AutoBuyItems[itemName]=not getgenv().PetFinderSettings.AutoBuyItems[itemName]; updateVisual(); saveSettings() end)
    removeBtn.MouseButton1Click:Connect(function() getgenv().PetFinderSettings.AutoBuyItems[itemName]=nil; frame:Destroy(); saveSettings() end)
end
function createMutationListToggle(mutationName, mutationSettings)
    local frame = Instance.new("Frame", mutationListFrame); frame.Name=mutationName; frame.Size=UDim2.new(1,0,0,30); frame.BackgroundColor3=Color3.fromRGB(38,42,52); Instance.new("UICorner",frame).CornerRadius=UDim.new(0,6)
    local label = Instance.new("TextLabel", frame); label.Size=UDim2.new(1,-110,1,0); label.Position=UDim2.new(0,10,0,0); label.Text=mutationName; label.Font=Enum.Font.Gotham; label.TextSize=15; label.TextColor3=Color3.new(1,1,1); label.TextXAlignment=Enum.TextXAlignment.Left; label.BackgroundTransparency=1
    local removeBtn = createButton(frame,"X",UDim2.new(1,-30,0.5,-10),UDim2.new(0,20,0,20),Color3.fromRGB(230,60,60)); removeBtn.ZIndex=2
    local stateBtn = createButton(frame,"ON",UDim2.new(1,-85,0.5,-11),UDim2.new(0,50,0,22),Color3.fromRGB(88,101,242)); stateBtn.ZIndex=2
    local function updateVisual() local s=mutationSettings.Enabled; stateBtn.Text=s and "ON" or "OFF"; stateBtn.BackgroundColor3=s and Color3.fromRGB(88,101,242) or Color3.fromRGB(100,100,100) end; updateVisual()
    stateBtn.MouseButton1Click:Connect(function() mutationSettings.Enabled=not mutationSettings.Enabled; updateVisual(); populatePetList(); saveSettings() end)
    removeBtn.MouseButton1Click:Connect(function() getgenv().PetFinderSettings.CustomMutations[mutationName]=nil; frame:Destroy(); populatePetList(); saveSettings() end)
end

local function scanForPets()
    if isHopping then return end; clearAllCharms()
    for _,c in ipairs(contentFrame:GetChildren()) do if not (c:IsA("UIListLayout") or c:IsA("UIPadding")) then c:Destroy() end end
    local foundPets, char, rP = {}, Players.LocalPlayer.Character, nil; if char then rP=char:FindFirstChild("HumanoidRootPart") end; if not rP then return false end
    local hasTargets=false; for _,pS in pairs(getgenv().PetFinderSettings.TargetPets) do if pS.Enabled then hasTargets=true; break end end; if not hasTargets then updateStatus("❌ No active targets.",Color3.fromRGB(255,100,100)); return false end
    local plots=Workspace:FindFirstChild("Plots"); if not plots then updateStatus("🔥 ERROR: 'Plots' not found!",Color3.fromRGB(255,80,80)); return false end
    local ignoreOwn=getgenv().PetFinderSettings.IgnoreOwnPlot and playerPlot; local processedPodiums={}
    for _,plotM in ipairs(plots:GetChildren()) do 
        if plotM:IsA("Model") then 
            if ignoreOwn and plotM==playerPlot then continue end
            local aP=plotM:FindFirstChild("AnimalPodiums")
            if aP then 
                for _,podium in ipairs(aP:GetChildren()) do 
                    if podium:IsA("Model") and not processedPodiums[podium] then 
                        for _,pL in ipairs(podium:GetDescendants()) do 
                            if pL.Name=="DisplayName" and pL:IsA("TextLabel") then 
                                local dNL=pL; local pN=dNL.Text; local pS=getgenv().PetFinderSettings.TargetPets[pN]
                                if pS and pS.Enabled then 
                                    local petP; local sPC=dNL.Parent and dNL.Parent.Parent and dNL.Parent.Parent.Parent
                                    if sPC and sPC.Name=="Spawn" and sPC:IsA("BasePart") then petP=sPC else petP=podium.PrimaryPart or podium:FindFirstChildWhichIsA("BasePart") end
                                    local dist=petP and (rP.Position-petP.Position).Magnitude or -1; local fDN=pN
                                    local mL=dNL.Parent:FindFirstChild("Mutation")
                                    local genL=dNL.Parent:FindFirstChild("Generation")
                                    local generationText = "N/A"
                                    if genL and genL:IsA("TextLabel") and genL.Visible and genL.TextTransparency < 1 and genL.Text ~= "" then
                                        generationText = genL.Text
                                    end

                                    local isTargetMut=true
                                    if mL and mL:IsA("TextLabel") then 
                                        local isMV=mL.Visible and mL.TextTransparency<1; local isPV=false; local lP=mL.Parent
                                        local s,r=pcall(function() if type(lP.Enabled)=="boolean" then return lP.Enabled end; if type(lP.Visible)=="boolean" then return lP.Visible end; return true end)
                                        if s and r~=nil then isPV=r end
                                        if isMV and isPV and mL.Text~="" then 
                                            local tM=pS.Mutations
                                            if tM and tM[mL.Text]==true then fDN=("[%s] %s"):format(mL.Text,pN) else isTargetMut=false end 
                                        end 
                                    end
                                    if isTargetMut then 
                                        table.insert(foundPets,{name=fDN,distance=dist,part=petP, generation=generationText})
                                        processedPodiums[podium]=true; break 
                                    end 
                                end 
                            end 
                        end 
                    end 
                end 
            end 
        end 
    end
    if #foundPets > 0 then
        table.sort(foundPets,function(a,b) return a.distance<b.distance end)
        if getgenv().PetFinderSettings.PetCharmsEnabled then for _,pD in ipairs(foundPets) do if pD.part then local bG=Instance.new("BillboardGui"); bG.Adornee=pD.part; bG.AlwaysOnTop=true; bG.Size=UDim2.new(0,175,0,30); bG.MaxDistance=400; bG.StudsOffset=Vector3.new(0,3,0); local nL=Instance.new("TextLabel",bG); nL.Size=UDim2.fromScale(1,1); nL.BackgroundTransparency=1; nL.Font=Enum.Font.GothamSemibold; nL.Text=pD.name; nL.TextColor3=Color3.new(1,1,1); nL.TextSize=16; local tS=Instance.new("UIStroke",nL); tS.Color=Color3.new(0,0,0); tS.Thickness=1.5; tS.Transparency=0.4; bG.Parent=pD.part; table.insert(charmElements,{gui=bG,part=pD.part}) end end end
        local pG={}; for _,p in ipairs(foundPets) do pG[p.name]=pG[p.name] or {}; table.insert(pG[p.name],p) end
        if getgenv().PetFinderSettings.WebhookEnabled and not notificationSent then notificationSent=true; sendWebhookNotification(pG) end
        if not autoBuyTriggeredThisSession then local iTP={}; for iN,iE in pairs(getgenv().PetFinderSettings.AutoBuyItems) do if iE then table.insert(iTP,iN) end end; if #iTP>0 then autoBuyTriggeredThisSession=true; updateStatus(("🛒 AutoBuying %d items..."):format(#iTP),Color3.fromRGB(0,255,255)); task.spawn(function() for _,iN in ipairs(iTP) do local a,pC=0,false; while not pC and a<5 do local s,r=pcall(game:GetService("ReplicatedStorage").Packages.Net["RF/CoinsShopService/RequestBuy"].InvokeServer,game:GetService("ReplicatedStorage").Packages.Net["RF/CoinsShopService/RequestBuy"],iN); if s and r then pC=true else a=a+1; task.wait(1.5) end end end; updateStatus("✅ AutoBuy complete!",Color3.fromRGB(0,255,127)) end) end end
        for pN,p in pairs(pG) do 
            local gL=Instance.new("TextLabel",contentFrame); gL.Text=pN.." (x"..#p..")"; gL.Size=UDim2.new(1,-10,0,22); gL.TextColor3=Color3.fromRGB(170,180,255); gL.BackgroundTransparency=1; gL.TextXAlignment=Enum.TextXAlignment.Left; gL.Font=Enum.Font.GothamBold; gL.TextSize=16
            for _,pet in ipairs(p) do 
                local pL=Instance.new("TextLabel",contentFrame)
                pL.Text=(" › 📏 %s | 💰 %s"):format(formatDistance(pet.distance), pet.generation or "N/A")
                pL.Size=UDim2.new(1,-10,0,18); pL.TextColor3=Color3.new(1,1,1); pL.BackgroundTransparency=1; pL.TextXAlignment=Enum.TextXAlignment.Left; pL.Font=Enum.Font.Gotham; pL.TextSize=14 
            end 
        end
        if not autoBuyTriggeredThisSession then updateStatus(("✅ %d target(s) found."):format(#foundPets),Color3.fromRGB(0,255,127)) end; return true
    else 
        local nPL=Instance.new("TextLabel",contentFrame); nPL.Text="No targets found in this server."; nPL.Size=UDim2.new(1,-10,0,30); nPL.TextColor3=Color3.fromRGB(255,120,120); nPL.BackgroundTransparency=1; nPL.TextXAlignment=Enum.TextXAlignment.Center; nPL.Font=Enum.Font.Gotham; nPL.TextSize=15; nPL.TextWrapped=true; updateStatus("📡 Scanning... No targets.",Color3.fromRGB(255,180,0)); return false 
    end 
end

local function advancedServerHop(preferLowPopulation)
    if isHopping then return end
    isHopping = true; notificationSent = false; autoBuyTriggeredThisSession = false;
    hopButtonNormal.Visible = false; hopButtonLow.Visible = false; stopButton.Visible = true;
    local initialJobId = game.JobId; isAttemptingTeleport = true
    task.spawn(function() task.wait(25); if isAttemptingTeleport and game.JobId == initialJobId then warn("Pet Finder: Teleport timed out."); updateStatus("Teleport timed out. Hopping stopped.", Color3.fromRGB(255, 80, 80)); stopHopping() end end)
    task.spawn(function() while isHopping do updateStatus("Getting server list...", Color3.fromRGB(255, 255, 0)); local servers, success, result = {}, pcall(function() return HttpService:JSONDecode(game:HttpGet("https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100")).data end); if success and result then for _, server in ipairs(result) do if isJoinablePublicServer(server) then if preferLowPopulation and server.playing <= MIN_PLAYERS_LOW then table.insert(servers, server) elseif not preferLowPopulation then table.insert(servers, server) end end end end; if #servers > 0 then table.sort(servers, function(a, b) return a.playing < b.playing end); updateStatus(string.format("%d suitable servers found.", #servers), Color3.fromRGB(0, 255, 127)); for i, server in ipairs(servers) do if not isHopping then break end; updateStatus(string.format("Hopping to: #%d / %d (%d Players)", i, #servers, server.playing), Color3.fromRGB(255, 180, 0)); pcall(TeleportService.TeleportToPlaceInstance, TeleportService, game.PlaceId, server.id, Players.LocalPlayer); task.wait(0.3) end else updateStatus("No suitable servers found, retrying...", Color3.fromRGB(255, 100, 100)); task.wait(3) end; if not isHopping then break end; task.wait(1) end end)
end

function stopHopping() isHopping=false; isAttemptingTeleport=false; hopButtonNormal.Visible=true; hopButtonLow.Visible=true; stopButton.Visible=false; clearAllCharms(); updateStatus("🛑 Hopping stopped.",Color3.fromRGB(180,185,200)) end
stopButton.MouseButton1Click:Connect(stopHopping)
hopButtonNormal.MouseButton1Click:Connect(function() advancedServerHop(false) end)
hopButtonLow.MouseButton1Click:Connect(function() advancedServerHop(true) end)
minimizeButton.MouseButton1Click:Connect(function() mainFrame.Visible=false; restoreButton.Visible=true end)
restoreButton.MouseButton1Click:Connect(function() mainFrame.Visible=true; restoreButton.Visible=false end)
webhookToggle.MouseButton1Click:Connect(function() getgenv().PetFinderSettings.WebhookEnabled=not getgenv().PetFinderSettings.WebhookEnabled; updateWebhookToggle(); saveSettings() end)
saveWebhookButton.MouseButton1Click:Connect(function() getgenv().PetFinderSettings.UserWebhookURL=userInputWebhook.Text; saveSettings(); saveWebhookButton.Text="Saved!"; task.wait(1.5); saveWebhookButton.Text="Save" end)
addPetButton.MouseButton1Click:Connect(function() local pN=addPetInput.Text; if pN and pN:gsub("%s","")~="" and not getgenv().PetFinderSettings.TargetPets[pN] then local nPS={Enabled=true,Mutations={}}; getgenv().PetFinderSettings.TargetPets[pN]=nPS; synchronizeAllPetMutations(); createPetToggle(pN,nPS); saveSettings(); addPetInput.Text="" end end)
addAutoBuyItemButton.MouseButton1Click:Connect(function() local iN=addAutoBuyItemInput.Text; if iN and iN~="" and not getgenv().PetFinderSettings.AutoBuyItems[iN] then getgenv().PetFinderSettings.AutoBuyItems[iN]=true; createAutoBuyItemToggle(iN,true); saveSettings(); addAutoBuyItemInput.Text="" end end)
addMutationButton.MouseButton1Click:Connect(function() local mN=addMutationInput.Text:gsub("^%s*(.-)%s*$","%1"); if mN and mN~="" and not getgenv().PetFinderSettings.CustomMutations[mN] then local nMS={Enabled=true}; getgenv().PetFinderSettings.CustomMutations[mN]=nMS; synchronizeAllPetMutations(mN); createMutationListToggle(mN,nMS); populatePetList(); saveSettings(); addMutationInput.Text="" end end)
discordButton.MouseButton1Click:Connect(function() if copyToClipboard("https://discord.gg/FxtNe2VEpP") then copyNotif.Visible=true; task.wait(1.5); copyNotif.Visible=false end end)
autoHopButton.MouseButton1Click:Connect(function() if isHopping then return end; getgenv().PetFinderSettings.AutoHopOnStart=not getgenv().PetFinderSettings.AutoHopOnStart; updateAutoHopButton(); saveSettings() end)
petCharmsToggleButton.MouseButton1Click:Connect(function() getgenv().PetFinderSettings.PetCharmsEnabled=not getgenv().PetFinderSettings.PetCharmsEnabled; updateCharmsToggle(); if not getgenv().PetFinderSettings.PetCharmsEnabled then clearAllCharms() end; saveSettings() end)
ignorePlotButton.MouseButton1Click:Connect(function() getgenv().PetFinderSettings.IgnoreOwnPlot=not getgenv().PetFinderSettings.IgnoreOwnPlot; updateIgnorePlotButton(); saveSettings() end)
showPlotZoneButton.MouseButton1Click:Connect(function() getgenv().PetFinderSettings.ShowPlotZone=not getgenv().PetFinderSettings.ShowPlotZone; updateShowPlotZoneButton(); saveSettings() end)
UserInputService.InputBegan:Connect(function(i,p) if p or isHopping then return end; if i.KeyCode==Enum.KeyCode.N then advancedServerHop(false) elseif i.KeyCode==Enum.KeyCode.L then advancedServerHop(true) elseif i.KeyCode==Enum.KeyCode.T then updateStatus("👆 Manual scan...",Color3.fromRGB(0,255,255)); task.spawn(scanForPets) end end)

spawn(function()
    loadSettings()
    updateAutoHopButton(); updateWebhookToggle(); updateCharmsToggle(); updateIgnorePlotButton(); updateShowPlotZoneButton(); populatePetList(); populateAutoBuyList(); populateMutationList()
    userInputWebhook.Text = getgenv().PetFinderSettings.UserWebhookURL
    local player = Players.LocalPlayer; player.CharacterAdded:Connect(function(c) isAttemptingTeleport=false; task.wait(1); updatePlayerPlotData() end); Players.LocalPlayer.OnTeleport:Connect(function(tS) if tS==Enum.TeleportState.InProgress then isAttemptingTeleport=false end end)
    RunService.RenderStepped:Connect(function() local cam=Workspace.CurrentCamera; if not cam or not charmElements or #charmElements==0 then return end; for i=#charmElements,1,-1 do local cD=charmElements[i]; if cD and cD.gui and cD.gui.Parent and cD.part and cD.part.Parent then local dist=(cam.CFrame.Position-cD.part.Position).Magnitude; local sF=math.clamp(dist/50,0.3,1); cD.gui.Size=UDim2.new(0,175*sF,0,30*sF) else table.remove(charmElements,i) end end end)
    if not player.Character or not player.Character:FindFirstChild("HumanoidRootPart") then player.CharacterAdded:Wait() end; task.wait(3)
    updatePlayerPlotData(); local pFOS=scanForPets()
    if getgenv().PetFinderSettings.AutoHopOnStart and not pFOS then updateStatus("🤖 No pets, auto-hopping...",Color3.fromRGB(255,165,0)); advancedServerHop(false) end
    task.spawn(function() while task.wait(SCAN_INTERVAL) do if not isHopping then if math.floor(tick())%30<SCAN_INTERVAL then updatePlayerPlotData() end; scanForPets() end end end)
end)