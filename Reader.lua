local addonName, addon = ...
local audio = addon.audio
local ICON = 'Interface\\Icons\\INV_Misc_Rune_13'
local function db()
    LanternReaderDB = LanternReaderDB or {}
    local defaults = {size = 17, zoom = 1, scale = 1, minimapAngle = 220, showMinimap = true, hideInCombat = false,
        width = 620, height = 650, fitPage = false, hotkeys = true, keyPair = 'arrows'}
    for key, value in pairs(defaults) do
        if LanternReaderDB[key] == nil then LanternReaderDB[key] = value end
    end
    LanternReaderDB.positions = LanternReaderDB.positions or {}
    LanternReaderDB.furthest = LanternReaderDB.furthest or {}
    LanternReaderDB.textBookmarks = LanternReaderDB.textBookmarks or {}
    LanternReaderDB.textProgress = LanternReaderDB.textProgress or {}
    if not LanternReaderDB.widthFitUpdate then
        LanternReaderDB.fitPage = false
        LanternReaderDB.zoom = 1
        LanternReaderDB.widthFitUpdate = true
    end
    return LanternReaderDB
end
local frame = CreateFrame('Frame', 'LanternReaderFrame', UIParent, 'BasicFrameTemplateWithInset')
frame:SetSize(620, 650)
frame:SetPoint('CENTER')
frame:SetMovable(true)
frame:SetResizable(true)
frame:SetResizeBounds(620, 400, 1600, 1200)
frame:SetClampedToScreen(true)
frame:EnableMouse(true)
frame:RegisterForDrag('LeftButton')
frame:SetScript('OnDragStart', frame.StartMoving)
frame:SetScript('OnDragStop', frame.StopMovingOrSizing)
frame.TitleText:SetText('Lantern Reader')
frame:Hide()
tinsert(UISpecialFrames, 'LanternReaderFrame')

local heading = frame:CreateFontString(nil, 'OVERLAY', 'GameFontNormalLarge')
heading:SetPoint('TOPLEFT', 22, -42)
heading:SetPoint('TOPRIGHT', -22, -42)
local scroll = CreateFrame('ScrollFrame', nil, frame, 'UIPanelScrollFrameTemplate')
scroll:SetPoint('TOPLEFT', 24, -82)
scroll:SetPoint('BOTTOMRIGHT', -44, 90)
local content = CreateFrame('Frame', nil, scroll)
content:SetSize(545, 1)
scroll:SetScrollChild(content)
local body = content:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
body:SetPoint('TOPLEFT')
body:SetWidth(540)
body:SetJustifyH('LEFT')
body:SetJustifyV('TOP')
body:SetSpacing(5)
local picture = content:CreateTexture('LanternReaderPageImage', 'ARTWORK')
picture:SetPoint('TOPLEFT')
local pan = CreateFrame('Slider', nil, frame, 'OptionsSliderTemplate')
pan:SetOrientation('HORIZONTAL')
pan:SetPoint('BOTTOMLEFT', 30, 65)
pan:SetPoint('BOTTOMRIGHT', -48, 65)
pan:SetHeight(16)
pan:SetMinMaxValues(0, 1)
pan:SetValue(0)
pan:SetScript('OnValueChanged', function(self, value) scroll:SetHorizontalScroll(value) end)
pan:Hide()
local selected = 1
local bookView = LanternBookView.Create(frame)
local playButton = CreateFrame('Button', nil, frame, 'UIPanelButtonTemplate')
playButton:SetSize(135, 32)
playButton:SetPoint('CENTER', 0, -20)
playButton:Hide()
local previousPage, nextPage, zoomOut, zoomIn
local function isBook(book)
    return book and book.bookStyle and book.pages[1] and not book.pages[1].image
