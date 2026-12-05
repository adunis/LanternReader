-- Two-page text layout. Bookmarks refer to original text offsets, not screen pages.
LanternBookView = {}
local function boundary(text, count)
    while count > 0 and count < #text do
        local nextByte = text:byte(count + 1)
        if nextByte < 128 or nextByte >= 192 then break end
        count = count - 1
    end
    if text:sub(count, count) == '|' and text:sub(count + 1, count + 1) == '|' then count = count - 1 end
    return count
end

function LanternBookView.Paginate(book, height, measure)
    local result = {}
    for source, original in ipairs(book.pages) do
        local text, offset = original.text or '', 1
        while offset <= #text do
            local remaining = text:sub(offset)
            local low, high, best = 1, #remaining, 0
            while low <= high do
                local mid = math.floor((low + high) / 2)
                if measure(remaining:sub(1, boundary(remaining, mid))) <= height then best = mid; low = mid + 1 else high = mid - 1 end
            end
            best = boundary(remaining, best)
            if best <= 0 then
                best = 1
                while best < #remaining and remaining:byte(best + 1) >= 128 and remaining:byte(best + 1) < 192 do best = best + 1 end
            end
            if best < #remaining then
                local whitespace
                for pos in remaining:sub(1, best):gmatch('()%s') do whitespace = pos end
                if whitespace and whitespace > best * 0.5 then best = whitespace end
            end
            result[#result + 1] = {text = remaining:sub(1, best), title = original.title or '', source = source,
                offset = offset, finish = offset + best - 1, length = #text}
            offset = offset + best
        end
    end
    return result
end

function LanternBookView.Create(parent)
    local view = {pages = {}, index = 1}
    local root = CreateFrame('Frame', 'LanternReaderBookSpread', parent)
    root:SetPoint('TOPLEFT', 24, -82)
    view.root = root
    local sheet = CreateFrame('Frame', nil, root)
    sheet:SetPoint('TOPLEFT')
    local shadow = sheet:CreateTexture(nil, 'BACKGROUND')
    shadow:SetColorTexture(0, 0, 0, 0.5)
    shadow:SetPoint('TOPLEFT', 4, -5)
    local paper = sheet:CreateTexture(nil, 'BORDER')
    paper:SetAllPoints()
    paper:SetColorTexture(0.97, 0.94, 0.85, 1)
    local spine = sheet:CreateTexture(nil, 'ARTWORK')
    spine:SetColorTexture(0.32, 0.24, 0.13, 0.35)
    spine:SetPoint('TOP', 0, -4)
    spine:SetPoint('BOTTOM', 0, 4)
    spine:SetWidth(3)
    for i = 1, 6 do
        for _, direction in ipairs({-1, 1}) do
            local shade = sheet:CreateTexture(nil, 'ARTWORK')
            shade:SetColorTexture(0.32, 0.24, 0.13, 0.12 * (7 - i) / 6)
            shade:SetPoint('TOP', direction * (i * 3), -4)
            shade:SetPoint('BOTTOM', direction * (i * 3), 4)
            shade:SetWidth(3)
        end
    end
    local leaves = {}
    for side = 1, 2 do
        local leaf = {}
        leaf.title = sheet:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
        leaf.title:SetTextColor(0.3, 0.23, 0.15)
        leaf.title:SetHeight(18)
        leaf.body = sheet:CreateFontString(nil, 'OVERLAY')
        leaf.body:SetTextColor(0.06, 0.045, 0.025)
        leaf.body:SetJustifyH('LEFT')
        leaf.body:SetJustifyV('TOP')
        leaf.body:SetSpacing(3)
        leaf.number = sheet:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
        leaf.number:SetTextColor(0.3, 0.23, 0.15)
        leaf.click = CreateFrame('Button', nil, sheet)
        leaf.click:SetScript('OnClick', function() if view.onTurn then view.onTurn(side == 1 and -1 or 1) end end)
        leaves[side] = leaf
    end
    local measure = root:CreateFontString(nil, 'OVERLAY')
    measure:SetSpacing(3)
    measure:Hide()

    function view:StopAnimation()
        root:SetScript('OnUpdate', nil)
        sheet:SetAlpha(1)
        sheet:ClearAllPoints()
        sheet:SetPoint('TOPLEFT', 0, 0)
    end
    function view:Display(index)
        self:StopAnimation()
        self.index = math.max(1, math.min(index, math.max(1, #self.pages)))
        for side, leaf in ipairs(leaves) do
            local page = self.pages[self.index + side - 1]
            leaf.title:SetText(page and page.title or '')
            leaf.body:SetText(page and page.text or '')
            leaf.number:SetText(page and tostring(self.index + side - 1) or '')
        end
    end
    function view:Layout(book, width, height, size, bookmark, legacyIndex)
        local key = book.id .. ':' .. math.floor(width) .. ':' .. math.floor(height) .. ':' .. size
        if self.key ~= key then
            root:SetSize(width, height)
            sheet:SetSize(width, height)
            shadow:SetSize(width, height)
            local column = width / 2 - 44
            local textHeight = math.max(60, height - 88)
            measure:SetFont(STANDARD_TEXT_FONT, size, '')
            measure:SetWidth(column)
            self.pages = LanternBookView.Paginate(book, textHeight, function(text)
                measure:SetText(text)
                return measure:GetStringHeight()
            end)
            for side, leaf in ipairs(leaves) do
                local x = (side - 1) * width / 2 + 22
                leaf.title:ClearAllPoints(); leaf.title:SetPoint('TOPLEFT', x, -14); leaf.title:SetWidth(column)
                leaf.body:ClearAllPoints(); leaf.body:SetPoint('TOPLEFT', x, -42)
                leaf.body:SetFont(STANDARD_TEXT_FONT, size, '')
                leaf.body:SetWidth(column)
                leaf.number:ClearAllPoints(); leaf.number:SetPoint('BOTTOMLEFT', x, 14); leaf.number:SetWidth(column)
                leaf.click:ClearAllPoints(); leaf.click:SetPoint('TOPLEFT', x - 10, -8)
                leaf.click:SetSize(column + 20, height - 16)
            end
            self.key = key
        end
        local source, offset = bookmark and bookmark.source or legacyIndex or 1, bookmark and bookmark.offset or 1
        local found = 1
        for i, page in ipairs(self.pages) do
            if page.source < source or (page.source == source and page.offset <= offset) then found = i end
        end
        self:Display(found)
        root:Show()
    end
    function view:Turn(delta)
        local target = self.index + delta * 2
        if delta > 0 and self.index + 1 >= #self.pages then return false end
        target = math.max(1, math.min(target, #self.pages))
        if target == self.index then return false end
        self:Display(target)
        local elapsed = 0
        root:SetScript('OnUpdate', function(_, dt)
            elapsed = elapsed + dt
            local t = math.min(1, elapsed / 0.2)
            sheet:SetAlpha(0.35 + t * 0.65)
            sheet:ClearAllPoints()
            sheet:SetPoint('TOPLEFT', delta * 12 * (1 - t), 0)
            if t == 1 then self:StopAnimation() end
        end)
        return true
    end
    function view:Bookmark()
        local page = self.pages[self.index]
        return page and {source = page.source, offset = page.offset} or {source = 1, offset = 1}
    end
    function view:Progress(book)
        local page = self.pages[math.min(self.index + 1, #self.pages)]
        return page and ((page.source - 1 + page.finish / math.max(1, page.length)) / math.max(1, #book.pages)) or 0
    end
    function view:Hide() self:StopAnimation(); root:Hide() end
    root:SetScript('OnHide', function() view:StopAnimation() end)
    root:Hide()
    return view
end