end
local function completion(book)
    if book.audiobook then return audio.Percent(book) end
    if isBook(book) and db().textProgress[book.id] then
        return math.floor(math.min(1, db().textProgress[book.id]) * 100)
    end
    local reached = math.min(#book.pages, db().furthest[book.id] or db().positions[book.id] or 0)
    if #book.pages == 0 then return 0 end
    return math.floor(reached / #book.pages * 100)
end
local fitButton = CreateFrame('Button', 'LanternReaderFitMode', frame, 'UIPanelButtonTemplate')
fitButton:SetSize(100, 20)
fitButton:SetPoint('TOPLEFT', 10, -4)
local function saveTextPosition(book)
    local anchor = bookView:Bookmark()
    db().textBookmarks[book.id] = anchor
    db().positions[book.id] = anchor.source
    db().lastBookId = book.id
    db().textProgress[book.id] = math.max(db().textProgress[book.id] or 0, bookView:Progress(book))
    heading:SetText(book.title .. '  |  ' .. bookView.index .. '-' .. math.min(bookView.index + 1, #bookView.pages)
        .. '/' .. #bookView.pages .. '  |  ' .. completion(book) .. '%')
end
local function draw(keepScroll)
    db()
    fitButton:SetText(db().fitPage and 'Fit: Page' or 'Fit: Width')
    local book = LanternBooks[selected]
    local listening = book and book.audiobook or false
    playButton:SetShown(listening)
    fitButton:SetShown(not listening)
    zoomOut:SetShown(not listening)
    zoomIn:SetShown(not listening)
    previousPage:SetSize(listening and 115 or 80, 26)
    nextPage:ClearAllPoints()
    nextPage:SetPoint('BOTTOMLEFT', listening and 315 or 280, 20)
    nextPage:SetSize(listening and 115 or 80, 26)
    previousPage:SetText(listening and '< Chapter' or '< Page')
    nextPage:SetText(listening and 'Chapter >' or 'Page >')
    if not book then heading:SetText('Your library is empty'); body:SetText(''); return end
    if listening then
        bookView:Hide(); scroll:Hide(); pan:Hide()
        db().lastBookId = book.id
        local chapter = audio.Chapter(book)
        heading:SetText(book.title .. '\n\n' .. chapter .. '/' .. #book.pages .. '  |  ' .. book.pages[chapter].title)
        playButton:SetText(audio.IsPlaying(book) and 'Stop' or 'Play chapter')
        return
    end
    if isBook(book) then
        scroll:Hide(); pan:Hide(); picture:Hide(); body:Hide()
        fitButton:SetText('Book view'); fitButton:Disable()
        bookView:Layout(book, math.max(200, frame:GetWidth() - 48), math.max(160, frame:GetHeight() - 162), db().size,
            db().textBookmarks[book.id], db().positions[book.id])
        saveTextPosition(book)
        return
    end
    bookView:Hide(); scroll:Show(); fitButton:Enable()
    local index = math.max(1, math.min(LanternReaderDB.positions[book.id] or 1, #book.pages))
    LanternReaderDB.positions[book.id] = index
    LanternReaderDB.lastBookId = book.id
    LanternReaderDB.furthest[book.id] = math.max(index, LanternReaderDB.furthest[book.id] or 0)
    local page = book.pages[index]
    local viewportWidth = math.max(100, frame:GetWidth() - 80)
    local viewportHeight = math.max(100, frame:GetHeight() - 172)
    local oldVertical = keepScroll and scroll:GetVerticalScroll() or 0
    local oldHorizontal = keepScroll and scroll:GetHorizontalScroll() or 0
    local contentHeight, contentWidth
    heading:SetText(book.title .. '  |  ' .. index .. '/' .. #book.pages .. '  |  ' .. completion(book) .. '%')
    if page.image then
        body:Hide()
        picture:Show()
        picture:SetTexture(page.image)
        picture:SetTexCoord(0, page.u, 0, page.v)
        local baseWidth = viewportWidth
        if db().fitPage then baseWidth = math.min(baseWidth, viewportHeight * page.width / page.height) end
        local width = baseWidth * (LanternReaderDB.zoom or 1)
        local height = width * page.height / page.width
        picture:SetSize(width, height)
        content:SetSize(width, height)
        contentWidth, contentHeight = width, height
        pan:SetMinMaxValues(0, math.max(1, width - viewportWidth))
        pan:SetValue(math.min(oldHorizontal, math.max(0, width - viewportWidth)))
        pan:SetShown(width > viewportWidth)
    else
        picture:Hide()
        picture:SetTexture(nil)
        pan:Hide()
        body:Show()
        body:SetWidth(viewportWidth)
        body:SetFont(STANDARD_TEXT_FONT, LanternReaderDB.size or 17, '')
        body:SetText(page.title .. '\n\n' .. page.text)
        contentWidth, contentHeight = viewportWidth, math.max(1, body:GetStringHeight() + 20)
        content:SetSize(contentWidth, contentHeight)
    end
    scroll:SetHorizontalScroll(math.min(oldHorizontal, math.max(0, contentWidth - viewportWidth)))
    scroll:SetVerticalScroll(math.min(oldVertical, math.max(0, contentHeight - viewportHeight)))
end
audio.Refresh = function()
    local book = LanternBooks[selected]
    if frame:IsShown() and book and book.audiobook then draw() end
end
playButton:SetScript('OnClick', function()
    local book = LanternBooks[selected]
    if not book or not book.audiobook then return end
    if audio.IsPlaying(book) then audio.Stop(); draw()
    else audio.Play(book) end
end)
fitButton:SetScript('OnClick', function()
    db().fitPage = not db().fitPage
    db().zoom = 1
    if LanternReaderFitPage then LanternReaderFitPage:SetChecked(db().fitPage) end
    draw()
end)
frame:SetScript('OnSizeChanged', function(self, width, height)
    db().width, db().height = width, height
    if self:IsShown() then draw(true) end
end)
local grip = CreateFrame('Button', 'LanternReaderResizeGrip', frame)
grip:SetSize(22, 22)
grip:SetPoint('BOTTOMRIGHT', -2, 2)
grip:SetNormalTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up')
grip:SetHighlightTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight')
grip:SetPushedTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down')
grip:SetScript('OnMouseDown', function(self, button) if button == 'LeftButton' then frame:StartSizing('BOTTOMRIGHT') end end)
grip:SetScript('OnMouseUp', function() frame:StopMovingOrSizing() end)
for _, side in ipairs({'LEFT', 'RIGHT'}) do
    local edge = CreateFrame('Button', nil, frame)
    edge:SetWidth(8)
    edge:SetPoint('TOP' .. side, frame, 'TOP' .. side, 0, -30)
    edge:SetPoint('BOTTOM' .. side, frame, 'BOTTOM' .. side, 0, 30)
    edge:SetScript('OnMouseDown', function(self, mouseButton)
        if mouseButton == 'LeftButton' then frame:StartSizing(side) end
    end)
    edge:SetScript('OnMouseUp', function() frame:StopMovingOrSizing() end)
end
frame:SetScript('OnHide', function(self) self:StopMovingOrSizing(); self:EnableKeyboard(false) end)
local function button(label, x, width, action)
    local b = CreateFrame('Button', nil, frame, 'UIPanelButtonTemplate')
    b:SetSize(width, 26)
    b:SetPoint('BOTTOMLEFT', x, 20)
    b:SetText(label)
    b:SetScript('OnClick', action)
    return b
end
button('Book <', 20, 75, function() selected = math.max(1, selected - 1); draw() end)
button('Book >', 100, 75, function() selected = math.min(#LanternBooks, selected + 1); draw() end)
local function turn(delta)
    local book = LanternBooks[selected]
    if book and book.audiobook then audio.Move(book, delta); return end
    if isBook(book) then
        if bookView:Turn(delta) then saveTextPosition(book) end
        return
    end
    if book then LanternReaderDB.positions[book.id] = (LanternReaderDB.positions[book.id] or 1) + delta; draw() end
end
bookView.onTurn = turn
local function updateKeyboard()
    frame:EnableKeyboard(frame:IsShown() and db().hotkeys and not InCombatLockdown())
    if not InCombatLockdown() then frame:SetPropagateKeyboardInput(true) end
end
frame:SetScript('OnShow', updateKeyboard)
frame:SetScript('OnKeyDown', function(self, key)
    -- Do not consume movement/chat shortcuts or invoke restricted propagation in combat.
    if InCombatLockdown() then return end
    local focused = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    if not self:IsShown() or not db().hotkeys or focused or IsModifierKeyDown() then
        self:SetPropagateKeyboardInput(true)
        return
    end
    local previous = db().keyPair == 'pages' and 'PAGEUP' or 'LEFT'
    local following = db().keyPair == 'pages' and 'PAGEDOWN' or 'RIGHT'
    local handled = key == previous or key == following
    self:SetPropagateKeyboardInput(not handled)
    if handled then turn(key == previous and -1 or 1) end
end)
frame:SetScript('OnKeyUp', function(self) if not InCombatLockdown() then self:SetPropagateKeyboardInput(true) end end)
previousPage = button('< Page', 195, 80, function() turn(-1) end)
nextPage = button('Page >', 280, 80, function() turn(1) end)
local function zoom(delta)
    local book = LanternBooks[selected]
    if book and book.pages[LanternReaderDB.positions[book.id] or 1].image then
        LanternReaderDB.zoom = math.max(1, math.min(3, (LanternReaderDB.zoom or 1) + delta * 0.25))
    else
        LanternReaderDB.size = math.max(12, math.min(28, (LanternReaderDB.size or 17) + delta))
    end
    draw()
end
zoomOut = button('Zoom -', 395, 80, function() zoom(-1) end)
zoomIn = button('Zoom +', 480, 80, function() zoom(1) end)
local function toggle()
    if frame:IsShown() then frame:Hide(); return end
    if db().hideInCombat and InCombatLockdown() then
        print('Lantern Reader: hidden during combat. Change this in settings.')
        return
    end
    draw()
    frame:Show()
end

local library = CreateFrame('Frame', 'LanternReaderLibrary', UIParent, 'BasicFrameTemplateWithInset')
library:SetSize(620, 640)
library:SetPoint('CENTER')
library:SetClampedToScreen(true)
library:SetMovable(true)
library:EnableMouse(true)
library:RegisterForDrag('LeftButton')
library:SetScript('OnDragStart', library.StartMoving)
library:SetScript('OnDragStop', library.StopMovingOrSizing)
library.TitleText:SetText('Lantern Reader - Library')
library:Hide()
tinsert(UISpecialFrames, 'LanternReaderLibrary')
local libraryNote = library:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
libraryNote:SetPoint('TOPLEFT', 20, -45)
libraryNote:SetText('Choose a book to resume. Progress is based on the furthest page reached.')
local listScroll = CreateFrame('ScrollFrame', nil, library, 'UIPanelScrollFrameTemplate')
listScroll:SetPoint('TOPLEFT', 20, -80)
listScroll:SetPoint('BOTTOMRIGHT', -44, 24)
local listContent = CreateFrame('Frame', nil, listScroll)
listContent:SetSize(550, 1)
listScroll:SetScrollChild(listContent)
local rows = {}
local function openBook(index)
    if db().hideInCombat and InCombatLockdown() then
        print('Lantern Reader: hidden during combat. Try again after combat.')
        return
    end
    if not LanternBooks[index] or #LanternBooks[index].pages == 0 then return end
    selected = index
    library:Hide()
    draw()
    frame:Show()
end
local function openLibrary()
    frame:Hide()
    library:Show()
    libraryNote:SetText(#LanternBooks == 0 and 'Your library is empty. Export books from the desktop importer.'
        or #LanternBooks .. ' books  |  Click to open. Hover for details. Gold marks your last book.')
    for _, row in ipairs(rows) do row:Hide() end
    for i, book in ipairs(LanternBooks) do
        local row = rows[i]
        if not row then
            row = CreateFrame('Button', 'LanternReaderLibraryBook' .. i, listContent)
            row:SetSize(128, 168)
            local background = row:CreateTexture(nil, 'BACKGROUND')
            background:SetAllPoints()
            background:SetColorTexture(0.08, 0.06, 0.04, 0.85)
            local slot = row:CreateTexture(nil, 'BORDER')
            slot:SetTexture('Interface\\Buttons\\UI-EmptySlot')
            slot:SetSize(82, 82)
            slot:SetPoint('TOP', 0, -3)
            row.icon = row:CreateTexture(nil, 'ARTWORK')
            row.icon:SetTexture('Interface\\Icons\\INV_Misc_Book_09')
            row.icon:SetSize(60, 60)
            row.icon:SetPoint('TOP', 0, -14)
            row.border = row:CreateTexture(nil, 'OVERLAY')
            row.border:SetTexture('Interface\\Buttons\\UI-ActionButton-Border')
            row.border:SetBlendMode('ADD')
            row.border:SetSize(100, 100)
            row.border:SetPoint('TOP', 0, 5)
            row:SetHighlightTexture('Interface\\Buttons\\ButtonHilight-Square', 'ADD')
            row.title = row:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
            row.title:SetPoint('TOP', 0, -85)
            row.title:SetWidth(116)
            row.title:SetHeight(38)
            row.title:SetJustifyH('CENTER')
            row.progress = row:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
            row.progress:SetPoint('TOP', 0, -126)
            row.details = row:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
            row.details:SetPoint('BOTTOM', 0, 5)
            row.details:SetWidth(116)
            local track = row:CreateTexture(nil, 'BACKGROUND')
            track:SetColorTexture(0.2, 0.18, 0.12, 1)
            track:SetPoint('TOPLEFT', 8, -144)
            track:SetSize(112, 4)
            row.bar = row:CreateTexture(nil, 'ARTWORK')
            row.bar:SetColorTexture(0.75, 0.58, 0.23, 1)
            row.bar:SetPoint('TOPLEFT', 8, -144)
            rows[i] = row
        end
        row:ClearAllPoints()
        row:SetPoint('TOPLEFT', ((i - 1) % 4) * 138, -math.floor((i - 1) / 4) * 178)
        row.title:SetText(book.title)
        local percent = completion(book)
        row.progress:SetText(percent .. '%')
        row.bar:SetSize(math.max(1, 112 * percent / 100), 4)
        row.bar:SetShown(percent > 0)
        local position = math.min(#book.pages, db().positions[book.id] or 0)
        local lastOpened = book.id == db().lastBookId
        row.details:SetText(book.audiobook and 'Audiobook'
            or (lastOpened and 'Last opened' or (percent == 100 and 'Completed' or (position == 0 and 'Unread' or 'Reading'))))
        row.border:SetVertexColor(lastOpened and 1 or 0.25, lastOpened and 0.75 or 0.65, lastOpened and 0.15 or 0.35)
        row.border:SetShown(lastOpened or percent == 100)
        local bookIndex = i
        row:SetScript('OnClick', function() openBook(bookIndex) end)
        row:SetScript('OnEnter', function(self)
            GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
            GameTooltip:AddLine(book.title, 1, 0.82, 0, true)
            GameTooltip:AddLine(book.audiobook and ('Chapter ' .. audio.Chapter(book) .. ' / ' .. #book.pages)
                or isBook(book) and (position == 0 and 'Not started - reflowable text' or 'Resume reading - reflowable text')
                or ((position == 0 and 'Not started' or 'Resume page ' .. position) .. ' / ' .. #book.pages .. ' pages'), 1, 1, 1)
            GameTooltip:AddLine(percent .. (book.audiobook and '% - chapter progress' or '% - furthest page reached'), 0.7, 0.8, 0.7)
            GameTooltip:AddLine('Click to open this book', 1, 1, 1)
            GameTooltip:Show()
        end)
        row:SetScript('OnLeave', function() GameTooltip:Hide() end)
        row:Show()
    end
    listContent:SetHeight(math.max(1, math.ceil(#LanternBooks / 4) * 178))
    listScroll:SetVerticalScroll(0)
end
local libraryButton = CreateFrame('Button', 'LanternReaderLibraryButton', frame, 'UIPanelButtonTemplate')
libraryButton:SetSize(75, 20)
libraryButton:SetPoint('TOPLEFT', 115, -4)
libraryButton:SetText('Library')
libraryButton:SetScript('OnClick', openLibrary)

local function openNamedBook(query)
    query = query:match('^%s*(.-)%s*$')
    if query:sub(1, 1) == '"' and query:sub(-1) == '"' then query = query:sub(2, -2) end
    query = query:lower()
    local exact, partial = {}, {}
    for i, book in ipairs(LanternBooks) do
        local title = book.title:lower()
        if title == query then table.insert(exact, i)
        elseif title:find(query, 1, true) then table.insert(partial, i) end
    end
    local matches = #exact > 0 and exact or partial
    if #matches == 1 then openBook(matches[1])
    else
        print(#matches == 0 and 'Lantern Reader: no matching book. Choose one from the library.'
            or 'Lantern Reader: more than one book matches. Use its full title or choose from the library.')
        openLibrary()
    end
end

local category, panel, minimap
local function openSettings()
    if category and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(category:GetID())
    elseif panel and InterfaceOptionsFrame_OpenToCategory then
        InterfaceOptionsFrame_OpenToCategory(panel)
    end
end

local function createMacro()
    if InCombatLockdown() then
        print('Lantern Reader: create your macro after combat ends.')
        return
    end
    local name, macroBody = 'Lantern Reader', '/lantern'
    local index = GetMacroIndexByName(name)
    if index and index > 0 then
        local _, _, existing = GetMacroInfo(index)
        if existing ~= macroBody and existing ~= macroBody .. '\n' then
            print('Lantern Reader: a different macro already uses this name. Rename it in /macro first.')
            return
        end
        EditMacro(index, name, ICON, macroBody)
    else
        local count = GetNumMacros()
        if count >= (MAX_ACCOUNT_MACROS or 120) then
            print('Lantern Reader: your account macro slots are full. Free a slot in /macro first.')
            return
        end
        index = CreateMacro(name, ICON, macroBody, false)
    end
    if index then
        PickupMacro(index)
        print('Lantern Reader: place the arcane tablet macro on your action bar.')
    end
end

local function positionMinimap()
    local angle = math.rad(db().minimapAngle)
    minimap:ClearAllPoints()
    minimap:SetPoint('CENTER', Minimap, 'CENTER', math.cos(angle) * (Minimap:GetWidth() / 2 + 8), math.sin(angle) * (Minimap:GetHeight() / 2 + 8))
end

local function setup()
    local config = db()
    selected = 1
    for i, book in ipairs(LanternBooks) do
        if book.id == config.lastBookId then selected = i; break end
    end
    frame:SetScale(config.scale)
    frame:SetSize(math.max(620, math.min(1600, config.width)), math.max(400, math.min(1200, config.height)))
    minimap = CreateFrame('Button', 'LanternReaderMinimapButton', Minimap)
    minimap:SetSize(32, 32)
    minimap:SetFrameStrata('MEDIUM')
    minimap:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    minimap:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
    minimap:RegisterForDrag('LeftButton')
    local icon = minimap:CreateTexture(nil, 'ARTWORK')
    icon:SetTexture(ICON)
    icon:SetSize(22, 22)
    icon:SetPoint('CENTER')
    local border = minimap:CreateTexture(nil, 'OVERLAY')
    border:SetTexture('Interface\\Minimap\\MiniMap-TrackingBorder')
    border:SetSize(54, 54)
    border:SetPoint('TOPLEFT')
    minimap:SetHighlightTexture('Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight')
    minimap:SetScript('OnClick', function(self, mouseButton)
        if mouseButton == 'RightButton' then openSettings() else toggle() end
    end)
    minimap:SetScript('OnEnter', function(self)
        GameTooltip:SetOwner(self, 'ANCHOR_LEFT')
        GameTooltip:AddLine('Lantern Reader')
        GameTooltip:AddLine('Left-click: read books', 1, 1, 1)
        GameTooltip:AddLine('Right-click: settings', 1, 1, 1)
        GameTooltip:AddLine('Drag: move around the minimap', 1, 1, 1)
        GameTooltip:Show()
    end)
    minimap:SetScript('OnLeave', function() GameTooltip:Hide() end)
    minimap:SetScript('OnDragStart', function(self)
        GameTooltip:Hide()
        self:SetScript('OnUpdate', function()
            local x, y = GetCursorPosition()
            local cx, cy = Minimap:GetCenter()
            local scale = Minimap:GetEffectiveScale()
            db().minimapAngle = math.deg(math.atan2(y / scale - cy, x / scale - cx))
            positionMinimap()
        end)
    end)
    minimap:SetScript('OnDragStop', function(self) self:SetScript('OnUpdate', nil) end)
    positionMinimap()
    minimap:SetShown(config.showMinimap)

    panel = CreateFrame('Frame', 'LanternReaderSettingsPanel', UIParent)
    panel.name = 'Lantern Reader'
    panel:Hide()
    local title = panel:CreateFontString(nil, 'ARTWORK', 'GameFontNormalLarge')
    title:SetPoint('TOPLEFT', 20, -20)
    title:SetText('Lantern Reader')
    local help = panel:CreateFontString(nil, 'ARTWORK', 'GameFontHighlight')
    help:SetPoint('TOPLEFT', 20, -55)
    help:SetText('Your library in Azeroth. Open with /lantern or the arcane tablet button.')
    local function checkbox(name, label, y, key, apply)
        local check = CreateFrame('CheckButton', name, panel, 'UICheckButtonTemplate')
        check:SetPoint('TOPLEFT', 20, y)
        check.Text:SetText(label)
        check:SetScript('OnShow', function(self) self:SetChecked(db()[key]) end)
        check:SetScript('OnClick', function(self) db()[key] = self:GetChecked() and true or false; apply(db()[key]) end)
    end
    checkbox('LanternReaderShowMinimap', 'Show minimap button', -90, 'showMinimap', function(value) minimap:SetShown(value) end)
    checkbox('LanternReaderHideCombat', 'Hide the reader during combat', -130, 'hideInCombat', function(value)
        if value and InCombatLockdown() then frame:Hide() end
    end)
    local size = CreateFrame('Slider', 'LanternReaderScale', panel, 'OptionsSliderTemplate')
    size:SetPoint('TOPLEFT', 25, -205)
    size:SetWidth(260)
    size:SetMinMaxValues(0.7, 1.4)
    size:SetValueStep(0.05)
    size:SetObeyStepOnDrag(true)
    _G[size:GetName() .. 'Low']:SetText('70%')
    _G[size:GetName() .. 'High']:SetText('140%')
    size:SetScript('OnValueChanged', function(self, value)
        db().scale = value
        frame:SetScale(value)
        _G[self:GetName() .. 'Text']:SetText('Reader scale: ' .. math.floor(value * 100 + 0.5) .. '%')
    end)
    size:SetScript('OnShow', function(self) self:SetValue(db().scale) end)
    size:SetValue(config.scale)
    local function action(label, y, callback)
        local b = CreateFrame('Button', nil, panel, 'UIPanelButtonTemplate')
        b:SetSize(230, 30)
        b:SetPoint('TOPLEFT', 20, y)
        b:SetText(label)
        b:SetScript('OnClick', callback)
    end
    action('Open / close reader', -265, toggle)
    action('Create arcane tablet macro', -310, createMacro)
    local preview = panel:CreateTexture(nil, 'ARTWORK')
    preview:SetTexture(ICON)
    preview:SetSize(32, 32)
    preview:SetPoint('TOPLEFT', 265, -309)
    action('Reset window and minimap position', -360, function()
        frame:ClearAllPoints()
        frame:SetPoint('CENTER')
        frame:SetSize(620, 650)
        db().minimapAngle = 220
        positionMinimap()
    end)
    checkbox('LanternReaderFitPage', 'Fit entire PDF page (off: fit width)', -405, 'fitPage', function()
        db().zoom = 1
        if frame:IsShown() then draw() end
    end)
    checkbox('LanternReaderHotkeys', 'Enable page hotkeys while reading (outside combat)', -445, 'hotkeys', updateKeyboard)
    local keys = CreateFrame('Button', 'LanternReaderPageKeys', panel, 'UIPanelButtonTemplate')
    keys:SetSize(300, 28)
    keys:SetPoint('TOPLEFT', 25, -490)
    local function keyLabel()
        keys:SetText(db().keyPair == 'pages' and 'Page keys: Page Up / Page Down' or 'Page keys: Left / Right arrows')
    end
    keys:SetScript('OnShow', keyLabel)
    keys:SetScript('OnClick', function()
        db().keyPair = db().keyPair == 'pages' and 'arrows' or 'pages'
        keyLabel()
    end)
    keyLabel()
    if Settings and Settings.RegisterCanvasLayoutCategory then
        category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end

local settingsButton = CreateFrame('Button', nil, frame, 'UIPanelButtonTemplate')
settingsButton:SetSize(80, 20)
settingsButton:SetPoint('TOPRIGHT', -35, -4)
settingsButton:SetText('Settings')
settingsButton:SetScript('OnClick', openSettings)
local events = CreateFrame('Frame')
events:RegisterEvent('ADDON_LOADED')
events:RegisterEvent('PLAYER_REGEN_DISABLED')
events:RegisterEvent('PLAYER_REGEN_ENABLED')
events:SetScript('OnEvent', function(self, event, name)
    if event == 'ADDON_LOADED' and name == (addonName or 'LanternReader') then
        setup()
        self:UnregisterEvent('ADDON_LOADED')
    elseif event == 'PLAYER_REGEN_DISABLED' then
        frame:EnableKeyboard(false)
        if db().hideInCombat then frame:Hide() end
    elseif event == 'PLAYER_REGEN_ENABLED' then
        updateKeyboard()
    end
end)
SLASH_LANTERNREADER1 = '/lantern'
SLASH_LANTERNREADER2 = '/lanternreader'
SlashCmdList.LANTERNREADER = function(message)
    local command = (message or ''):lower():match('^%s*(.-)%s*$')
    if command == 'settings' then openSettings()
    elseif command == 'macro' then createMacro()
    elseif command == 'library' then openLibrary()
    elseif command == 'stop' then audio.Stop(); audio.Refresh()
    elseif command ~= '' then openNamedBook(message)
    else library:Hide(); toggle() end
end
