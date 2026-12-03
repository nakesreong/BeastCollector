local _, addon = ...

-- ============================================================================
-- BeastCollector — UI.lua
-- Интерфейс в стиле окна «Коллекции -> Модели» (WardrobeCollectionFrame):
--   1. Шапка с медальоном, прогресс-баром, поиском и фильтром ролей
--   2. Верхний ряд круглых кнопок семейств зверей (61 семейство с прокруткой
--      колёсиком / стрелками < > и быстрой палитрой всех семейств)
--   3. Сетка 6x3 (18 карточек) с живыми 3D-превьюшками (PlayerModel) и пагинацией
--   4. Правый боковой тултип-док (Side Inspector) при клике на превьюшку:
--      крупная вращаемая 3D-модель, что умеет, список мобов, где водится,
--      кнопка «Проложить путь к»
--   5. Интеграция с CollectionsJournal + /bc + иконка у миникарты (LibDBIcon)
-- ============================================================================

local LibStub = _G.LibStub
local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
local LDBIcon = LibStub and LibStub("LibDBIcon-1.0", true)

local GRID_COLS = 6
local GRID_ROWS = 3
local PAGE_SIZE = GRID_COLS * GRID_ROWS -- 18 моделей на страницу (как в Гардеробе!)

local ICON_READY  = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14:0:0|t"
local ICON_STAR   = "|TInterface\\COMMON\\ReputationStar:13:13:0:0:32:32:0:16:0:16|t"
local ICON_PAW    = "|TInterface\\ICONS\\Ability_Hunter_BeastMastery:14:14:0:0|t"
local ICON_BOOK   = "|TInterface\\ICONS\\INV_Misc_Book_09:14:14:0:0|t"
local ICON_PIN    = "|TInterface\\ICONS\\Ability_Spy:14:14:0:0|t"
local ICON_CB_ON  = "|TInterface\\Buttons\\UI-CheckBox-Check:14:14:0:0|t "
local ICON_CB_OFF = "|TInterface\\Buttons\\UI-CheckBox-Up:14:14:0:0|t "

local ui = {
    viewMode = "BEASTS", -- "BEASTS" или "TOMES"
    selectedSpec = "ALL",
    selectedFamily = "ALL",
    selectedRole = "ALL",
    selectedCheckFilters = {},
    selectedTomeFilter = nil,
    onlyUncollected = false,
    searchText = "",
    currentPage = 1,
    totalPages = 1,
    selectedBeast = nil,
    selectedTome = nil,
    filteredBeasts = {},
    filteredTomes = {},
    specGroups = {},
    gridCards = {},
}

local SHORT_FAMILY_NAMES = {
    clefthoof       = "Копытни",
    raptor          = "Ящеры",
    feathermane     = "Шерстоперые",
    lesserdragonkin = "Малые дракониды",
    whiptail        = "Хлыстохвосты",
    carapid         = "Панцирники",
    bat             = "Летучие мыши",
    birdofprey      = "Хищные птицы",
    boar            = "Вепри",
    carrionbird     = "Падальщики",
    cat             = "Кошки и Тигры",
    fox             = "Лисицы",
    gruffhorn       = "Грубороги",
    hopper          = "Прыгуны и Жабы",
    monkey          = "Обезьяны",
    oxen            = "Быки и Яки",
    ray             = "Скаты Пустоты",
    riverbeast      = "Речные чудища",
    scalehide       = "Чешуешкурые",
    tallstrider     = "Долгоноги",
    waterfowl       = "Чирки и Журавли",
    lizard          = "Ящерицы",
}

local function GetShortFamilyName(fam)
    if not fam then return "" end
    if addon:IsEnglish() then
        return fam.nameEN or fam.name or ""
    end
    if SHORT_FAMILY_NAMES[fam.id] then
        return SHORT_FAMILY_NAMES[fam.id]
    end
    local clean = string.gsub(fam.name or "", "%s*%b()", "")
    return strtrim(clean)
end

local function GetFamilyDropdownText(fam)
    if not fam then return "" end
    local base = GetShortFamilyName(fam)
    local icStr = fam.icon and ("|T" .. tostring(fam.icon) .. ":14:14:0:0:64:64:5:59:5:59|t ") or ""
    local isEN = addon:IsEnglish()
    local suffix = ""
    if fam.exotic and fam.tome then
        suffix = isEN and " |cff00ccff(Exotic, Tome)|r" or " |cff00ccff(Экзот, Фолиант)|r"
    elseif fam.exotic then
        suffix = isEN and " |cff00ccff(Exotic)|r" or " |cff00ccff(Экзот)|r"
    elseif fam.tome then
        suffix = isEN and " |cffffaa00(Tome)|r" or " |cffffaa00(Фолиант)|r"
    end
    return icStr .. base .. suffix
end

-- ============================================================================
-- БАЗОВЫЕ ХЕЛПЕРЫ ОФОРМЛЕНИЯ В СТИЛЕ ГАРДЕРОБА BLIZZARD / ELVUI
-- ============================================================================
local function ApplyBackdrop(frame, bgR, bgG, bgB, bgA, brR, brG, brB, brA)
    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 1,
    })
    frame:SetBackdropColor(bgR or 0.07, bgG or 0.06, bgB or 0.05, bgA or 0.96)
    frame:SetBackdropBorderColor(brR or 0.28, brG or 0.24, brB or 0.18, brA or 1.0)
end

local function CreateWardrobeButton(parent, width, height, text, isGoldAccent)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width, height)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    if isGoldAccent then
        ApplyBackdrop(btn, 0.20, 0.14, 0.04, 0.96, 0.88, 0.68, 0.16, 1.0)
        btn.defaultBg = { 0.20, 0.14, 0.04, 0.96 }
        btn.defaultBorder = { 0.88, 0.68, 0.16, 1.0 }
    else
        ApplyBackdrop(btn, 0.12, 0.11, 0.10, 0.96, 0.30, 0.27, 0.22, 1.0)
        btn.defaultBg = { 0.12, 0.11, 0.10, 0.96 }
        btn.defaultBorder = { 0.30, 0.27, 0.22, 1.0 }
    end

    btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    btn.label:SetPoint("LEFT", btn, "LEFT", 4, 0)
    btn.label:SetPoint("RIGHT", btn, "RIGHT", -4, 0)
    btn.label:SetJustifyH("CENTER")
    btn.label:SetWordWrap(false)
    btn.label:SetText(text or "")
    if isGoldAccent then
        btn.label:SetTextColor(1.0, 0.86, 0.22, 1.0)
    else
        btn.label:SetTextColor(0.92, 0.90, 0.85, 1.0)
    end

    btn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(0.24, 0.19, 0.08, 0.98)
        self:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
        self.label:SetTextColor(1.0, 0.92, 0.40, 1.0)
    end)
    btn:SetScript("OnLeave", function(self)
        if self.isActiveTab then
            self:SetBackdropColor(0.22, 0.17, 0.06, 0.98)
            self:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
            self.label:SetTextColor(1.0, 0.86, 0.20, 1.0)
        else
            self:SetBackdropColor(unpack(self.defaultBg))
            self:SetBackdropBorderColor(unpack(self.defaultBorder))
            if isGoldAccent then
                self.label:SetTextColor(1.0, 0.86, 0.22, 1.0)
            else
                self.label:SetTextColor(0.92, 0.90, 0.85, 1.0)
            end
        end
    end)

    function btn:SetText(str)
        self.label:SetText(str or "")
    end

    function btn:SetActiveTab(active)
        self.isActiveTab = active
        if active then
            self:SetBackdropColor(0.22, 0.17, 0.06, 0.98)
            self:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
            self.label:SetTextColor(1.0, 0.86, 0.20, 1.0)
        else
            self:SetBackdropColor(unpack(self.defaultBg))
            self:SetBackdropBorderColor(unpack(self.defaultBorder))
            if isGoldAccent then
                self.label:SetTextColor(1.0, 0.86, 0.22, 1.0)
            else
                self.label:SetTextColor(0.92, 0.90, 0.85, 1.0)
            end
        end
    end

    return btn
end

-- ============================================================================
-- ПРОГРЕВ КЭША CREATURE И ТОЧНЫЙ РЕНДЕР 3D-МОДЕЛИ (PlayerModel:SetCreature)
-- ============================================================================
local hiddenWarmTooltip = nil
local function WarmCreatureCache(npcID)
    if not npcID then return end
    if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        pcall(C_TooltipInfo.GetHyperlink, string.format("unit:Creature-0-0-0-0-%d-0000000000", npcID))
    end
    if not hiddenWarmTooltip then
        hiddenWarmTooltip = CreateFrame("GameTooltip", "BeastCollectorWarmTooltip", nil, "GameTooltipTemplate")
        hiddenWarmTooltip:SetOwner(WorldFrame, "ANCHOR_NONE")
    end
    pcall(hiddenWarmTooltip.SetHyperlink, hiddenWarmTooltip, string.format("unit:Creature-0-0-0-0-%d", npcID))
end

local function ApplyBeastToModel(modelFrame, beast, facing)
    if not modelFrame or not beast or not beast.npcID then return end
    local targetRotation = facing or 0.42
    modelFrame.currentBeastID = beast.id
    modelFrame.currentNpcID = beast.npcID
    modelFrame.targetRotation = targetRotation

    if not modelFrame.bcHookedLoaded then
        modelFrame.bcHookedLoaded = true
        modelFrame:HookScript("OnModelLoaded", function(self)
            if self.SetRotation and self.targetRotation then
                pcall(self.SetRotation, self, self.targetRotation)
            end
        end)
    end

    WarmCreatureCache(beast.npcID)

    local function TryApplyCreature(clearFirst)
        if not modelFrame:IsShown() or modelFrame.currentBeastID ~= beast.id then return end
        if clearFirst then
            modelFrame:ClearModel()
        end
        pcall(modelFrame.SetCreature, modelFrame, beast.npcID)
        if modelFrame.SetRotation then
            pcall(modelFrame.SetRotation, modelFrame, targetRotation)
        end
    end

    TryApplyCreature(true)

    -- Если запись Creature ещё летела с сервера в кэш, повторяем через 150мс и 450мс
    C_Timer.After(0.15, function()
        if not modelFrame:IsShown() or modelFrame.currentBeastID ~= beast.id then return end
        local fid = modelFrame.GetModelFileID and modelFrame:GetModelFileID() or 0
        if not fid or fid == 0 then
            WarmCreatureCache(beast.npcID)
            TryApplyCreature(false)
        end
    end)

    C_Timer.After(0.45, function()
        if not modelFrame:IsShown() or modelFrame.currentBeastID ~= beast.id then return end
        local fid = modelFrame.GetModelFileID and modelFrame:GetModelFileID() or 0
        if not fid or fid == 0 then
            TryApplyCreature(false)
        end
    end)

    -- Только если через 0.85с модель всё ещё не прогрузилась И есть строго верифицированный DB2 displayID
    if beast.displayID and beast.displayID > 0 then
        C_Timer.After(0.85, function()
            if not modelFrame:IsShown() or modelFrame.currentBeastID ~= beast.id then return end
            local fid = modelFrame.GetModelFileID and modelFrame:GetModelFileID() or 0
            if not fid or fid == 0 then
                pcall(modelFrame.SetDisplayInfo, modelFrame, beast.displayID)
            end
        end)
    end
end

-- Попап для копирования ссылки на Wowhead / Petopia
function addon:ShowCopyLinkPopup(url, titleText)
    if not ui.copyPopup then
        local p = CreateFrame("Frame", "BeastCollectorCopyPopup", UIParent, "BackdropTemplate")
        p:SetSize(460, 88)
        p:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
        p:SetFrameStrata("FULLSCREEN_DIALOG")
        ApplyBackdrop(p, 0.05, 0.05, 0.06, 0.98, 1.0, 0.82, 0.0, 1.0)
        p:EnableMouse(true)

        p.title = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        p.title:SetPoint("TOPLEFT", p, "TOPLEFT", 14, -12)
        p.title:SetTextColor(1.0, 0.82, 0.0, 1.0)

        local closeBtn = CreateWardrobeButton(p, 22, 22, "X", false)
        closeBtn:SetPoint("TOPRIGHT", p, "TOPRIGHT", -8, -8)
        closeBtn:SetScript("OnClick", function() p:Hide() end)

        local ebFrame = CreateFrame("Frame", nil, p, "BackdropTemplate")
        ebFrame:SetPoint("TOPLEFT", p, "TOPLEFT", 14, -36)
        ebFrame:SetPoint("TOPRIGHT", p, "TOPRIGHT", -14, -36)
        ebFrame:SetHeight(26)
        ApplyBackdrop(ebFrame, 0.02, 0.02, 0.03, 1.0, 0.35, 0.35, 0.40, 1.0)

        local eb = CreateFrame("EditBox", nil, ebFrame)
        eb:SetPoint("TOPLEFT", ebFrame, "TOPLEFT", 8, -2)
        eb:SetPoint("BOTTOMRIGHT", ebFrame, "BOTTOMRIGHT", -8, 2)
        eb:SetFontObject("ChatFontNormal")
        eb:SetAutoFocus(false)
        eb:SetScript("OnEscapePressed", function() p:Hide() end)
        p.editBox = eb

        local hint = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        hint:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 14, 8)
        hint:SetText("|cff888888Нажми Ctrl+C, чтобы скопировать ссылку в браузер|r")
        p.hint = hint

        p:SetScript("OnShow", function()
            if _G.SpArc and _G.SpArc.UpdateCameraState then
                pcall(_G.SpArc.UpdateCameraState, _G.SpArc)
            end
        end)
        p:SetScript("OnHide", function()
            if _G.SpArc and _G.SpArc.UpdateCameraState then
                pcall(_G.SpArc.UpdateCameraState, _G.SpArc)
            end
        end)

        if type(UISpecialFrames) == "table" then
            local found = false
            for _, fn in ipairs(UISpecialFrames) do
                if fn == "BeastCollectorCopyPopup" then found = true; break end
            end
            if not found then
                tinsert(UISpecialFrames, "BeastCollectorCopyPopup")
            end
        end

        ui.copyPopup = p
    end

    if ui.copyPopup.hint then
        ui.copyPopup.hint:SetText(addon:IsEnglish()
            and "|cff888888Press Ctrl+C to copy the link to your browser|r"
            or "|cff888888Нажми Ctrl+C, чтобы скопировать ссылку в браузер|r")
    end
    ui.copyPopup.title:SetText(titleText or (addon:IsEnglish() and "Beast Link" or "Ссылка на зверя"))
    ui.copyPopup.editBox:SetText(url or "")
    ui.copyPopup:Show()
    ui.copyPopup.editBox:SetFocus()
    ui.copyPopup.editBox:HighlightText()
end

-- ============================================================================
-- СПИСОК ФИЛЬТРОВ ПО ТРЕЙТАМ И АБИЛКАМ (Отдельная выпадашка слева)
-- ============================================================================
local ROLE_FILTERS = {
    {
        id = "ALL",
        short = "Трейты и абилки",
        shortEN = "Traits & Abilities",
        label = "Все трейты и абилки",
        labelEN = "All Traits & Abilities",
        desc = "Показать всех зверей без фильтра по боевым способностям и трейтам.",
        descEN = "Show all beasts without filtering by combat abilities or traits.",
    },
    {
        id = "BL",
        short = "|TInterface\\ICONS\\Spell_Nature_BloodLust:13:13:0:0|t Героизм / БЛ",
        shortEN = "|TInterface\\ICONS\\Spell_Nature_BloodLust:13:13:0:0|t Bloodlust / Heroism",
        label = "|TInterface\\ICONS\\Spell_Nature_BloodLust:14:14:0:0|t Героизм / БЛ (+10% Leech)",
        labelEN = "|TInterface\\ICONS\\Spell_Nature_BloodLust:14:14:0:0|t Bloodlust / Heroism (+10% Leech)",
        desc = "Трейт Свирепости: Древняя истерия (+30% скорости боя группе/рейду на 40 сек) и +10% к самоисцелению.",
        descEN = "Ferocity trait: Primal Rage (+30% Haste for all party/raid members for 40 sec) and +10% Leech.",
    },
    {
        id = "TENACITY_DEF",
        short = "|TInterface\\ICONS\\Spell_Nature_SpiritArmor:13:13:0:0|t Сейв -20% и +5% ХП",
        shortEN = "|TInterface\\ICONS\\Spell_Nature_SpiritArmor:13:13:0:0|t -20% DR & +5% HP",
        label = "|TInterface\\ICONS\\Spell_Nature_SpiritArmor:14:14:0:0|t Личный сейв -20% и +5% ХП",
        labelEN = "|TInterface\\ICONS\\Spell_Nature_SpiritArmor:14:14:0:0|t Survival of the Fittest (-20% DR & +5% HP)",
        desc = "Трейт Упорства: Выживает сильнейший (снижает получаемый урон на 20% на 6 сек) и +5% к запасу здоровья.",
        descEN = "Tenacity trait: Survival of the Fittest (reduces all damage taken by 20% for 6 sec) and +5% maximum health.",
    },
    {
        id = "CUNNING_FREE",
        short = "|TInterface\\ICONS\\Ability_Hunter_Masterscall:13:13:0:0|t Свобода и +8% бега",
        shortEN = "|TInterface\\ICONS\\Ability_Hunter_Masterscall:13:13:0:0|t Freedom & +8% Speed",
        label = "|TInterface\\ICONS\\Ability_Hunter_Masterscall:14:14:0:0|t Приказ хозяина и +8% бега",
        labelEN = "|TInterface\\ICONS\\Ability_Hunter_Masterscall:14:14:0:0|t Master's Call & +8% Move Speed",
        desc = "Трейт Хитрости: снимает все эффекты обездвиживания и замедления с цели и даёт +8% к скорости бега.",
        descEN = "Cunning trait: removes all root and movement-impairing effects and grants +8% movement speed.",
    },
    {
        id = "DISPEL",
        short = "|TInterface\\ICONS\\Spell_Nature_NullifyDisease:13:13:0:0|t Диспел магии",
        shortEN = "|TInterface\\ICONS\\Spell_Nature_NullifyDisease:13:13:0:0|t Magic / Enrage Dispel",
        label = "|TInterface\\ICONS\\Spell_Nature_NullifyDisease:14:14:0:0|t Диспел магии + исступления",
        labelEN = "|TInterface\\ICONS\\Spell_Nature_NullifyDisease:14:14:0:0|t Dispel Magic & Enrage",
        desc = "Абилка семейства: снимает с врага 1 магический бафф и 1 эффект исступления (Духи зверя, Скаты, Олени, Нетопыри, Мотыльки, Чирки, Водомерки, Спороскаты).",
        descEN = "Family ability: removes 1 Magic and 1 Enrage effect from an enemy (Spirit Beasts, Rays, Stags, Bats, Moths, Waterfowl, Water Striders, Sporebats).",
    },
    {
        id = "MORTAL",
        short = "|TInterface\\ICONS\\Ability_Warrior_SavageBlow:13:13:0:0|t Срез хила -50%",
        shortEN = "|TInterface\\ICONS\\Ability_Warrior_SavageBlow:13:13:0:0|t Mortal Wounds (-50%)",
        label = "|TInterface\\ICONS\\Ability_Warrior_SavageBlow:14:14:0:0|t Смертельные раны (-50% хила)",
        labelEN = "|TInterface\\ICONS\\Ability_Warrior_SavageBlow:14:14:0:0|t Mortal Wounds (-50% Healing)",
        desc = "Абилка семейства: уменьшает получаемое целью исцеление на 50% (Дьявозавры, Скорпиды, Ящеры, Гиены, Дикороги, Осы, Падальщики, Опустошители, Речные чудища, Грызуны, Гидры, Ящерицы).",
        descEN = "Family ability: reduces healing received by the target by 50% (Devilsaurs, Scorpids, Raptors, Hyenas, Direhorns, Wasps, Carrion Birds, Ravagers, Riverbeasts, Rodents, Hydras, Lizards).",
    },
    {
        id = "TANK",
        short = "|TInterface\\ICONS\\Ability_Defend:13:13:0:0|t Танко-щит -50%",
        shortEN = "|TInterface\\ICONS\\Ability_Defend:13:13:0:0|t Tank Shield (-50%)",
        label = "|TInterface\\ICONS\\Ability_Defend:14:14:0:0|t Танко-щит (-50% урона по пету)",
        labelEN = "|TInterface\\ICONS\\Ability_Defend:14:14:0:0|t Tank Shield (-50% Pet Damage Taken)",
        desc = "Абилка семейства: мощное снижение урона по самому питомцу на 40–60% (Копытни, Чешуешкурые, Черепахи, Медведи, Жуки, Механизмы, Гончие недр, Панцирники, Кабаны, Гориллы, Мамонты).",
        descEN = "Family ability: powerful 40-60% damage reduction shield on the pet (Clefthooves, Scalehides, Turtles, Bears, Beetles, Mechanicals, Core Hounds, Carapids, Boars, Gorillas, Mammoths).",
    },
    {
        id = "SLOW",
        short = "|TInterface\\ICONS\\Spell_Frost_ChainsOfIce:13:13:0:0|t Замедление -50%",
        shortEN = "|TInterface\\ICONS\\Spell_Frost_ChainsOfIce:13:13:0:0|t Slow / Snare (-50%)",
        label = "|TInterface\\ICONS\\Spell_Frost_ChainsOfIce:14:14:0:0|t Замедление врага (-50% бега)",
        labelEN = "|TInterface\\ICONS\\Spell_Frost_ChainsOfIce:14:14:0:0|t Slow Target (-50% Move Speed)",
        desc = "Абилка семейства: замедляет скорость передвижения цели на 50% (Волки, Пауки, Собаки, Крабы, Кроколиски, Хищные птицы, Прыгуаны, Химеры, Черви, Акиры).",
        descEN = "Family ability: reduces target movement speed by 50% (Wolves, Spiders, Hounds, Crabs, Crocolisks, Birds of Prey, Warp Stalkers, Chimaeras, Worms, Aqiri).",
    },
    {
        id = "DODGE",
        short = "|TInterface\\ICONS\\Spell_Nature_Invisibilty:13:13:0:0|t Уклонение +30%",
        shortEN = "|TInterface\\ICONS\\Spell_Nature_Invisibilty:13:13:0:0|t Dodge +30% / Stealth",
        label = "|TInterface\\ICONS\\Spell_Nature_Invisibilty:14:14:0:0|t Уклонение пета +30% / Стелс",
        labelEN = "|TInterface\\ICONS\\Spell_Nature_Invisibilty:14:14:0:0|t Pet Dodge +30% / Prowl",
        desc = "Абилка семейства: повышает уклонение питомца на 30% (Кошки, Лисицы, Змеи, Обезьяны, Дракондоры, Шерстоперые, Прыгуны, Крылатые змеи).",
        descEN = "Family ability: increases pet dodge chance by 30% (Cats, Foxes, Serpents, Monkeys, Dragonhawks, Feathermanes, Hoppers, Wind Serpents).",
    },
    {
        id = "HEAL",
        dividerAfter = true,
        short = "|T236165:13:13:0:0|t Подхил (Дух зверя)",
        shortEN = "|T236165:13:13:0:0|t Spirit Mend (Heal)",
        label = "|T236165:14:14:0:0|t Духовное исцеление (Подхил)",
        labelEN = "|T236165:14:14:0:0|t Spirit Mend (Spirit Beast Heal)",
        desc = "Уникальная способность Духов зверя: лечит выбранного союзника или самого охотника и позволяет ходить в стелсе.",
        descEN = "Unique Spirit Beast ability: heals a friendly target over 10 sec and allows prowling in stealth.",
    },
    -- ==================== ЧЕКБОКСЫ УСЛОВИЙ (МУЛЬТИВЫБОР) ====================
    {
        id = "CURRENT_ZONE",
        isCheck = true,
        short = ICON_PIN .. " В этой зоне",
        shortEN = ICON_PIN .. " In This Zone",
        label = ICON_PIN .. " В моей текущей локации",
        labelEN = ICON_PIN .. " In My Current Zone",
        desc = "Показать только зверей, которые водятся в твоей текущей локации (комбинируй с «Уникальная модель / текстура», чтобы сразу видеть уникальных зверей этой зоны!).",
        descEN = "Show only beasts that spawn in your current zone (combine with 'Unique Model / Texture' to see unique beasts in this zone!).",
    },
    {
        id = "TAMEABLE_NOW",
        isCheck = true,
        short = ICON_PAW .. " Приручаемые мной",
        shortEN = ICON_PAW .. " Tameable by Me",
        label = ICON_PAW .. " Приручаемые мной (спек + книги)",
        labelEN = ICON_PAW .. " Tameable by Me (Spec & Tomes)",
        desc = "Учитывает твой текущий спек и изученные книги: скрывает Экзотику, если ты сейчас не в БМ-спеке, а также скрывает зверей, для которых у тебя ещё не изучен нужный фолиант!",
        descEN = "Checks your current spec and learned tomes: hides Exotic beasts if you are not in Beast Mastery spec, and hides beasts requiring unlearned Taming Tomes!",
    },
    {
        id = "UNIQUE_LOOK",
        isCheck = true,
        short = ICON_STAR .. " Уникальные",
        shortEN = ICON_STAR .. " Unique Looks",
        label = ICON_STAR .. " Уникальная модель / текстура",
        labelEN = ICON_STAR .. " Unique Model / Texture",
        desc = "Штучные эксклюзивы Азерота (без стадного треша и мобов-хамелеонов): 59 уникальных 3D-моделей без перекрасок + именные рарники, боссы, Духи зверя и квестовые звери с персональной шкуркой!",
        descEN = "True one-of-a-kind exclusives (excluding common trash recolors and multi-color chameleons): 59 unique 3D models with zero recolors + named rares, bosses, Spirit Beasts, and quest beasts with a personal texture!",
    },
    {
        id = "UNIQUE_MODEL",
        isCheck = true,
        short = ICON_STAR .. " Уникальные 3D",
        shortEN = ICON_STAR .. " Unique 3D Models",
        label = ICON_STAR .. " Только уникальные 3D-модели (без перекрасок)",
        labelEN = ICON_STAR .. " Unique 3D Models Only (No Recolors)",
        desc = "Самые редкие звери Азерота (59 обликов по всем семействам), у которых даже сама 3D-модель существует в единственном экземпляре без других цветовых вариантов!",
        descEN = "The rarest beasts in Azeroth (59 looks across all families) whose entire 3D mesh exists in only a single variant with no recolors anywhere in the game!",
    },
    {
        id = "RARE_ONLY",
        isCheck = true,
        short = ICON_STAR .. " Редкие и Секреты",
        shortEN = ICON_STAR .. " Rares & Secrets",
        label = ICON_STAR .. " Только Редкие / Духи / Секретные",
        labelEN = ICON_STAR .. " Rare Spawns / Spirit Beasts / Secrets",
        desc = "Показать только рарников, секретных питомцев, боссов подземелий и Духов зверя.",
        descEN = "Show only rare spawns, secret pets, dungeon/raid bosses, and Spirit Beasts.",
    },
    {
        id = "QUEST_ONLY",
        isCheck = true,
        short = "|TInterface\\GossipFrame\\AvailableQuestIcon:13:13:0:0|t Эксклюзивы квестов",
        shortEN = "|TInterface\\GossipFrame\\AvailableQuestIcon:13:13:0:0|t Quest Exclusives",
        label = "|TInterface\\GossipFrame\\AvailableQuestIcon:14:14:0:0|t Эксклюзивы квестов (Приручить до сдачи!)",
        labelEN = "|TInterface\\GossipFrame\\AvailableQuestIcon:14:14:0:0|t Quest-Phase Exclusives (Tame before turn-in!)",
        desc = "Уникальные модели зверей, которые существуют ТОЛЬКО внутри квестовой фазы или сценария (после сдачи квеста приручить их уже нельзя!).",
        descEN = "Unique beast looks that only exist inside a quest phase or scenario and become unobtainable once the quest is turned in!",
    },
    {
        id = "EXOTIC",
        isCheck = true,
        short = "|TInterface\\ICONS\\Ability_Hunter_BeastMastery:13:13:0:0|t Экзотика (БМ)",
        shortEN = "|TInterface\\ICONS\\Ability_Hunter_BeastMastery:13:13:0:0|t Exotic (BM Only)",
        label = "|TInterface\\ICONS\\Ability_Hunter_BeastMastery:14:14:0:0|t Экзотика (только БМ)",
        labelEN = "|TInterface\\ICONS\\Ability_Hunter_BeastMastery:14:14:0:0|t Exotic Families (BM Only)",
        desc = "Экзотические семейства, доступные только специализации «Повелитель Зверей».",
        descEN = "Exotic families tameable exclusively by Beast Mastery Hunters.",
    },
    {
        id = "TOME",
        isCheck = true,
        short = "|TInterface\\ICONS\\INV_Misc_Book_09:13:13:0:0|t С фолиантом",
        shortEN = "|TInterface\\ICONS\\INV_Misc_Book_09:13:13:0:0|t Requires Tome",
        label = "|TInterface\\ICONS\\INV_Misc_Book_09:14:14:0:0|t Требуется Фолиант / Предмет",
        labelEN = "|TInterface\\ICONS\\INV_Misc_Book_09:14:14:0:0|t Requires Taming Tome / Item",
        desc = "Звери и семейства, требующие изучения особых книг или предметов приручения (Флорафавны, Дикороги, Механизмы, Шерстоперые, Кровавые чудовища, Нежить, Облачные змеи, Малые дракониды, Гаргоны).",
        descEN = "Beasts and families that require learning special Taming Tomes or items (Florafauns, Direhorns, Mechanicals, Feathermanes, Blood Beasts, Undead, Cloud Serpents, Lesser Dragonkin, Gargons).",
    },
}

local INSTANCE_RU_TO_EN = {
    ["пещеры маисары"] = "maisara caverns",
    ["атал'аман"] = "atal'aman",
    ["алтарь клыков"] = "altar of fangs",
    ["гнездовье"] = "the rookery",
    ["каменный свод"] = "the stonevault",
    ["город нитей"] = "city of threads",
    ["ара-кара, город отголосков"] = "ara-kara",
    ["сияющий рассвет"] = "the dawnbreaker",
    ["приорат священного пламени"] = "priory of the sacred flame",
    ["расселина темного пламени"] = "darkflame cleft",
    ["искроварня"] = "cinderbrew meadery",
    ["чертоги доблести"] = "halls of valor",
    ["осада оргриммара"] = "siege of orgrimmar",
    ["престол гроз"] = "throne of thunder",
    ["подгнилье"] = "the underrot",
    ["мертвые копи"] = "the deadmines",
    ["пещеры стенаний"] = "wailing caverns",
    ["непроглядная пучина"] = "blackfathom deeps",
    ["мародон"] = "maraudon",
    ["глубины черной горы"] = "blackrock depths",
    ["пик черной горы"] = "blackrock spire",
    ["логово крыла тьмы"] = "blackwing lair",
    ["руины ан'киража"] = "ruins of ahn'qiraj",
    ["ан'кираж"] = "ahn'qiraj",
    ["зул'гуруб"] = "zul'gurub",
    ["ульдир"] = "uldir",
    ["литейная клана черной горы"] = "blackrock foundry",
    ["железные доки"] = "iron docks",
    ["вечное цветение"] = "the everbloom",
    ["некрополь призрачной луны"] = "shadowmoon burial grounds",
    ["крепость бурь"] = "tempest keep",
    ["аркатрац"] = "the arcatraz",
    ["ботаника"] = "the botanica",
    ["нижетопь"] = "the underbog",
    ["узилище"] = "the slave pens",
    ["паровое подземелье"] = "the steamvault",
    ["гробницы маны"] = "mana-tombs",
    ["аукенайские гробницы"] = "auchenai crypts",
    ["сетеккские залы"] = "sethekk halls",
    ["темный лабиринт"] = "shadow labyrinth",
    ["змеиное святилище"] = "serpentshrine cavern",
    ["черный храм"] = "black temple",
    ["плато солнечного колодца"] = "sunwell plateau",
    ["ульдуар"] = "ulduar",
    ["испытание крестоносца"] = "trial of the crusader",
    ["чертоги молний"] = "halls of lightning",
    ["чертоги камня"] = "halls of stone",
    ["крепость утгард"] = "utgarde keep",
    ["вершина утгард"] = "utgarde pinnacle",
    ["драк'тарон"] = "drak'tharon keep",
    ["гундрак"] = "gundrak",
    ["азжол-неруб"] = "azjol-nerub",
    ["ан'кахет: старое королевство"] = "ahn'kahet",
    ["огненные просторы"] = "firelands",
    ["сумеречный бастион"] = "the bastion of twilight",
    ["твердыня крыла тьмы"] = "blackwing descent",
    ["подземелья могу'шан"] = "mogu'shan vaults",
    ["терраса вечной весны"] = "terrace of endless spring",
    ["сердце страха"] = "heart of fear",
    ["изумрудный кошмар"] = "the emerald nightmare",
    ["престол триумвирата"] = "the seat of the triumvirate",
    ["тол дагор"] = "tol dagor",
    ["гавань вольных ветров"] = "freehold",
    ["атла'дазар"] = "atal'dazar",
    ["усыпальница королей"] = "kings' rest",
    ["святилище штормов"] = "shrine of the storm",
    ["усадьба уэйкрестов"] = "waycrest manor",
    ["храм сетралисс"] = "temple of sethraliss",
    ["чертоги покаяния"] = "halls of atonement",
    ["смертельная тризна"] = "the necrotic wake",
    ["чумные каскады"] = "plaguefall",
    ["туманы тирна скитта"] = "mists of tirna scithe",
    ["кровавые катакомбы"] = "sanguine depths",
    ["шпили перерождения"] = "spires of ascension",
    ["та сторона"] = "de other side",
    ["тазавеш, скрытый рынок"] = "tazavesh",
    ["рубиновые омуты жизни"] = "ruby life pools",
    ["наступление клана нокхуд"] = "the nokhud offensive",
    ["лазурное хранилище"] = "the azure vault",
    ["академия алгет'ар"] = "algeth'ar academy",
    ["нелтарус"] = "neltharus",
    ["лощина бурошкуров"] = "brackenhide hollow",
    ["чертоги насыщения"] = "halls of infusion",
    ["ульдаман: наследие тира"] = "uldaman",
}

local function GetPlayerCurrentZoneInfo()
    local inInst, instType = false, nil
    if _G.IsInInstance then
        inInst, instType = IsInInstance()
    end
    local instName = nil
    if inInst and _G.GetInstanceInfo then
        local name = GetInstanceInfo()
        if name and name ~= "" then
            instName = name
        end
    end

    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local zoneMapID = mapID
    local mapName = nil
    local zoneMapName = nil
    if mapID and C_Map and C_Map.GetMapInfo then
        local info = C_Map.GetMapInfo(mapID)
        if info then
            mapName = info.name
            local cur = info
            local guard = 0
            local minType = inInst and 4 or 3
            while cur and cur.parentMapID and cur.parentMapID > 0 and guard < 5 do
                guard = guard + 1
                local parentInfo = C_Map.GetMapInfo(cur.parentMapID)
                if parentInfo and parentInfo.mapType and parentInfo.mapType >= minType then
                    cur = parentInfo
                    zoneMapID = cur.mapID
                    zoneMapName = cur.name
                else
                    break
                end
            end
            if not zoneMapName then
                zoneMapName = mapName
            end
        end
    end
    local realZone = _G.GetRealZoneText and GetRealZoneText() or nil
    if realZone == "" then realZone = nil end
    local displayZone = (inInst and instName) or zoneMapName or realZone or mapName
    return mapID, zoneMapID, displayZone, realZone, inInst, instType, instName
end

local function BeastMatchesCurrentZone(beast)
    if not beast then return false end
    local mapID, zoneMapID, zoneName, realZone, inInst, instType, instName = GetPlayerCurrentZoneInfo()
    if mapID and beast.mapID then
        if beast.mapID == mapID or beast.mapID == zoneMapID then
            return true
        end
        if not inInst and C_Map and C_Map.GetMapInfo then
            local bInfo = C_Map.GetMapInfo(beast.mapID)
            if bInfo and bInfo.parentMapID and (bInfo.parentMapID == mapID or bInfo.parentMapID == zoneMapID) then
                return true
            end
        end
    end
    local zLower = zoneName and string.lower(zoneName) or ""
    local rLower = realZone and string.lower(realZone) or ""
    local iLower = instName and string.lower(instName) or ""
    local enAlias = (iLower ~= "" and INSTANCE_RU_TO_EN[iLower])
        or (zLower ~= "" and INSTANCE_RU_TO_EN[zLower])
        or (rLower ~= "" and INSTANCE_RU_TO_EN[rLower])
        or nil
    local isDelve = inInst and (instType == "scenario")
    if zLower == "" and rLower == "" and iLower == "" then
        return false
    end
    local function zoneStrMatch(str, allowGeneralZone)
        if not str or str == "" then return false end
        local s = string.lower(str)
        if iLower ~= "" and (s == iLower or string.find(s, iLower, 1, true)) then
            return true
        end
        if enAlias and (s == enAlias or string.find(s, enAlias, 1, true)) then
            return true
        end
        if isDelve and (string.find(s, "delve", 1, true) or string.find(s, "вылазк", 1, true)) then
            return true
        end
        if not inInst or allowGeneralZone then
            if zLower ~= "" and (s == zLower or string.find(s, zLower, 1, true)) then
                return true
            end
            if rLower ~= "" and (s == rLower or string.find(s, rLower, 1, true)) then
                return true
            end
        end
        return false
    end
    if not inInst and (zoneStrMatch(beast.zone, true) or zoneStrMatch(beast.zoneEN, true)) then
        return true
    elseif inInst and beast.mapID == nil and (zoneStrMatch(beast.zone, false) or zoneStrMatch(beast.zoneEN, false)) then
        return true
    end
    if beast.npcs then
        for _, n in ipairs(beast.npcs) do
            if zoneStrMatch(n.zone, not inInst) or zoneStrMatch(n.zoneEN, not inInst) then
                return true
            end
        end
    end
    return false
end

local function BeastMatchesTameableNow(beast, fam)
    if not beast or not fam then return false end
    if fam.exotic and _G.GetSpecialization then
        local curSpec = GetSpecialization()
        if curSpec and curSpec ~= 1 then
            return false
        end
    end
    if beast.tomes and #beast.tomes > 0 then
        for _, tKey in ipairs(beast.tomes) do
            if not addon:IsTomeLearned(tKey) then
                return false
            end
        end
    elseif fam.tome and beast.family ~= "stonehound" then
        if not addon:IsTomeLearned(fam.tome) then
            return false
        end
    end
    return true
end

local function HasAnyCheckFilter()
    for _, v in pairs(ui.selectedCheckFilters or {}) do
        if v then return true end
    end
    return false
end

local function GetRoleFilterShort(rf)
    if not rf then return "" end
    return (addon:IsEnglish() and rf.shortEN) or rf.short or rf.label
end

local function GetRoleFilterLabel(rf)
    if not rf then return "" end
    local base = (addon:IsEnglish() and rf.labelEN) or rf.label
    if rf.id == "CURRENT_ZONE" then
        local _, _, zName = GetPlayerCurrentZoneInfo()
        if zName and zName ~= "" then
            base = base .. " |cff00ccff[" .. zName .. "]|r"
        end
    end
    return base
end

local function GetRoleFilterDesc(rf)
    if not rf then return "" end
    return (addon:IsEnglish() and rf.descEN) or rf.desc or ""
end

local SPEC_ORDER = { "FEROCITY", "CUNNING", "TENACITY" }

local function CloseAllDropdowns()
    if ui.roleMenu then ui.roleMenu:Hide() end
    for _, sg in pairs(ui.specGroups or {}) do
        if sg.menu then sg.menu:Hide() end
    end
end

local RARITY_BADGES = {
    SPIRIT = { text = ICON_STAR .. " Дух Зверя", textEN = ICON_STAR .. " Spirit Beast", color = { 0.35, 0.85, 1.0 } },
    SECRET = { text = ICON_STAR .. " Секрет",    textEN = ICON_STAR .. " Secret",       color = { 0.82, 0.45, 1.0 } },
    BOSS   = { text = ICON_STAR .. " Босс",      textEN = ICON_STAR .. " Boss",         color = { 1.0,  0.55, 0.15 } },
    RARE   = { text = ICON_STAR .. " Рарник",    textEN = ICON_STAR .. " Rare Spawn",   color = { 1.0,  0.82, 0.15 } },
    COMMON = { text = "Обычный",                 textEN = "Common",                     color = { 0.72, 0.72, 0.75 } },
}

local function FamilyHasRole(fam, roleID)
    if not fam then return false end
    for _, r in ipairs(fam.roles or {}) do
        if r == roleID then return true end
    end
    return false
end

local function BeastMatchesRoleFilter(beast, fam, roleID)
    if not roleID or roleID == "ALL" then return true end
    local skillLower = string.lower(fam.familySkill or "")

    if roleID == "BL" then
        return fam.spec == "FEROCITY" or FamilyHasRole(fam, "BL")
    elseif roleID == "TENACITY_DEF" then
        return fam.spec == "TENACITY"
    elseif roleID == "CUNNING_FREE" then
        return fam.spec == "CUNNING"
    elseif roleID == "DISPEL" then
        return FamilyHasRole(fam, "DISPEL")
            or string.find(skillLower, "диспел", 1, true) ~= nil
            or string.find(skillLower, "умиротвор", 1, true) ~= nil
    elseif roleID == "MORTAL" then
        return FamilyHasRole(fam, "MORTAL")
            or string.find(skillLower, "срез хила", 1, true) ~= nil
            or string.find(skillLower, "срез исцел", 1, true) ~= nil
    elseif roleID == "TANK" then
        return string.find(skillLower, "урона", 1, true) ~= nil
            or string.find(skillLower, "щит", 1, true) ~= nil
            or string.find(skillLower, "панцир", 1, true) ~= nil
            or string.find(skillLower, "чешуя", 1, true) ~= nil
            or string.find(skillLower, "шкура", 1, true) ~= nil
            or string.find(skillLower, "матрица", 1, true) ~= nil
    elseif roleID == "SLOW" then
        return FamilyHasRole(fam, "SLOW")
            or string.find(skillLower, "замедлен", 1, true) ~= nil
    elseif roleID == "DODGE" then
        return string.find(skillLower, "уклонен", 1, true) ~= nil
    elseif roleID == "HEAL" then
        return FamilyHasRole(fam, "HEAL") or beast.family == "spiritbeast"
    elseif roleID == "CURRENT_ZONE" then
        return BeastMatchesCurrentZone(beast)
    elseif roleID == "TAMEABLE_NOW" then
        return BeastMatchesTameableNow(beast, fam)
    elseif roleID == "EXOTIC" then
        return fam.exotic == true
    elseif roleID == "TOME" then
        return (beast.tomes and #beast.tomes > 0) or (fam.tome ~= nil and beast.family ~= "stonehound")
    elseif roleID == "RARE_ONLY" then
        local r = beast.rarity
        return (r == "SPIRIT" or r == "SECRET" or r == "RARE" or r == "BOSS")
    elseif roleID == "UNIQUE_LOOK" then
        return beast.isUniqueLook == true
    elseif roleID == "UNIQUE_MODEL" then
        return beast.isUniqueModel == true
    elseif roleID == "QUEST_ONLY" then
        return beast.questOnly == true
    end

    return FamilyHasRole(fam, roleID)
end

local function BeastMatchesAllCheckFilters(beast, fam, extraCheckID)
    for k, isOn in pairs(ui.selectedCheckFilters or {}) do
        if isOn and not BeastMatchesRoleFilter(beast, fam, k) then
            return false
        end
    end
    if extraCheckID and not (ui.selectedCheckFilters and ui.selectedCheckFilters[extraCheckID]) then
        if not BeastMatchesRoleFilter(beast, fam, extraCheckID) then
            return false
        end
    end
    return true
end

local function BeastMatchesScope(beast, fam)
    if not fam then return false end
    if ui.selectedTomeFilter then
        local hasTome = false
        for _, tk in ipairs(beast.tomes or {}) do
            if tk == ui.selectedTomeFilter then hasTome = true; break end
        end
        if not hasTome then return false end
    end
    if ui.selectedFamily ~= "ALL" then
        if beast.family ~= ui.selectedFamily then return false end
    elseif ui.selectedSpec ~= "ALL" then
        if fam.spec ~= ui.selectedSpec then return false end
    end
    if ui.onlyUncollected and addon:IsBeastCollected(beast) then
        return false
    end
    return true
end

local function CountBeastsForRoleFilter(roleID, isCheckItem)
    local count = 0
    for _, beast in ipairs(addon.Beasts or {}) do
        local fam = addon.FamilyByID and addon.FamilyByID[beast.family]
        if BeastMatchesScope(beast, fam) then
            if roleID == "ALL" then
                count = count + 1
            elseif isCheckItem then
                if BeastMatchesRoleFilter(beast, fam, ui.selectedRole) and BeastMatchesAllCheckFilters(beast, fam, roleID) then
                    count = count + 1
                end
            else
                if BeastMatchesRoleFilter(beast, fam, roleID) and BeastMatchesAllCheckFilters(beast, fam, nil) then
                    count = count + 1
                end
            end
        end
    end
    return count
end

local function CountBeastsForActiveIntersection()
    local count = 0
    for _, beast in ipairs(addon.Beasts or {}) do
        local fam = addon.FamilyByID and addon.FamilyByID[beast.family]
        if BeastMatchesScope(beast, fam)
            and BeastMatchesRoleFilter(beast, fam, ui.selectedRole)
            and BeastMatchesAllCheckFilters(beast, fam, nil)
        then
            count = count + 1
        end
    end
    return count
end

local function GetRoleFilterLabelWithCount(rf)
    if not rf then return "" end
    local base = GetRoleFilterLabel(rf)
    local cnt = CountBeastsForRoleFilter(rf.id, rf.isCheck)
    local color = (cnt > 0) and "|cffffd100" or "|cff777777"
    if rf.isCheck then
        local isChecked = ui.selectedCheckFilters and ui.selectedCheckFilters[rf.id]
        local cbIcon = isChecked and ICON_CB_ON or ICON_CB_OFF
        local textColor = isChecked and "|cff88ff88" or "|cffffffff"
        return string.format("%s%s%s|r %s(%d)|r", cbIcon, textColor, base, color, cnt)
    end
    return string.format("%s %s(%d)|r", base, color, cnt)
end

local function GetActiveFilterDropdownSummary()
    local activeShorts = {}
    local activeFulls = {}
    for _, rf in ipairs(ROLE_FILTERS) do
        if not rf.isCheck and rf.id ~= "ALL" and ui.selectedRole == rf.id then
            table.insert(activeShorts, GetRoleFilterShort(rf))
            table.insert(activeFulls, GetRoleFilterLabel(rf))
        elseif rf.isCheck and ui.selectedCheckFilters and ui.selectedCheckFilters[rf.id] then
            table.insert(activeShorts, GetRoleFilterShort(rf))
            table.insert(activeFulls, GetRoleFilterLabel(rf))
        end
    end
    if #activeShorts == 0 then
        local total = CountBeastsForRoleFilter("ALL", false)
        local defBase = addon:IsEnglish() and "Traits & Filters" or "Трейты и абилки"
        return string.format("%s (%d) [v]", defBase, total), false, activeFulls
    end
    local matched = CountBeastsForActiveIntersection()
    if #activeShorts == 1 then
        return string.format("%s (%d) [v]", activeShorts[1], matched), true, activeFulls
    end
    return string.format("%s |cff88ff88+%d|r (%d) [v]", activeShorts[1], #activeShorts - 1, matched), true, activeFulls
end

-- ============================================================================
-- ПОСТРОЕНИЕ ГЛАВНОГО ОКНА В СТИЛЕ «КОЛЛЕКЦИИ -> МОДЕЛИ» + БОКОВОЙ ДОК
-- ============================================================================
function addon:InitUI()
    if ui.mainFrame then return end

    local f = CreateFrame("Frame", "BeastCollectorFrame", UIParent, "BackdropTemplate")
    f:SetSize(740, 556)
    f:SetPoint("CENTER", UIParent, "CENTER", -140, 20)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetScript("OnShow", function()
        if _G.SpArc and _G.SpArc.IsCombatCameraEnabled and _G.SpArc:IsCombatCameraEnabled() then
            if _G.IsMouselooking and _G.IsMouselooking() and _G.MouselookStop then
                pcall(_G.MouselookStop)
            end
        end
        if _G.SpArc and _G.SpArc.UpdateCameraState then
            pcall(_G.SpArc.UpdateCameraState, _G.SpArc)
        end
    end)
    f:SetScript("OnHide", function()
        CloseAllDropdowns()
        if ui.searchBox then
            ui.searchBox:ClearFocus()
        end
        if _G.SpArc and _G.SpArc.UpdateCameraState then
            pcall(_G.SpArc.UpdateCameraState, _G.SpArc)
        end
    end)
    ApplyBackdrop(f, 0.09, 0.08, 0.07, 0.98, 0.42, 0.35, 0.22, 1.0)
    f:Hide()
    ui.mainFrame = f

    if type(UISpecialFrames) == "table" then
        local found = false
        for _, fn in ipairs(UISpecialFrames) do
            if fn == "BeastCollectorFrame" then found = true; break end
        end
        if not found then
            tinsert(UISpecialFrames, "BeastCollectorFrame")
        end
    end

    -- 1. Верхняя шапка окна (как в Моделях)
    local topHeader = CreateFrame("Frame", nil, f, "BackdropTemplate")
    topHeader:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -2)
    topHeader:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
    topHeader:SetHeight(28)
    ApplyBackdrop(topHeader, 0.14, 0.11, 0.08, 0.98, 0.32, 0.26, 0.16, 1.0)

    local winTitle = topHeader:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    winTitle:SetPoint("CENTER", topHeader, "CENTER", 0, 0)
    winTitle:SetText("|cffffd100" .. addon:L("TITLE_ALL_FAMILIES") .. "|r")
    ui.winTitle = winTitle

    local closeBtn = CreateWardrobeButton(topHeader, 22, 22, "X", false)
    closeBtn:SetPoint("RIGHT", topHeader, "RIGHT", -4, 0)
    closeBtn:SetScript("OnClick", function() f:Hide() end)

    -- Кнопка быстрого переключения языка RU <-> EN (для скриншотов на CurseForge без /reload!)
    local langBtn = CreateWardrobeButton(topHeader, 34, 22, addon:L("LANG_BTN_LABEL"), true)
    langBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
    langBtn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(0.28, 0.22, 0.08, 0.98)
        self:SetBackdropBorderColor(1.0, 0.85, 0.15, 1.0)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(addon:L("LANG_BTN_TOOLTIP_TITLE"), 1, 0.85, 0.2)
        GameTooltip:AddLine(addon:L("LANG_BTN_TOOLTIP_DESC"), 0.9, 0.9, 0.9, true)
        GameTooltip:Show()
    end)
    langBtn:SetScript("OnLeave", function(self)
        self:SetBackdropColor(unpack(self.defaultBg))
        self:SetBackdropBorderColor(unpack(self.defaultBorder))
        GameTooltip:Hide()
    end)
    langBtn:SetScript("OnClick", function(self)
        addon:ToggleLanguage()
        if GameTooltip:IsOwned(self) then
            self:GetScript("OnEnter")(self)
        end
    end)
    ui.langBtn = langBtn

    -- Кнопка настроек аддона и 3D-стрелки навигатора [BC]
    local ICON_GEAR = "|TInterface\\Buttons\\UI-OptionsButton:13:13:0:0|t "
    local settingsBtn = CreateWardrobeButton(topHeader, 98, 22, ICON_GEAR .. addon:L("SETTINGS_BTN_LABEL"), false)
    settingsBtn:SetPoint("RIGHT", langBtn, "LEFT", -4, 0)
    settingsBtn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(0.24, 0.19, 0.08, 0.98)
        self:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(addon:L("SETTINGS_BTN_TT_TITLE"), 1, 0.85, 0.2)
        GameTooltip:AddLine(addon:L("SETTINGS_BTN_TT_DESC"), 0.9, 0.9, 0.9, true)
        GameTooltip:Show()
    end)
    settingsBtn:SetScript("OnLeave", function(self)
        if self.isActiveTab then
            self:SetBackdropColor(0.22, 0.17, 0.06, 0.98)
            self:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
        else
            self:SetBackdropColor(unpack(self.defaultBg))
            self:SetBackdropBorderColor(unpack(self.defaultBorder))
        end
        GameTooltip:Hide()
    end)
    settingsBtn:SetScript("OnClick", function()
        CloseAllDropdowns()
        if ui.viewMode == "SETTINGS" then
            ui.viewMode = "BEASTS"
        else
            ui.viewMode = "SETTINGS"
        end
        addon:RefreshUI()
    end)
    ui.settingsBtn = settingsBtn

    -- Круглый портрет-медальон в левом верхнем углу (как в CollectionsJournal)
    local portraitBox = CreateFrame("Frame", nil, f, "BackdropTemplate")
    portraitBox:SetSize(54, 54)
    portraitBox:SetPoint("TOPLEFT", f, "TOPLEFT", -8, 8)
    portraitBox:SetFrameLevel(f:GetFrameLevel() + 10)
    ApplyBackdrop(portraitBox, 0.05, 0.05, 0.05, 1.0, 0.85, 0.68, 0.18, 1.0)

    local portraitIcon = portraitBox:CreateTexture(nil, "ARTWORK")
    portraitIcon:SetPoint("TOPLEFT", portraitBox, "TOPLEFT", 3, -3)
    portraitIcon:SetPoint("BOTTOMRIGHT", portraitBox, "BOTTOMRIGHT", -3, 3)
    portraitIcon:SetTexture("Interface\\ICONS\\Ability_Hunter_BeastMastery")
    portraitIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ui.portraitIcon = portraitIcon

    -- 2. Полоса вкладок ("Все модели" / "Несобранные"), Зелёный прогресс-бар и Поиск
    local subHeader = CreateFrame("Frame", nil, f)
    subHeader:SetPoint("TOPLEFT", f, "TOPLEFT", 52, -34)
    subHeader:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -34)
    subHeader:SetHeight(28)

    local tabAllModels = CreateWardrobeButton(subHeader, 90, 22, addon:L("TAB_ALL_MODELS"), false)
    tabAllModels:SetPoint("LEFT", subHeader, "LEFT", 0, 0)
        tabAllModels:SetScript("OnClick", function()
        ui.viewMode = "BEASTS"
        ui.onlyUncollected = false
        ui.selectedTomeFilter = nil
        ui.currentPage = 1
        CloseAllDropdowns()
        if ui.sideDock and not ui.sideDock:IsShown() then ui.sideDock:Show() end
        addon:RefreshUI()
    end)
    ui.tabAllModels = tabAllModels

    local tabMissing = CreateWardrobeButton(subHeader, 96, 22, addon:L("TAB_UNCOLLECTED"), false)
    tabMissing:SetPoint("LEFT", tabAllModels, "RIGHT", 4, 0)
    tabMissing:SetScript("OnClick", function()
        ui.viewMode = "BEASTS"
        ui.onlyUncollected = true
        ui.selectedTomeFilter = nil
        ui.currentPage = 1
        CloseAllDropdowns()
        if ui.sideDock and not ui.sideDock:IsShown() then ui.sideDock:Show() end
        addon:RefreshUI()
    end)
    ui.tabMissing = tabMissing

    local tabTomes = CreateWardrobeButton(subHeader, 114, 22, ICON_BOOK .. addon:L("TAB_TOMES_FMT", #(addon.TamingTomesOrder or {})), false)
    tabTomes:SetPoint("LEFT", tabMissing, "RIGHT", 4, 0)
    tabTomes:SetScript("OnClick", function()
        ui.viewMode = "TOMES"
        ui.currentPage = 1
        CloseAllDropdowns()
        if ui.sideDock and not ui.sideDock:IsShown() then ui.sideDock:Show() end
        addon:RefreshUI()
    end)
    ui.tabTomes = tabTomes

    -- Зелёный прогресс-бар коллекции по центру
    local progContainer = CreateFrame("Frame", nil, subHeader, "BackdropTemplate")
    progContainer:SetSize(180, 18)
    progContainer:SetPoint("LEFT", tabTomes, "RIGHT", 10, 0)
    ApplyBackdrop(progContainer, 0.03, 0.03, 0.03, 0.95, 0.35, 0.32, 0.25, 1.0)

    local progBar = CreateFrame("StatusBar", nil, progContainer)
    progBar:SetPoint("TOPLEFT", progContainer, "TOPLEFT", 1, -1)
    progBar:SetPoint("BOTTOMRIGHT", progContainer, "BOTTOMRIGHT", -1, 1)
    progBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    progBar:SetStatusBarColor(0.08, 0.72, 0.12, 0.95)
    progBar:SetMinMaxValues(0, 1)
    progBar:SetValue(0)
    ui.progBar = progBar

    local progText = progBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    progText:SetPoint("CENTER", progContainer, "CENTER", 0, 0)
    progText:SetText("0 / 0")
    ui.progText = progText

    -- Поле Поиска и кнопка сброса справа
    local searchFrame = CreateFrame("Frame", nil, subHeader, "BackdropTemplate")
    searchFrame:SetSize(168, 22)
    searchFrame:SetPoint("RIGHT", subHeader, "RIGHT", 0, 0)
    ApplyBackdrop(searchFrame, 0.03, 0.03, 0.04, 0.98, 0.30, 0.28, 0.22, 1.0)

    local searchBox = CreateFrame("EditBox", nil, searchFrame)
    searchBox:SetPoint("TOPLEFT", searchFrame, "TOPLEFT", 8, -2)
    searchBox:SetPoint("BOTTOMRIGHT", searchFrame, "BOTTOMRIGHT", -22, 2)
    searchBox:SetFontObject("ChatFontNormal")
    searchBox:SetAutoFocus(false)
    ui.searchBox = searchBox

    local searchPlaceholder = searchFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    searchPlaceholder:SetPoint("LEFT", searchFrame, "LEFT", 8, 0)
    searchPlaceholder:SetText(addon:L("SEARCH_PLACEHOLDER"))
    ui.searchPlaceholder = searchPlaceholder

    local clearSearchBtn = CreateWardrobeButton(searchFrame, 16, 16, "x", false)
    clearSearchBtn:SetPoint("RIGHT", searchFrame, "RIGHT", -3, 0)
    clearSearchBtn:Hide()
    clearSearchBtn:SetScript("OnClick", function()
        searchBox:SetText("")
        searchBox:ClearFocus()
    end)

    searchBox:SetScript("OnTextChanged", function(self)
        local txt = self:GetText() or ""
        ui.searchText = strtrim(string.lower(txt))
        if txt ~= "" then
            searchPlaceholder:Hide()
            clearSearchBtn:Show()
        else
            searchPlaceholder:Show()
            clearSearchBtn:Hide()
        end
        ui.currentPage = 1
        addon:RefreshUI()
    end)
    searchBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    searchBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

    -- 3. Внутреннее полотно Гардероба (тёмно-шоколадный фон, как в «Моделях»)
    local wardrobeCanvas = CreateFrame("Frame", nil, f, "BackdropTemplate")
    wardrobeCanvas:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -66)
    wardrobeCanvas:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 10)
    ApplyBackdrop(wardrobeCanvas, 0.08, 0.07, 0.06, 0.96, 0.28, 0.24, 0.18, 1.0)
    ui.wardrobeCanvas = wardrobeCanvas

    wardrobeCanvas:EnableMouseWheel(true)
    wardrobeCanvas:SetScript("OnMouseWheel", function(_, delta)
        if ui.viewMode == "SETTINGS" then return end
        if delta < 0 and ui.currentPage < ui.totalPages then
            ui.currentPage = ui.currentPage + 1
            addon:RefreshUI()
        elseif delta > 0 and ui.currentPage > 1 then
            ui.currentPage = ui.currentPage - 1
            addon:RefreshUI()
        end
    end)

    -- 4. Верхний ряд внутри полотна:
    --    Слева — отдельная выпадашка с фильтрами по трейтам и абилкам
    --    Справа — кружок «Все» + 3 кружка классов питомцев (Свирепость, Хитрость, Упорство)
    --             с отдельной выпадашкой семейств у каждого кружка!
    local filterBar = CreateFrame("Frame", nil, wardrobeCanvas)
    filterBar:SetPoint("TOPLEFT", wardrobeCanvas, "TOPLEFT", 12, -10)
    filterBar:SetPoint("TOPRIGHT", wardrobeCanvas, "TOPRIGHT", -12, -10)
    filterBar:SetHeight(36)
    ui.filterBar = filterBar

    local roleDropdownBtn = CreateWardrobeButton(filterBar, 184, 26, addon:L("FILTER_TRAITS_DEFAULT"), false)
    roleDropdownBtn:SetPoint("LEFT", filterBar, "LEFT", 0, 0)
    ui.roleDropdownBtn = roleDropdownBtn

    local menuW = 316
    local dividerExtraH = 22
    local roleMenu = CreateFrame("Frame", nil, roleDropdownBtn, "BackdropTemplate")
    roleMenu:SetSize(menuW, #ROLE_FILTERS * 20 + dividerExtraH + 10)
    roleMenu:SetPoint("TOPLEFT", roleDropdownBtn, "BOTTOMLEFT", 0, -2)
    roleMenu:SetFrameStrata("FULLSCREEN_DIALOG")
    roleMenu:SetClampedToScreen(true)
    ApplyBackdrop(roleMenu, 0.05, 0.05, 0.06, 0.99, 0.85, 0.68, 0.18, 1.0)
    roleMenu:EnableMouse(true)
    roleMenu:Hide()
    ui.roleMenu = roleMenu
    ui.roleMenuItems = {}

    local yOffset = -4
    for idx, rf in ipairs(ROLE_FILTERS) do
        local item = CreateWardrobeButton(roleMenu, menuW - 8, 19, GetRoleFilterLabelWithCount(rf), false)
        item:SetPoint("TOPLEFT", roleMenu, "TOPLEFT", 4, yOffset)
        item.label:SetJustifyH("LEFT")
        item.roleID = rf.id
        item.rf = rf
        item:SetScript("OnEnter", function(self)
            self:SetBackdropColor(0.24, 0.19, 0.08, 0.98)
            self:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(GetRoleFilterLabelWithCount(self.rf), 1, 0.82, 0)
            GameTooltip:AddLine(GetRoleFilterDesc(self.rf), 1, 1, 1, true)
            if self.rf.isCheck then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(addon:IsEnglish()
                    and "|cff88ff88Multi-select checkbox:|r Click to toggle and combine with other filters!"
                    or "|cff88ff88Чекбокс мультивыбора:|r Нажми, чтобы включить/выключить и скомбинировать с другими фильтрами!", 0.6, 1.0, 0.7, true)
            end
            GameTooltip:Show()
        end)
        item:SetScript("OnLeave", function(self)
            if self.isActiveTab then
                self:SetBackdropColor(0.22, 0.17, 0.06, 0.98)
                self:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
            else
                self:SetBackdropColor(unpack(self.defaultBg))
                self:SetBackdropBorderColor(unpack(self.defaultBorder))
            end
            GameTooltip:Hide()
        end)
        item:SetScript("OnClick", function(self)
            ui.viewMode = "BEASTS"
            ui.selectedTomeFilter = nil
            if rf.id == "ALL" then
                ui.selectedRole = "ALL"
                wipe(ui.selectedCheckFilters)
                ui.currentPage = 1
                ui.selectedBeast = nil
                CloseAllDropdowns()
                addon:RefreshUI()
                return
            elseif rf.isCheck then
                if ui.selectedCheckFilters[rf.id] then
                    ui.selectedCheckFilters[rf.id] = nil
                else
                    ui.selectedCheckFilters[rf.id] = true
                end
                ui.currentPage = 1
                ui.selectedBeast = nil
                addon:RefreshUI()
                if GameTooltip:IsOwned(self) then
                    GameTooltip:SetText(GetRoleFilterLabelWithCount(self.rf), 1, 0.82, 0)
                    GameTooltip:AddLine(GetRoleFilterDesc(self.rf), 1, 1, 1, true)
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine(addon:IsEnglish()
                        and "|cff88ff88Multi-select checkbox:|r Click to toggle and combine with other filters!"
                        or "|cff88ff88Чекбокс мультивыбора:|r Нажми, чтобы включить/выключить и скомбинировать с другими фильтрами!", 0.6, 1.0, 0.7, true)
                    GameTooltip:Show()
                end
                return
            else
                if ui.selectedRole == rf.id then
                    ui.selectedRole = "ALL"
                else
                    if (ui.selectedFamily ~= "ALL" or ui.selectedSpec ~= "ALL") and CountBeastsForRoleFilter(rf.id, false) == 0 then
                        ui.selectedFamily = "ALL"
                        ui.selectedSpec = "ALL"
                    end
                    ui.selectedRole = rf.id
                end
                ui.currentPage = 1
                ui.selectedBeast = nil
                addon:RefreshUI()
                if GameTooltip:IsOwned(self) then
                    GameTooltip:SetText(GetRoleFilterLabelWithCount(self.rf), 1, 0.82, 0)
                    GameTooltip:AddLine(GetRoleFilterDesc(self.rf), 1, 1, 1, true)
                    GameTooltip:Show()
                end
            end
        end)
        ui.roleMenuItems[idx] = item
        yOffset = yOffset - 20

        if rf.dividerAfter then
            local divLine = roleMenu:CreateTexture(nil, "ARTWORK")
            divLine:SetPoint("TOPLEFT", roleMenu, "TOPLEFT", 8, yOffset - 3)
            divLine:SetPoint("TOPRIGHT", roleMenu, "TOPRIGHT", -8, yOffset - 3)
            divLine:SetHeight(1)
            divLine:SetColorTexture(0.88, 0.70, 0.20, 0.65)

            local divLabel = roleMenu:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            divLabel:SetPoint("TOPLEFT", roleMenu, "TOPLEFT", 10, yOffset - 6)
            divLabel:SetText(addon:IsEnglish()
                and "|cffffd100Condition Filters (Multi-Select Checkboxes):|r"
                or "|cffffd100Фильтры условий (можно выбрать несколько):|r")
            ui.roleMenuDividerLabel = divLabel
            yOffset = yOffset - dividerExtraH
        end
    end

    roleDropdownBtn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(0.24, 0.19, 0.08, 0.98)
        self:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        local _, hasActive, activeFulls = GetActiveFilterDropdownSummary()
        local isEN = addon:IsEnglish()
        GameTooltip:SetText(isEN and "Combat Traits & Multi-Select Filters" or "Боевые умения и фильтры условий", 1, 0.85, 0.2)
        if hasActive and #activeFulls > 0 then
            GameTooltip:AddLine(isEN and "Active filters (intersection):" or "Активные фильтры (пересечение):", 0.85, 0.85, 0.85)
            for _, fl in ipairs(activeFulls) do
                GameTooltip:AddLine("  • " .. fl, 0.5, 1.0, 0.6)
            end
        else
            GameTooltip:AddLine(isEN
                and "Choose a combat ability at the top and/or check multiple condition filters below the divider."
                or "Выбери боевую абилку сверху и/или отметь сразу несколько чекбоксов условий ниже разделителя.", 0.9, 0.9, 0.9, true)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(isEN
            and "|cffffd100LMB:|r Open / Close Filter Menu  |  |cffffd100RMB:|r Reset All Filters"
            or "|cffffd100ЛКМ:|r Открыть / закрыть меню  |  |cffffd100ПКМ:|r Сбросить все фильтры", 0.7, 0.9, 1.0)
        GameTooltip:Show()
    end)
    roleDropdownBtn:SetScript("OnLeave", function(self)
        if self.isActiveTab then
            self:SetBackdropColor(0.22, 0.17, 0.06, 0.98)
            self:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
        else
            self:SetBackdropColor(unpack(self.defaultBg))
            self:SetBackdropBorderColor(unpack(self.defaultBorder))
        end
        GameTooltip:Hide()
    end)

    roleDropdownBtn:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            ui.viewMode = "BEASTS"
            ui.selectedTomeFilter = nil
            ui.selectedRole = "ALL"
            wipe(ui.selectedCheckFilters)
            ui.currentPage = 1
            ui.selectedBeast = nil
            CloseAllDropdowns()
            addon:RefreshUI()
        elseif roleMenu:IsShown() then
            CloseAllDropdowns()
        else
            CloseAllDropdowns()
            addon:RefreshFamilyStrip()
            roleMenu:Show()
        end
    end)

    -- Хелпер создания круглой иконки в стиле слотов Гардероба
    local function CreateRoundSpecIcon(parent, size, iconTexture)
        local btn = CreateFrame("Button", nil, parent)
        btn:SetSize(size, size)
        btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        local bg = btn:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetTexture("Interface\\Buttons\\UI-EmptySlot-Disabled")

        local ic = btn:CreateTexture(nil, "ARTWORK")
        ic:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2)
        ic:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
        ic:SetTexture(iconTexture)
        ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        if btn.CreateMaskTexture and ic.AddMaskTexture then
            local mask = btn:CreateMaskTexture()
            mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(ic)
            ic:AddMaskTexture(mask)
        end
        btn.icon = ic

        local ring = btn:CreateTexture(nil, "OVERLAY")
        ring:SetPoint("TOPLEFT", btn, "TOPLEFT", -2, 2)
        ring:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 2, -2)
        ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        ring:SetTexCoord(0, 0.6, 0, 0.6)
        btn.ring = ring

        local glow = btn:CreateTexture(nil, "OVERLAY", nil, 2)
        glow:SetPoint("TOPLEFT", btn, "TOPLEFT", -2, 2)
        glow:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 2, -2)
        glow:SetTexture("Interface\\Buttons\\CheckButtonHilight")
        glow:SetBlendMode("ADD")
        glow:Hide()
        btn.glow = glow

        return btn
    end

    -- Кружок «Все 61 семейство» (быстрый сброс выбора специализации и семейства)
    local allSpecCircle = CreateRoundSpecIcon(filterBar, 30, "Interface\\ICONS\\Ability_Hunter_BeastMastery")
    allSpecCircle:SetPoint("LEFT", roleDropdownBtn, "RIGHT", 10, 0)
    ui.allSpecCircle = allSpecCircle

    allSpecCircle:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(addon:L("TT_ALL_FAMILIES_TITLE"), 1, 0.85, 0.2)
        GameTooltip:AddLine(addon:L("TT_ALL_FAMILIES_DESC"), 0.9, 0.9, 0.9, true)
        GameTooltip:Show()
    end)
    allSpecCircle:SetScript("OnLeave", function() GameTooltip:Hide() end)
    allSpecCircle:SetScript("OnClick", function()
        ui.viewMode = "BEASTS"
        ui.selectedTomeFilter = nil
        ui.selectedSpec = "ALL"
        ui.selectedFamily = "ALL"
        ui.currentPage = 1
        ui.selectedBeast = nil
        CloseAllDropdowns()
        addon:RefreshUI()
    end)

    -- Три кружка классов петов (Свирепость, Хитрость, Упорство) + отдельная выпадашка семейств у каждого кружка!
    wipe(ui.specGroups)
    local prevAnchor = allSpecCircle

    for specIdx, specID in ipairs(SPEC_ORDER) do
        local specDef = addon.PetSpecs and addon.PetSpecs[specID]
        if specDef then
            if C_Spell and C_Spell.GetSpellTexture then
                if specDef.spellIconID then
                    local liveTex = C_Spell.GetSpellTexture(specDef.spellIconID)
                    if liveTex then specDef.icon = liveTex end
                end
                if specDef.activeSpellID then
                    local liveActTex = C_Spell.GetSpellTexture(specDef.activeSpellID)
                    if liveActTex then specDef.activeIcon = liveActTex end
                end
            end
            local famsInSpec = {}
            for _, fam in ipairs(addon.Families or {}) do
                if fam.spec == specID then
                    table.insert(famsInSpec, fam)
                end
            end
            table.sort(famsInSpec, function(a, b)
                return GetShortFamilyName(a) < GetShortFamilyName(b)
            end)

            local circleBtn = CreateRoundSpecIcon(filterBar, 30, specDef.icon)
            circleBtn:SetPoint("LEFT", prevAnchor, "RIGHT", 10, 0)

            local dropBtn = CreateWardrobeButton(filterBar, 112, 24, addon:GetSpecName(specDef) .. " [v]", false)
            dropBtn:SetPoint("LEFT", circleBtn, "RIGHT", 3, 0)
            prevAnchor = dropBtn

            local totalRows = 1 + #famsInSpec
            local menuW = 258
            local menuH = 8 + totalRows * 19 + 4
            local specMenu = CreateFrame("Frame", nil, dropBtn, "BackdropTemplate")
            specMenu:SetSize(menuW, menuH)
            if specIdx == #SPEC_ORDER then
                specMenu:SetPoint("TOPRIGHT", dropBtn, "BOTTOMRIGHT", 0, -3)
            else
                specMenu:SetPoint("TOPLEFT", circleBtn, "BOTTOMLEFT", 0, -3)
            end
            specMenu:SetFrameStrata("FULLSCREEN_DIALOG")
            specMenu:SetClampedToScreen(true)
            ApplyBackdrop(specMenu, 0.05, 0.05, 0.06, 0.99, 0.88, 0.68, 0.18, 1.0)
            specMenu:EnableMouse(true)
            specMenu:Hide()

            local menuBtns = {}

            -- Верхний пункт в выпадашке: «Все — Свирепость / Хитрость / Упорство»
            local allSpecItem = CreateWardrobeButton(specMenu, menuW - 8, 19, string.format("|T%s:14:14:0:0|t " .. addon:L("SPEC_MENU_ALL_FMT", addon:GetSpecName(specDef), #famsInSpec), tostring(specDef.icon)), true)
            allSpecItem:SetPoint("TOPLEFT", specMenu, "TOPLEFT", 4, -4)
            allSpecItem.label:SetJustifyH("LEFT")
            allSpecItem.familyID = "ALL"
            allSpecItem.specDef = specDef
            allSpecItem.famCount = #famsInSpec
            allSpecItem:SetScript("OnEnter", function(self)
                self:SetBackdropColor(0.26, 0.20, 0.08, 0.98)
                self:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                local sName = addon:GetSpecName(specDef)
                GameTooltip:SetText((addon:IsEnglish() and "All Families: " or "Все семейства: ") .. specDef.color .. sName .. "|r", 1, 0.85, 0.2)
                GameTooltip:AddLine(addon:L("TT_ACTIVE_LABEL") .. "|cffffd100" .. addon:GetSpecActiveName(specDef) .. "|r", 1, 1, 1, true)
                GameTooltip:AddLine(addon:L("TT_PASSIVE_LABEL") .. "|cff00ff96" .. addon:GetSpecPassiveName(specDef) .. "|r — " .. addon:GetSpecPassiveDesc(specDef), 0.85, 0.85, 0.85, true)
                GameTooltip:Show()
            end)
            allSpecItem:SetScript("OnLeave", function(self)
                if self.isActiveTab then
                    self:SetBackdropColor(0.22, 0.17, 0.06, 0.98)
                    self:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
                else
                    self:SetBackdropColor(unpack(self.defaultBg))
                    self:SetBackdropBorderColor(unpack(self.defaultBorder))
                end
                GameTooltip:Hide()
            end)
            allSpecItem:SetScript("OnClick", function()
                ui.viewMode = "BEASTS"
                ui.selectedTomeFilter = nil
                ui.selectedSpec = specID
                ui.selectedFamily = "ALL"
                ui.currentPage = 1
                ui.selectedBeast = nil
                CloseAllDropdowns()
                addon:RefreshUI()
            end)
            table.insert(menuBtns, allSpecItem)

            -- Алфавитный список семейств этого класса
            for fIdx, famDef in ipairs(famsInSpec) do
                local fBtn = CreateWardrobeButton(specMenu, menuW - 8, 18, GetFamilyDropdownText(famDef), false)
                fBtn:SetPoint("TOPLEFT", specMenu, "TOPLEFT", 4, -8 - fIdx * 19)
                fBtn.label:SetJustifyH("LEFT")
                fBtn.familyID = famDef.id
                fBtn.famDef = famDef

                fBtn:SetScript("OnEnter", function(self)
                    local fd = self.famDef
                    if not fd then return end
                    self:SetBackdropColor(0.24, 0.19, 0.08, 0.98)
                    self:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:SetText(addon:GetFamilyName(fd), 1, 0.85, 0.2)
                    local exTag = fd.exotic and addon:L("TAG_EXOTIC_FULL") or ""
                    GameTooltip:AddLine(addon:L("TT_SPEC_LABEL") .. specDef.color .. addon:GetSpecName(specDef) .. "|r" .. exTag, 0.9, 0.9, 0.9)
                    GameTooltip:AddLine(addon:L("TT_ACTIVE_LABEL") .. "|cffffd100" .. addon:GetSpecActiveName(specDef) .. "|r", 0.85, 0.85, 0.85)
                    local fSkill = addon:GetFamilySkill(fd)
                    if fSkill ~= "" then
                        GameTooltip:AddLine(addon:L("TT_FAMILY_SKILL_LABEL") .. "|cff00ff96" .. fSkill .. "|r", 1, 1, 1, true)
                    end
                    local fDesc = addon:GetFamilyDesc(fd)
                    if fDesc then
                        GameTooltip:AddLine(" ")
                        GameTooltip:AddLine(fDesc, 0.85, 0.85, 0.85, true)
                    end
                    if fd.tome then
                        local learned, tome = addon:IsTomeLearned(fd.tome)
                        if tome then
                            GameTooltip:AddLine(" ")
                            if learned then
                                GameTooltip:AddLine(ICON_BOOK .. addon:L("TT_TOME_LEARNED_FMT", addon:GetTomeName(tome)), 0.2, 1.0, 0.4)
                            else
                                GameTooltip:AddLine(ICON_BOOK .. addon:L("TT_TOME_REQUIRED_FMT", addon:GetTomeName(tome)), 1.0, 0.4, 0.2)
                            end
                        end
                    end
                    GameTooltip:Show()
                end)

                fBtn:SetScript("OnLeave", function(self)
                    if self.isActiveTab then
                        self:SetBackdropColor(0.22, 0.17, 0.06, 0.98)
                        self:SetBackdropBorderColor(1.0, 0.82, 0.0, 1.0)
                    else
                        self:SetBackdropColor(unpack(self.defaultBg))
                        self:SetBackdropBorderColor(unpack(self.defaultBorder))
                    end
                    GameTooltip:Hide()
                end)

                fBtn:SetScript("OnClick", function(self)
                    ui.viewMode = "BEASTS"
                    ui.selectedTomeFilter = nil
                    ui.selectedSpec = specID
                    ui.selectedFamily = self.familyID
                    ui.currentPage = 1
                    ui.selectedBeast = nil
                    CloseAllDropdowns()
                    addon:RefreshUI()
                end)

                table.insert(menuBtns, fBtn)
            end

            local function ShowSpecTooltip(owner)
                GameTooltip:SetOwner(owner, "ANCHOR_TOP")
                local sName = addon:GetSpecName(specDef)
                GameTooltip:SetText(specDef.color .. sName .. "|r (" .. #famsInSpec .. (addon:IsEnglish() and " families)" or " семейств)"), 1, 0.85, 0.2)
                GameTooltip:AddLine(addon:L("TT_ACTIVE_LABEL") .. "|cffffd100" .. addon:GetSpecActiveName(specDef) .. "|r — " .. addon:GetSpecActiveDesc(specDef), 0.9, 0.9, 0.9, true)
                GameTooltip:AddLine(addon:L("TT_PASSIVE_LABEL") .. "|cff00ff96" .. addon:GetSpecPassiveName(specDef) .. "|r — " .. addon:GetSpecPassiveDesc(specDef), 0.85, 0.85, 0.85, true)
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(addon:IsEnglish()
                    and "|cffffd100LMB:|r Choose a family from the list  |  |cffffd100RMB:|r Reset"
                    or "|cffffd100ЛКМ:|r Выбрать семейство из списка  |  |cffffd100ПКМ:|r Сбросить", 0.7, 0.9, 1.0)
                GameTooltip:Show()
            end

            circleBtn:SetScript("OnEnter", ShowSpecTooltip)
            circleBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

            local function ToggleSpecMenu(_, button)
                if button == "RightButton" then
                    ui.viewMode = "BEASTS"
                    ui.selectedTomeFilter = nil
                    ui.selectedSpec = "ALL"
                    ui.selectedFamily = "ALL"
                    ui.currentPage = 1
                    ui.selectedBeast = nil
                    CloseAllDropdowns()
                    addon:RefreshUI()
                elseif specMenu:IsShown() then
                    CloseAllDropdowns()
                else
                    CloseAllDropdowns()
                    specMenu:Show()
                end
            end

            circleBtn:SetScript("OnClick", function(_, button)
                if button == "RightButton" then
                    ToggleSpecMenu(nil, "RightButton")
                else
                    local wasShown = specMenu:IsShown()
                    ui.viewMode = "BEASTS"
                    ui.selectedTomeFilter = nil
                    ui.selectedSpec = specID
                    ui.selectedFamily = "ALL"
                    ui.currentPage = 1
                    ui.selectedBeast = nil
                    CloseAllDropdowns()
                    if not wasShown then
                        specMenu:Show()
                    end
                    addon:RefreshUI()
                end
            end)

            dropBtn:SetScript("OnClick", ToggleSpecMenu)

            ui.specGroups[specID] = {
                specID = specID,
                specDef = specDef,
                famsInSpec = famsInSpec,
                circleBtn = circleBtn,
                dropBtn = dropBtn,
                menu = specMenu,
                menuBtns = menuBtns,
            }
        end
    end

    -- 5. ЦЕНТРАЛЬНАЯ СЕТКА 6x3 = 18 ПРЕВЬЮ-КАРТОЧЕК С 3D-МОДЕЛЯМИ (PlayerModel)
    local gridContainer = CreateFrame("Frame", nil, wardrobeCanvas)
    gridContainer:SetPoint("TOPLEFT", wardrobeCanvas, "TOPLEFT", 20, -54)
    gridContainer:SetSize(680, 386)
    ui.gridContainer = gridContainer

    local cardW, cardH = 104, 120
    local gapX, gapY = 11, 12

    for idx = 1, PAGE_SIZE do
        local col = (idx - 1) % GRID_COLS
        local row = math.floor((idx - 1) / GRID_COLS)

        local card = CreateFrame("Button", nil, gridContainer, "BackdropTemplate")
        card:SetSize(cardW, cardH)
        card:SetPoint("TOPLEFT", gridContainer, "TOPLEFT", col * (cardW + gapX), -row * (cardH + gapY))
        card:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        ApplyBackdrop(card, 0.04, 0.04, 0.05, 0.96, 0.24, 0.22, 0.18, 1.0)

        -- 3D-превью с шаблоном ModelWithControlsTemplate (гарантированная инициализация 3D-камеры!)
        local model = CreateFrame("PlayerModel", nil, card, "ModelWithControlsTemplate")
        model:SetPoint("TOPLEFT", card, "TOPLEFT", 3, -3)
        model:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -3, 22)
        if model.controlFrame then
            model.controlFrame:Hide()
        end
        model:SetScript("OnEnter", nil)
        model:SetScript("OnLeave", nil)
        model:EnableMouse(false)
        model:EnableMouseWheel(false)
        card.model = model

        local nameBg = card:CreateTexture(nil, "OVERLAY")
        nameBg:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 1, 1)
        nameBg:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -1, 1)
        nameBg:SetHeight(21)
        nameBg:SetColorTexture(0.02, 0.02, 0.03, 0.88)

        local nameFS = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nameFS:SetPoint("LEFT", nameBg, "LEFT", 4, 0)
        nameFS:SetPoint("RIGHT", nameBg, "RIGHT", -4, 0)
        nameFS:SetJustifyH("CENTER")
        nameFS:SetWordWrap(false)
        card.nameFS = nameFS

        local roleBadge = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        roleBadge:SetPoint("TOPLEFT", card, "TOPLEFT", 5, -4)
        roleBadge:SetJustifyH("LEFT")
        card.roleBadge = roleBadge

        local checkBadge = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        checkBadge:SetPoint("TOPRIGHT", card, "TOPRIGHT", -4, -4)
        checkBadge:SetText(ICON_READY)
        checkBadge:Hide()
        card.checkBadge = checkBadge

        card:SetScript("OnEnter", function(self)
            if self.tome then
                self:SetBackdropBorderColor(1.0, 0.85, 0.20, 1.0)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                local learned = addon:IsTomeLearned(self.tome.id)
                local tName = addon:GetTomeName(self.tome)
                local tCat = addon:GetTomeCategoryName(self.tome)
                local tDrop = addon:GetTomeDropRateText(self.tome)
                local tExp = addon:GetTomeExpectedKillsText(self.tome)
                local tSrc = addon:GetTomeSource(self.tome)
                GameTooltip:SetText(ICON_BOOK .. " " .. tName, 1, 0.85, 0.2)
                if not addon:IsEnglish() and self.tome.enName then
                    GameTooltip:AddLine(self.tome.enName, 0.72, 0.72, 0.78)
                end
                if tCat ~= "" then
                    GameTooltip:AddLine(addon:L("TT_CARD_UNLOCKS_FMT", tCat, self.tome.beastCount or 0), 0.9, 0.9, 0.9, true)
                end
                if learned then
                    GameTooltip:AddLine(ICON_READY .. addon:L("TT_CARD_SKILL_LEARNED"), 0.2, 1.0, 0.4)
                else
                    GameTooltip:AddLine(ICON_STAR .. addon:L("TT_CARD_SKILL_UNLEARNED"), 1.0, 0.55, 0.2)
                end
                if tDrop then
                    GameTooltip:AddLine(addon:L("TT_CARD_DROP_CHANCE_FMT", tDrop), 0.9, 0.9, 0.9, true)
                end
                if tExp then
                    GameTooltip:AddLine(addon:L("TT_CARD_EXPECTED_FMT", tExp), 0.85, 0.85, 0.9, true)
                end
                if self.tome.isDrop then
                    local tries, luckPct = addon:GetTomeAttempts(self.tome.id)
                    if luckPct and luckPct > 0 then
                        GameTooltip:AddLine(addon:L("TT_CARD_TRIES_LUCK_FMT", tries, luckPct))
                    else
                        GameTooltip:AddLine(addon:L("TT_CARD_TRIES_FMT", tries))
                    end
                end
                if tSrc then
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine(addon:L("TT_CARD_WHERE_GET_FMT", tSrc), 0.92, 0.90, 0.85, true)
                end
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(addon:L("TT_CARD_TOME_HELP1"), 0.7, 0.9, 1.0)
                GameTooltip:AddLine(addon:L("TT_CARD_TOME_HELP2"), 0.6, 1.0, 0.7)
                GameTooltip:Show()
                return
            end

            if not self.beast then return end
            self:SetBackdropBorderColor(1.0, 0.85, 0.20, 1.0)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            local fam = addon.FamilyByID[self.beast.family]
            local spec = fam and addon.PetSpecs[fam.spec]
            GameTooltip:SetText(addon:GetBeastName(self.beast), 1, 0.85, 0.2)
            local bSub = addon:GetBeastSubTitle(self.beast)
            if bSub ~= "" then
                GameTooltip:AddLine(bSub, 0.8, 0.8, 0.85, true)
            end
            if fam then
                GameTooltip:AddDoubleLine(addon:L("TT_CARD_FAMILY_FMT", addon:GetFamilyName(fam)), spec and (spec.color .. addon:GetSpecName(spec) .. "|r") or "")
                GameTooltip:AddLine(addon:L("TT_CARD_SKILL_FMT", addon:GetFamilySkill(fam)), 0.9, 0.9, 0.9, true)
            end
            if self.beast.tomes and #self.beast.tomes > 0 then
                for _, tKey in ipairs(self.beast.tomes) do
                    local learned, tome = addon:IsTomeLearned(tKey)
                    if tome then
                        if learned then
                            GameTooltip:AddLine(ICON_BOOK .. addon:L("TT_CARD_TOME_OK_FMT", addon:GetTomeName(tome)), 0.4, 1.0, 0.5, true)
                        else
                            GameTooltip:AddLine(ICON_BOOK .. addon:L("TT_CARD_TOME_NEED_FMT", addon:GetTomeName(tome)), 1.0, 0.85, 0.55, true)
                        end
                    end
                end
            end
            local bZone = addon:GetBeastZone(self.beast)
            if bZone ~= "" then
                GameTooltip:AddLine(addon:L("TT_CARD_ZONE_FMT", bZone), 0.9, 0.9, 0.9)
            end
            local exclLine, exclR, exclG, exclB = addon:GetBeastExclusivityLine(self.beast, false)
            if exclLine then
                GameTooltip:AddLine(exclLine, exclR or 0.9, exclG or 0.9, exclB or 0.9, true)
            end
            if self.beast.questOnly then
                GameTooltip:AddLine(addon:L("UNIT_TT_QUEST_ONLY_WARN"), 1.0, 0.4, 0.0, true)
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(addon:L("TT_CARD_BEAST_HELP"), 0.7, 0.9, 1.0)
            GameTooltip:Show()
        end)

        card:SetScript("OnLeave", function(self)
            GameTooltip:Hide()
            addon:UpdateCardBorder(self)
        end)

        card:SetScript("OnClick", function(self, button)
            if self.tome then
                CloseAllDropdowns()
                if button == "LeftButton" and IsShiftKeyDown() then
                    ui.viewMode = "BEASTS"
                    ui.selectedTomeFilter = self.tome.id
                    ui.selectedFamily = "ALL"
                    ui.selectedSpec = "ALL"
                    ui.selectedRole = "ALL"
                    wipe(ui.selectedCheckFilters)
                    ui.currentPage = 1
                    ui.selectedBeast = nil
                    addon:RefreshUI()
                    return
                end
                ui.selectedTome = self.tome
                if ui.sideDock and not ui.sideDock:IsShown() then
                    ui.sideDock:Show()
                end
                addon:RefreshUI()
                if button == "RightButton" then
                    addon:NavigateToBeast(self.tome, 1, false)
                end
                return
            end

            if not self.beast then return end
            CloseAllDropdowns()
            ui.selectedBeast = self.beast
            if ui.sideDock and not ui.sideDock:IsShown() then
                ui.sideDock:Show()
            end
            addon:RefreshUI()
            if button == "RightButton" then
                addon:NavigateToBeast(self.beast, 1, IsShiftKeyDown())
            end
        end)

        ui.gridCards[idx] = card
    end

    -- 6. Нижний бар пагинации («Стр. 1/147  [<] [>]»)
    local pageBar = CreateFrame("Frame", nil, wardrobeCanvas)
    pageBar:SetPoint("BOTTOM", wardrobeCanvas, "BOTTOM", 0, 12)
    pageBar:SetSize(260, 26)
    ui.pageBar = pageBar

    local pageText = pageBar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    pageText:SetPoint("LEFT", pageBar, "LEFT", 16, 0)
    pageText:SetText(addon:L("PAGE_FMT", 1, 1))
    ui.pageText = pageText

    local prevBtn = CreateWardrobeButton(pageBar, 28, 24, "<", false)
    prevBtn:SetPoint("LEFT", pageText, "RIGHT", 12, 0)
    prevBtn:SetScript("OnClick", function()
        if ui.currentPage > 1 then
            ui.currentPage = ui.currentPage - 1
            addon:RefreshUI()
        end
    end)
    ui.prevBtn = prevBtn

    local nextBtn = CreateWardrobeButton(pageBar, 28, 24, ">", false)
    nextBtn:SetPoint("LEFT", prevBtn, "RIGHT", 6, 0)
    nextBtn:SetScript("OnClick", function()
        if ui.currentPage < ui.totalPages then
            ui.currentPage = ui.currentPage + 1
            addon:RefreshUI()
        end
    end)
    ui.nextBtn = nextBtn

    -- ========================================================================
    -- 7. БОКОВОЙ ТУЛТИП-ДОК СПРАВА ПРИ КЛИКЕ НА ПРЕВЬЮШКУ (SIDE INSPECTOR)
    -- ========================================================================
    local dock = CreateFrame("Frame", "BeastCollectorSideDock", f, "BackdropTemplate")
    dock:SetWidth(374)
    dock:SetPoint("TOPLEFT", f, "TOPRIGHT", 4, 0)
    dock:SetPoint("BOTTOMLEFT", f, "BOTTOMRIGHT", 4, 0)
    ApplyBackdrop(dock, 0.06, 0.06, 0.07, 0.98, 0.85, 0.68, 0.18, 1.0)
    ui.sideDock = dock

    local dockHeader = CreateFrame("Frame", nil, dock, "BackdropTemplate")
    dockHeader:SetPoint("TOPLEFT", dock, "TOPLEFT", 2, -2)
    dockHeader:SetPoint("TOPRIGHT", dock, "TOPRIGHT", -2, -2)
    dockHeader:SetHeight(28)
    ApplyBackdrop(dockHeader, 0.14, 0.11, 0.08, 0.98, 0.32, 0.26, 0.16, 1.0)

    local dockTitle = dockHeader:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    dockTitle:SetPoint("CENTER", dockHeader, "CENTER", 0, 0)
    dockTitle:SetText(ICON_PAW .. addon:L("DOCK_TITLE_BEAST"))
    ui.dockTitle = dockTitle

    local dockClose = CreateWardrobeButton(dockHeader, 22, 22, "X", false)
    dockClose:SetPoint("RIGHT", dockHeader, "RIGHT", -4, 0)
    dockClose:SetScript("OnClick", function() dock:Hide() end)

    -- Крупная интерактивная 3D-примерочная зверя
    local bigModelBox = CreateFrame("Frame", nil, dock, "BackdropTemplate")
    bigModelBox:SetPoint("TOPLEFT", dock, "TOPLEFT", 10, -36)
    bigModelBox:SetPoint("TOPRIGHT", dock, "TOPRIGHT", -10, -36)
    bigModelBox:SetHeight(178)
    ApplyBackdrop(bigModelBox, 0.03, 0.03, 0.04, 0.98, 0.30, 0.26, 0.18, 1.0)

    local bigModel = CreateFrame("PlayerModel", nil, bigModelBox, "ModelWithControlsTemplate")
    bigModel:SetPoint("TOPLEFT", bigModelBox, "TOPLEFT", 3, -3)
    bigModel:SetPoint("BOTTOMRIGHT", bigModelBox, "BOTTOMRIGHT", -3, 3)
    bigModel.facing = 0.45
    bigModel.zoomLevel = 0.1
    bigModel.minZoom = -0.5
    bigModel.maxZoom = 1.5
    bigModel:EnableMouse(true)
    bigModel:EnableMouseWheel(true)
    ui.bigModel = bigModel

    local rotateHint = bigModelBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    rotateHint:SetPoint("BOTTOMRIGHT", bigModelBox, "BOTTOMRIGHT", -6, 4)
    rotateHint:SetText(addon:L("DOCK_ROTATE_HINT"))
    ui.rotateHint = rotateHint

    local dockStatusBadge = bigModelBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    dockStatusBadge:SetPoint("TOPLEFT", bigModelBox, "TOPLEFT", 8, -8)
    ui.dockStatusBadge = dockStatusBadge

    local dockRarityBadge = bigModelBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    dockRarityBadge:SetPoint("TOPRIGHT", bigModelBox, "TOPRIGHT", -8, -8)
    ui.dockRarityBadge = dockRarityBadge

    local dockBeastName = dock:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    dockBeastName:SetPoint("TOPLEFT", bigModelBox, "BOTTOMLEFT", 2, -8)
    dockBeastName:SetPoint("RIGHT", dock, "RIGHT", -12, 0)
    dockBeastName:SetJustifyH("LEFT")
    dockBeastName:SetWordWrap(false)
    dockBeastName:SetTextColor(1.0, 0.85, 0.2, 1.0)
    ui.dockBeastName = dockBeastName

    local dockSubTitle = dock:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dockSubTitle:SetPoint("TOPLEFT", dockBeastName, "BOTTOMLEFT", 0, -2)
    dockSubTitle:SetPoint("RIGHT", dock, "RIGHT", -12, 0)
    dockSubTitle:SetJustifyH("LEFT")
    dockSubTitle:SetWordWrap(false)
    dockSubTitle:SetTextColor(0.78, 0.78, 0.82, 1.0)
    ui.dockSubTitle = dockSubTitle

    -- Прокручиваемое досье (Что умеет + Фолиант + Где водится + Список мобов + Как приручить)
    local infoBox = CreateFrame("Frame", nil, dock, "BackdropTemplate")
    infoBox:SetPoint("TOPLEFT", dockSubTitle, "BOTTOMLEFT", -2, -8)
    infoBox:SetPoint("BOTTOMRIGHT", dock, "BOTTOMRIGHT", -10, 68)
    ApplyBackdrop(infoBox, 0.04, 0.04, 0.05, 0.96, 0.24, 0.22, 0.18, 1.0)

    local infoScroll = CreateFrame("ScrollFrame", "BeastCollectorDockScroll", infoBox, "UIPanelScrollFrameTemplate")
    infoScroll:SetPoint("TOPLEFT", infoBox, "TOPLEFT", 8, -8)
    infoScroll:SetPoint("BOTTOMRIGHT", infoBox, "BOTTOMRIGHT", -26, 8)

    local infoContent = CreateFrame("Frame", nil, infoScroll)
    infoContent:SetSize(316, 1)
    infoScroll:SetScrollChild(infoContent)
    ui.infoContent = infoContent

    local detailsFS = infoContent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    detailsFS:SetPoint("TOPLEFT", infoContent, "TOPLEFT", 0, 0)
    detailsFS:SetWidth(312)
    detailsFS:SetJustifyH("LEFT")
    detailsFS:SetJustifyV("TOP")
    detailsFS:SetWordWrap(true)
    if detailsFS.SetSpacing then
        detailsFS:SetSpacing(3)
    end
    ui.detailsFS = detailsFS

    -- НИЖНИЕ КНОПКИ В БОКОВОМ ДОКЕ
    local btnNavigate = CreateWardrobeButton(dock, 354, 26, ICON_PIN .. addon:L("BTN_NAV_BEAST"), true)
    btnNavigate:SetPoint("BOTTOMLEFT", dock, "BOTTOMLEFT", 10, 36)
    btnNavigate:SetScript("OnClick", function()
        if ui.viewMode == "TOMES" and ui.selectedTome then
            addon:NavigateToBeast(ui.selectedTome, nil, false)
        elseif ui.selectedBeast then
            addon:NavigateToBeast(ui.selectedBeast, nil, false)
        end
    end)
    ui.btnNavigate = btnNavigate

    local btnShowMap = CreateWardrobeButton(dock, 88, 22, addon:L("BTN_SHOW_MAP"), false)
    btnShowMap:SetPoint("BOTTOMLEFT", dock, "BOTTOMLEFT", 10, 10)
    btnShowMap:SetScript("OnClick", function()
        if ui.viewMode == "TOMES" and ui.selectedTome then
            addon:NavigateToBeast(ui.selectedTome, 1, true)
        elseif ui.selectedBeast then
            addon:NavigateToBeast(ui.selectedBeast, 1, true)
        end
    end)
    ui.btnShowMap = btnShowMap

    local btnToggleCol = CreateWardrobeButton(dock, 118, 22, ICON_READY .. addon:L("BTN_MARK_COLLECTED"), false)
    btnToggleCol:SetPoint("LEFT", btnShowMap, "RIGHT", 4, 0)
    btnToggleCol:SetScript("OnClick", function()
        if ui.viewMode == "TOMES" and ui.selectedTome then
            addon:ToggleManualTome(ui.selectedTome.id)
        elseif ui.selectedBeast then
            addon:ToggleManualCollected(ui.selectedBeast)
        end
    end)
    ui.btnToggleCol = btnToggleCol

    local btnWowhead = CreateWardrobeButton(dock, 70, 22, "Wowhead", false)
    btnWowhead:SetPoint("LEFT", btnToggleCol, "RIGHT", 4, 0)
    btnWowhead:SetScript("OnClick", function()
        if ui.viewMode == "TOMES" and ui.selectedTome then
            -- В режиме Фолиантов эта кнопка открывает всех зверей, которых разблокирует этот фолиант!
            ui.viewMode = "BEASTS"
            ui.selectedTomeFilter = ui.selectedTome.id
            ui.selectedFamily = "ALL"
            ui.selectedSpec = "ALL"
            ui.selectedRole = "ALL"
            wipe(ui.selectedCheckFilters)
            ui.currentPage = 1
            ui.selectedBeast = nil
            addon:RefreshUI()
        elseif ui.selectedBeast and ui.selectedBeast.npcID then
            local whPrefix = addon:IsEnglish() and "https://www.wowhead.com/npc=%d" or "https://www.wowhead.com/ru/npc=%d"
            local url = string.format(whPrefix, ui.selectedBeast.npcID)
            addon:ShowCopyLinkPopup(url, addon:GetBeastName(ui.selectedBeast) .. " — Wowhead")
        end
    end)
    ui.btnWowhead = btnWowhead

    local btnPetopia = CreateWardrobeButton(dock, 66, 22, "Petopia", false)
    btnPetopia:SetPoint("LEFT", btnWowhead, "RIGHT", 4, 0)
    btnPetopia:SetScript("OnClick", function()
        if ui.viewMode == "TOMES" and ui.selectedTome then
            local url
            local isEN = addon:IsEnglish()
            if ui.selectedTome.itemID then
                url = string.format(isEN and "https://www.wowhead.com/item=%d" or "https://www.wowhead.com/ru/item=%d", ui.selectedTome.itemID)
            elseif ui.selectedTome.questID then
                url = string.format(isEN and "https://www.wowhead.com/quest=%d" or "https://www.wowhead.com/ru/quest=%d", ui.selectedTome.questID)
            else
                url = "https://www.wow-petopia.com/"
            end
            addon:ShowCopyLinkPopup(url, addon:GetTomeName(ui.selectedTome) .. " — Wowhead")
        elseif ui.selectedBeast then
            local slug = ui.selectedBeast.lookID or ui.selectedBeast.id
            local url = string.format("https://www.wow-petopia.com/look.php?id=%s", tostring(slug))
            addon:ShowCopyLinkPopup(url, addon:GetBeastName(ui.selectedBeast) .. " — Petopia")
        end
    end)
    ui.btnPetopia = btnPetopia

    -- ========================================================================
    -- 8. ВСТРОЕННАЯ ПАНЕЛЬ НАСТРОЕК (3D-СТРЕЛКА [BC], TOMTOM И ИНТЕРФЕЙС)
    -- ========================================================================
    local settingsPanel = CreateFrame("Frame", nil, wardrobeCanvas)
    settingsPanel:SetAllPoints(wardrobeCanvas)
    settingsPanel:Hide()
    ui.settingsPanel = settingsPanel

    local leftCard = CreateFrame("Frame", nil, settingsPanel, "BackdropTemplate")
    leftCard:SetPoint("TOPLEFT", settingsPanel, "TOPLEFT", 14, -14)
    leftCard:SetPoint("BOTTOMLEFT", settingsPanel, "BOTTOMLEFT", 14, 14)
    leftCard:SetWidth(340)
    ApplyBackdrop(leftCard, 0.05, 0.05, 0.06, 0.96, 0.36, 0.30, 0.18, 1.0)

    local rightCard = CreateFrame("Frame", nil, settingsPanel, "BackdropTemplate")
    rightCard:SetPoint("TOPRIGHT", settingsPanel, "TOPRIGHT", -14, -14)
    rightCard:SetPoint("BOTTOMRIGHT", settingsPanel, "BOTTOMRIGHT", -14, 14)
    rightCard:SetWidth(340)
    ApplyBackdrop(rightCard, 0.05, 0.05, 0.06, 0.96, 0.36, 0.30, 0.18, 1.0)

    local leftTitle = leftCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    leftTitle:SetPoint("TOPLEFT", leftCard, "TOPLEFT", 14, -12)
    leftTitle:SetTextColor(1.0, 0.85, 0.2, 1.0)

    local rightTitle = rightCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    rightTitle:SetPoint("TOPLEFT", rightCard, "TOPLEFT", 14, -12)
    rightTitle:SetTextColor(1.0, 0.85, 0.2, 1.0)

    local function CreateSettingsCheckbox(parent, yOffset, getter, setter, tooltipFunc)
        local row = CreateWardrobeButton(parent, 312, 24, "", false)
        row:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, yOffset)
        row.label:SetJustifyH("LEFT")
        row.label:ClearAllPoints()
        row.label:SetPoint("LEFT", row, "LEFT", 8, 0)
        row.label:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        row.getter = getter
        row.setter = setter
        row:SetScript("OnClick", function()
            local nextVal = not getter()
            setter(nextVal)
            addon:RefreshSettingsPanel()
        end)
        if tooltipFunc then
            row:HookScript("OnEnter", function(self)
                local tTitle, tDesc = tooltipFunc()
                if tTitle then
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:SetText(tTitle, 1, 0.85, 0.2)
                    if tDesc then
                        GameTooltip:AddLine(tDesc, 0.92, 0.92, 0.92, true)
                    end
                    GameTooltip:Show()
                end
            end)
            row:HookScript("OnLeave", function()
                GameTooltip:Hide()
            end)
        end
        return row
    end

    -- Чекбоксы левой колонки (3D-стрелка [BC])
    local cbShowArrow = CreateSettingsCheckbox(leftCard, -38,
        function() return addon.db and addon.db.settings and addon.db.settings.show3DArrow ~= false end,
        function(v)
            addon.db.settings.show3DArrow = v
            if addon.RefreshArrowVisibility then addon:RefreshArrowVisibility() end
        end,
        function()
            local en = addon:IsEnglish()
            return en and "Show [BC] 3D Navigator Arrow" or "Показывать 3D-стрелку навигатора [BC]",
                en and "Enables the built-in 3D directional arrow when plotting routes to beasts or taming tomes. If disabled while TomTom is installed, BeastCollector automatically hands waypoints over to TomTom."
                    or "Включает собственную 3D-стрелку BeastCollector при прокладке маршрута к зверям и фолиантам. Если выключить её при установленном TomTom — маршруты автоматически пойдут через стрелку TomTom."
        end
    )

    local cbArrowTitle = CreateSettingsCheckbox(leftCard, -66,
        function() return addon.db and addon.db.settings and addon.db.settings.arrowShowTitle ~= false end,
        function(v)
            addon.db.settings.arrowShowTitle = v
            if addon.RefreshArrowVisibility then addon:RefreshArrowVisibility() end
        end,
        function()
            local en = addon:IsEnglish()
            return en and "Show Target Name Pill Above Arrow" or "Плашка цели [BC • Имя] над стрелкой",
                en and "Displays a compact dark-emerald header badge with the current portal step or beast name."
                    or "Показывает компактную плашку над 3D-стрелкой с именем зверя или текущим шагом портального маршрута."
        end
    )

    local cbArrowETA = CreateSettingsCheckbox(leftCard, -94,
        function() return addon.db and addon.db.settings and addon.db.settings.arrowShowETA ~= false end,
        function(v)
            addon.db.settings.arrowShowETA = v
            if addon.RefreshArrowVisibility then addon:RefreshArrowVisibility() end
        end,
        function()
            local en = addon:IsEnglish()
            return en and "Show Travel ETA Below Distance" or "Показывать время подлёта (~ETA)",
                en and "Displays smoothed arrival time (~seconds / minutes) based on your live flight or ground speed."
                    or "Показывает плавный расчёт времени прибытия (~сек / мин) под счётчиком дистанции во время полёта или бега."
        end
    )

    local cbArrowLock = CreateSettingsCheckbox(leftCard, -122,
        function() return addon.db and addon.db.settings and addon.db.settings.arrowLocked == true end,
        function(v)
            addon.db.settings.arrowLocked = v
        end,
        function()
            local en = addon:IsEnglish()
            return en and "Lock Arrow Position" or "Закрепить позицию стрелки на экране",
                en and "Prevents accidentally dragging the 3D arrow with Left-Click during combat or skyriding."
                    or "Защищает 3D-стрелку от случайного перетаскивания мышкой во время боя или полётов."
        end
    )

    -- Масштаб 3D-стрелки
    local scaleLabel = leftCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    scaleLabel:SetPoint("TOPLEFT", leftCard, "TOPLEFT", 16, -158)
    scaleLabel:SetTextColor(0.95, 0.85, 0.55, 1.0)

    local SCALE_PRESETS = { 0.75, 0.90, 1.00, 1.15, 1.30, 1.50 }
    local scaleBtns = {}
    for idx, sc in ipairs(SCALE_PRESETS) do
        local b = CreateWardrobeButton(leftCard, 48, 22, string.format("%d%%", math.floor(sc * 100 + 0.5)), false)
        b:SetPoint("TOPLEFT", leftCard, "TOPLEFT", 14 + (idx - 1) * 53, -176)
        b.scaleVal = sc
        b:SetScript("OnClick", function()
            if addon.SetArrowScale then
                addon:SetArrowScale(sc)
            end
            if addon.ShowArrowDemo then
                addon:ShowArrowDemo(5.0)
            end
        end)
        scaleBtns[idx] = b
    end

    -- Совместимость с TomTom (3 режима без конфликтов)
    local tomtomHeader = leftCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    tomtomHeader:SetPoint("TOPLEFT", leftCard, "TOPLEFT", 16, -212)
    tomtomHeader:SetTextColor(1.0, 0.85, 0.25, 1.0)

    local tomtomStatus = leftCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tomtomStatus:SetPoint("TOPLEFT", leftCard, "TOPLEFT", 16, -228)
    tomtomStatus:SetTextColor(0.72, 0.82, 0.78, 1.0)

    local TOMTOM_MODES = {
        {
            id = "AUTO",
            ru = "Авто: 3D-стрелка [BC] (без дубля TomTom)",
            en = "Auto: [BC] 3D Arrow only (no TomTom duplicate)",
            descRU = "Рекомендуемый режим: маршруты BeastCollector ведут через встроенную 3D-стрелку [BC] и карту Blizzard, не пробуждая вторую стрелку TomTom поверх экрана.",
            descEN = "Recommended: BeastCollector routes use the built-in [BC] 3D Arrow + Blizzard map pin without waking up a duplicate TomTom arrow.",
        },
        {
            id = "YIELD_TOMTOM",
            ru = "Уступать TomTom (скрывать [BC], если есть TomTom)",
            en = "Prefer TomTom (hide [BC] arrow if TomTom active)",
            descRU = "Если аддон TomTom включён, BeastCollector передаёт маршрут в стрелку TomTom и автоматически прячет свою 3D-стрелку [BC].",
            descEN = "When TomTom is loaded and active, BeastCollector sends routes to TomTom's Crazy Arrow and automatically hides the [BC] 3D arrow.",
        },
        {
            id = "BOTH",
            ru = "Обе системы: стрелка [BC] + точки TomTom на карте",
            en = "Both: [BC] 3D Arrow + TomTom map pins",
            descRU = "Показывает 3D-стрелку [BC] и одновременно ставит иконки точек спавна на карту/миникарту через TomTom (без перехвата стрелки TomTom).",
            descEN = "Shows the [BC] 3D Arrow while also placing spawn pins on the world map and minimap via TomTom (without hijacking TomTom's arrow).",
        },
    }

    local tomtomBtns = {}
    for idx, m in ipairs(TOMTOM_MODES) do
        local b = CreateWardrobeButton(leftCard, 312, 23, "", false)
        b:SetPoint("TOPLEFT", leftCard, "TOPLEFT", 14, -248 - (idx - 1) * 26)
        b.label:SetJustifyH("LEFT")
        b.label:ClearAllPoints()
        b.label:SetPoint("LEFT", b, "LEFT", 8, 0)
        b.label:SetPoint("RIGHT", b, "RIGHT", -8, 0)
        b.modeDef = m
        b:SetScript("OnClick", function()
            addon.db.settings.tomtomMode = m.id
            if addon.RefreshArrowVisibility then addon:RefreshArrowVisibility() end
            if addon.activePortalRoute and addon.ActivateCurrentRouteStep then
                addon:ActivateCurrentRouteStep(true)
            end
            addon:RefreshSettingsPanel()
        end)
        b:HookScript("OnEnter", function(self)
            local en = addon:IsEnglish()
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(en and m.en or m.ru, 1, 0.85, 0.2)
            GameTooltip:AddLine(en and m.descEN or m.descRU, 0.92, 0.92, 0.92, true)
            GameTooltip:Show()
        end)
        b:HookScript("OnLeave", function() GameTooltip:Hide() end)
        tomtomBtns[idx] = b
    end

    local btnPreviewArrow = CreateWardrobeButton(leftCard, 152, 26, "", true)
    btnPreviewArrow:SetPoint("BOTTOMLEFT", leftCard, "BOTTOMLEFT", 14, 14)
    btnPreviewArrow:SetScript("OnClick", function()
        if addon.db and addon.db.settings then
            addon.db.settings.show3DArrow = true
        end
        if addon.ShowArrowDemo then
            addon:ShowArrowDemo(8.0)
        end
        addon:RefreshSettingsPanel()
    end)

    local btnResetArrow = CreateWardrobeButton(leftCard, 152, 26, "", false)
    btnResetArrow:SetPoint("BOTTOMRIGHT", leftCard, "BOTTOMRIGHT", -14, 14)
    btnResetArrow:SetScript("OnClick", function()
        if addon.ResetArrowPosition then
            addon:ResetArrowPosition(true)
        end
        addon:RefreshSettingsPanel()
    end)

    -- Правая колонка (Тултипы, Квестовый радар, Миникарта и Язык)
    local cbUnitTT = CreateSettingsCheckbox(rightCard, -38,
        function() return addon.db and addon.db.settings and addon.db.settings.showUnitTooltips ~= false end,
        function(v) addon.db.settings.showUnitTooltips = v end,
        function()
            local en = addon:IsEnglish()
            return en and "Open-World Beast & Tome Tooltips" or "Тултипы зверей и фолиантов в мире",
                en and "Appends family abilities, collection status, model exclusivity, and tome drop attempts when hovering beasts in the world."
                    or "Добавляет способности семейства, статус в стойлах, уникальность модели и счётчик траев книг в тултип мобов при наведении мыши."
        end
    )

    local cbQuestBanner = CreateSettingsCheckbox(rightCard, -66,
        function() return addon.db and addon.db.settings and addon.db.settings.showQuestAlertBanner ~= false end,
        function(v) addon.db.settings.showQuestAlertBanner = v end,
        function()
            local en = addon:IsEnglish()
            return en and "Quest-Exclusive Beast Alert Banner" or "Баннер-радар квестовых эксклюзивов",
                en and "Pops up a warning banner if an uncollected quest-phase-only beast spawns near you so you tame it before turning in the quest."
                    or "Показывает предупреждающий баннер, если рядом появился несобранный зверь, доступный только внутри текущей фазы квеста."
        end
    )

    local cbQuestSound = CreateSettingsCheckbox(rightCard, -94,
        function() return addon.db and addon.db.settings and addon.db.settings.questAlertSound ~= false end,
        function(v) addon.db.settings.questAlertSound = v end,
        function()
            local en = addon:IsEnglish()
            return en and "Quest-Exclusive Alert Sound" or "Звуковой сигнал квестового радара",
                en and "Plays an alert sound when an uncollected quest-exclusive beast is detected."
                    or "Проигрывает звуковое оповещение при срабатывании баннера квестового эксклюзива."
        end
    )

    local cbMinimap = CreateSettingsCheckbox(rightCard, -122,
        function() return addon.db and addon.db.minimap and not addon.db.minimap.hide end,
        function(v)
            addon.db.minimap = addon.db.minimap or {}
            addon.db.minimap.hide = not v
            addon:SetupRoundMinimapButton()
        end,
        function()
            local en = addon:IsEnglish()
            return en and "Show Round Minimap Button" or "Показывать круглую кнопку у миникарты",
                en and "Toggles the draggable BeastCollector button on the minimap border."
                    or "Включает или скрывает круглую кнопку BeastCollector на ободке миникарты."
        end
    )

    local btnCycleIcon = CreateWardrobeButton(rightCard, 312, 24, "", false)
    btnCycleIcon:SetPoint("TOPLEFT", rightCard, "TOPLEFT", 14, -154)
    btnCycleIcon:SetScript("OnClick", function()
        addon.db.minimap = addon.db.minimap or { iconIdx = 1 }
        local nextIdx = ((addon.db.minimap.iconIdx or 1) % #MINIMAP_ICONS) + 1
        addon.db.minimap.iconIdx = nextIdx
        addon:SetupRoundMinimapButton()
        if addon.ldbObj and MINIMAP_ICONS[nextIdx] then
            addon.ldbObj.icon = MINIMAP_ICONS[nextIdx].icon
        end
        addon:RefreshSettingsPanel()
    end)

    local langHeader = rightCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    langHeader:SetPoint("TOPLEFT", rightCard, "TOPLEFT", 16, -194)
    langHeader:SetTextColor(1.0, 0.85, 0.25, 1.0)

    local LANG_CHOICES = {
        { id = "AUTO", ru = "Авто (Клиент)", en = "Auto (Client)" },
        { id = "ruRU", ru = "Русский (RU)",  en = "Русский (RU)" },
        { id = "enUS", ru = "English (EN)",  en = "English (EN)" },
    }
    local langChoiceBtns = {}
    for idx, lc in ipairs(LANG_CHOICES) do
        local b = CreateWardrobeButton(rightCard, 100, 24, lc.ru, false)
        b:SetPoint("TOPLEFT", rightCard, "TOPLEFT", 14 + (idx - 1) * 106, -214)
        b.langID = lc.id
        b.lc = lc
        b:SetScript("OnClick", function()
            addon.db.settings.language = lc.id
            if addon.ApplyLocaleToStaticUI then addon:ApplyLocaleToStaticUI() end
            addon:RefreshUI()
        end)
        langChoiceBtns[idx] = b
    end

    local slashHintFS = rightCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    slashHintFS:SetPoint("TOPLEFT", rightCard, "TOPLEFT", 16, -254)
    slashHintFS:SetWidth(308)
    slashHintFS:SetJustifyH("LEFT")
    if slashHintFS.SetSpacing then slashHintFS:SetSpacing(3) end

    local btnTestAlert = CreateWardrobeButton(rightCard, 152, 26, "", false)
    btnTestAlert:SetPoint("BOTTOMLEFT", rightCard, "BOTTOMLEFT", 14, 14)
    btnTestAlert:SetScript("OnClick", function()
        local testBeast = (addon.BeastByNpcID and addon.BeastByNpcID[255847]) or (addon.Beasts and addon.Beasts[1])
        if testBeast and addon.TriggerQuestBeastAlert then
            addon:TriggerQuestBeastAlert(testBeast, addon:GetBeastName(testBeast), true)
        end
    end)

    local btnRescanStables = CreateWardrobeButton(rightCard, 152, 26, "", true)
    btnRescanStables:SetPoint("BOTTOMRIGHT", rightCard, "BOTTOMRIGHT", -14, 14)
    btnRescanStables:SetScript("OnClick", function()
        addon:ScanHunterStables("MANUAL")
        print(addon:IsEnglish()
            and "|cff00ff96[BeastCollector]|r Stables and active pet scanned."
            or "|cff00ff96[BeastCollector]|r Стойла и активный питомец просканированы.")
    end)

    ui.settingsRefs = {
        leftTitle = leftTitle,
        rightTitle = rightTitle,
        cbShowArrow = cbShowArrow,
        cbArrowTitle = cbArrowTitle,
        cbArrowETA = cbArrowETA,
        cbArrowLock = cbArrowLock,
        scaleLabel = scaleLabel,
        scaleBtns = scaleBtns,
        tomtomHeader = tomtomHeader,
        tomtomStatus = tomtomStatus,
        tomtomBtns = tomtomBtns,
        btnPreviewArrow = btnPreviewArrow,
        btnResetArrow = btnResetArrow,
        cbUnitTT = cbUnitTT,
        cbQuestBanner = cbQuestBanner,
        cbQuestSound = cbQuestSound,
        cbMinimap = cbMinimap,
        btnCycleIcon = btnCycleIcon,
        langHeader = langHeader,
        langChoiceBtns = langChoiceBtns,
        slashHintFS = slashHintFS,
        btnTestAlert = btnTestAlert,
        btnRescanStables = btnRescanStables,
    }

    self:InitLDB()
    self:HookCollectionsJournal()
    self:RegisterBlizzardOptions()
    self:ApplyLocaleToStaticUI()
end

-- Мгновенное переключение всех статичных надписей, вкладок и выпадашек между RU и EN без /reload
function addon:ApplyLocaleToStaticUI()
    if ui.langBtn then
        ui.langBtn:SetText(self:L("LANG_BTN_LABEL"))
    end
    if ui.settingsBtn then
        ui.settingsBtn:SetText("|TInterface\\Buttons\\UI-OptionsButton:13:13:0:0|t " .. self:L("SETTINGS_BTN_LABEL"))
    end
    if self.RefreshSettingsPanel then
        self:RefreshSettingsPanel()
    end
    if ui.tabAllModels then
        ui.tabAllModels:SetText(self:L("TAB_ALL_MODELS"))
    end
    if ui.tabMissing then
        ui.tabMissing:SetText(self:L("TAB_UNCOLLECTED"))
    end
    if ui.tabTomes then
        ui.tabTomes:SetText(ICON_BOOK .. self:L("TAB_TOMES_FMT", #(self.TamingTomesOrder or {})))
    end
    if ui.searchPlaceholder then
        ui.searchPlaceholder:SetText(self:L("SEARCH_PLACEHOLDER"))
    end
    if ui.rotateHint then
        ui.rotateHint:SetText(self:L("DOCK_ROTATE_HINT"))
    end
    if ui.btnShowMap then
        ui.btnShowMap:SetText(self:L("BTN_SHOW_MAP"))
    end
    if ui.journalBtn then
        ui.journalBtn:SetText(ICON_PAW .. (self:IsEnglish() and " Hunter Pets" or " Звери охотника"))
    end
    if ui.roleMenuItems then
        for _, item in ipairs(ui.roleMenuItems) do
            if item.rf then
                item:SetText(GetRoleFilterLabelWithCount(item.rf))
            end
        end
    end
    if ui.specGroups then
        for _, sg in pairs(ui.specGroups) do
            if sg.famsInSpec then
                table.sort(sg.famsInSpec, function(a, b)
                    return GetShortFamilyName(a) < GetShortFamilyName(b)
                end)
            end
            for idx, mBtn in ipairs(sg.menuBtns or {}) do
                if mBtn.familyID == "ALL" then
                    mBtn:SetText(string.format("|T%s:14:14:0:0|t " .. self:L("SPEC_MENU_ALL_FMT", self:GetSpecName(sg.specDef), #(sg.famsInSpec or {})), tostring(sg.specDef.icon)))
                elseif sg.famsInSpec and sg.famsInSpec[idx - 1] then
                    local fd = sg.famsInSpec[idx - 1]
                    mBtn.famDef = fd
                    mBtn.familyID = fd.id
                    mBtn:SetText(GetFamilyDropdownText(fd))
                end
            end
        end
    end
end

-- ============================================================================
-- ОБНОВЛЕНИЕ КРУЖКОВ КЛАССОВ ПИТОМЦЕВ (СВИРЕПОСТЬ / ХИТРОСТЬ / УПОРСТВО) И ИХ ВЫПАДАШЕК
-- ============================================================================
function addon:RefreshFamilyStrip()
    local allActive = (ui.selectedSpec == "ALL" and ui.selectedFamily == "ALL")
    if ui.allSpecCircle then
        if allActive then
            ui.allSpecCircle.ring:SetVertexColor(1.0, 0.85, 0.15, 1.0)
            ui.allSpecCircle.glow:Show()
            ui.allSpecCircle:SetAlpha(1.0)
        else
            ui.allSpecCircle.ring:SetVertexColor(0.65, 0.65, 0.68, 0.90)
            ui.allSpecCircle.glow:Hide()
            ui.allSpecCircle:SetAlpha(0.84)
        end
    end

    local activeFamDef = (ui.selectedFamily ~= "ALL") and self.FamilyByID[ui.selectedFamily] or nil
    if activeFamDef and activeFamDef.spec then
        ui.selectedSpec = activeFamDef.spec
    end

    for _, specID in ipairs(SPEC_ORDER) do
        local sg = ui.specGroups and ui.specGroups[specID]
        if sg then
            local isThisSpec = (ui.selectedSpec == specID)
            local specTitle = self:GetSpecName(sg.specDef)
            if isThisSpec then
                sg.circleBtn.ring:SetVertexColor(1.0, 0.85, 0.15, 1.0)
                sg.circleBtn.glow:Show()
                sg.circleBtn:SetAlpha(1.0)
                sg.dropBtn:SetActiveTab(true)
                if activeFamDef and activeFamDef.spec == specID then
                    local icStr = activeFamDef.icon and ("|T" .. tostring(activeFamDef.icon) .. ":13:13:0:0:64:64:5:59:5:59|t ") or ""
                    sg.dropBtn:SetText(icStr .. GetShortFamilyName(activeFamDef) .. " [v]")
                else
                    sg.dropBtn:SetText(specTitle .. (self:IsEnglish() and ": All [v]" or ": Все [v]"))
                end
            else
                sg.circleBtn.ring:SetVertexColor(0.65, 0.65, 0.68, 0.90)
                sg.circleBtn.glow:Hide()
                sg.circleBtn:SetAlpha(0.86)
                sg.dropBtn:SetActiveTab(false)
                sg.dropBtn:SetText(specTitle .. " [v]")
            end

            for _, mBtn in ipairs(sg.menuBtns or {}) do
                if mBtn.familyID == "ALL" then
                    mBtn:SetActiveTab(isThisSpec and ui.selectedFamily == "ALL")
                else
                    mBtn:SetActiveTab(ui.selectedFamily == mBtn.familyID)
                end
            end
        end
    end

    if ui.roleMenuDividerLabel then
        ui.roleMenuDividerLabel:SetText(self:IsEnglish()
            and "|cffffd100Condition Filters (Multi-Select Checkboxes):|r"
            or "|cffffd100Фильтры условий (можно выбрать несколько):|r")
    end
    if ui.roleMenuItems then
        for _, item in ipairs(ui.roleMenuItems) do
            if item.rf then
                item:SetText(GetRoleFilterLabelWithCount(item.rf))
                if item.rf.isCheck then
                    item:SetActiveTab(ui.selectedCheckFilters and ui.selectedCheckFilters[item.roleID] == true)
                elseif item.roleID == "ALL" then
                    item:SetActiveTab(ui.selectedRole == "ALL" and not HasAnyCheckFilter())
                else
                    item:SetActiveTab(item.roleID == ui.selectedRole)
                end
            end
        end
    end
end

-- ============================================================================
-- ОБНОВЛЕНИЕ РАМКИ КАРТОЧКИ И ФИЛЬТРАЦИЯ СЕТКИ
-- ============================================================================
function addon:UpdateCardBorder(card)
    if not card then return end
    if card.tome then
        local isSelected = (ui.selectedTome and ui.selectedTome.id == card.tome.id)
        local isLearned = self:IsTomeLearned(card.tome.id)
        if isSelected then
            card:SetBackdropColor(0.16, 0.13, 0.05, 0.98)
            card:SetBackdropBorderColor(1.0, 0.84, 0.15, 1.0)
        elseif isLearned then
            card:SetBackdropColor(0.05, 0.10, 0.06, 0.96)
            card:SetBackdropBorderColor(0.18, 0.65, 0.30, 0.95)
        else
            card:SetBackdropColor(0.06, 0.05, 0.04, 0.96)
            card:SetBackdropBorderColor(0.45, 0.35, 0.18, 1.0)
        end
        return
    end

    if not card.beast then return end
    local isSelected = (ui.selectedBeast and ui.selectedBeast.id == card.beast.id)
    local isCollected = self:IsBeastCollected(card.beast)

    if isSelected then
        card:SetBackdropColor(0.16, 0.13, 0.05, 0.98)
        card:SetBackdropBorderColor(1.0, 0.84, 0.15, 1.0)
    elseif isCollected then
        card:SetBackdropColor(0.05, 0.10, 0.06, 0.96)
        card:SetBackdropBorderColor(0.18, 0.65, 0.30, 0.95)
    elseif card.beast.rarity == "SPIRIT" or card.beast.rarity == "SECRET" then
        card:SetBackdropColor(0.05, 0.05, 0.08, 0.96)
        card:SetBackdropBorderColor(0.32, 0.26, 0.48, 0.95)
    else
        card:SetBackdropColor(0.04, 0.04, 0.05, 0.96)
        card:SetBackdropBorderColor(0.24, 0.22, 0.18, 1.0)
    end
end

local function BeastMatchesFilters(beast)
    local fam = addon.FamilyByID[beast.family]
    if not fam then return false end

    if ui.selectedTomeFilter then
        local hasTome = false
        for _, tk in ipairs(beast.tomes or {}) do
            if tk == ui.selectedTomeFilter then
                hasTome = true
                break
            end
        end
        if not hasTome then
            return false
        end
    end

    if ui.selectedFamily ~= "ALL" then
        if beast.family ~= ui.selectedFamily then
            return false
        end
    elseif ui.selectedSpec ~= "ALL" then
        if fam.spec ~= ui.selectedSpec then
            return false
        end
    end

    if ui.onlyUncollected and addon:IsBeastCollected(beast) then
        return false
    end

    if ui.selectedRole ~= "ALL" then
        if not BeastMatchesRoleFilter(beast, fam, ui.selectedRole) then
            return false
        end
    end

    if not BeastMatchesAllCheckFilters(beast, fam, nil) then
        return false
    end

    if ui.searchText ~= "" then
        local s = ui.searchText
        local matchName = (beast.name and string.find(string.lower(beast.name), s, 1, true))
            or (beast.nameEN and string.find(string.lower(beast.nameEN), s, 1, true))
        local matchSub = (beast.subTitle and string.find(string.lower(beast.subTitle), s, 1, true))
            or (beast.subTitleEN and string.find(string.lower(beast.subTitleEN), s, 1, true))
        local matchRuMod = beast.ruModelGroup and string.find(string.lower(beast.ruModelGroup), s, 1, true)
        local matchMod = beast.modelGroup and string.find(string.lower(beast.modelGroup), s, 1, true)
        local matchZone = (beast.zone and string.find(string.lower(beast.zone), s, 1, true))
            or (beast.zoneEN and string.find(string.lower(beast.zoneEN), s, 1, true))
        local matchFam = (fam.name and string.find(string.lower(fam.name), s, 1, true))
            or (fam.nameEN and string.find(string.lower(fam.nameEN), s, 1, true))
        local matchSkill = (fam.familySkill and string.find(string.lower(fam.familySkill), s, 1, true))
            or (fam.familySkillEN and string.find(string.lower(fam.familySkillEN), s, 1, true))
        if not (matchName or matchSub or matchRuMod or matchMod or matchZone or matchFam or matchSkill) then
            local matchExtra = false
            if beast.tomes and #beast.tomes > 0 then
                for _, tKey in ipairs(beast.tomes) do
                    local tome = addon.TamingTomes and addon.TamingTomes[tKey]
                    if tome then
                        if (tome.name and string.find(string.lower(tome.name), s, 1, true))
                            or (tome.enName and string.find(string.lower(tome.enName), s, 1, true))
                            or (tome.categoryName and string.find(string.lower(tome.categoryName), s, 1, true))
                            or (tome.categoryNameEN and string.find(string.lower(tome.categoryNameEN), s, 1, true))
                            or (tome.searchKeywords and string.find(string.lower(tome.searchKeywords), s, 1, true))
                            or (tome.source and string.find(string.lower(tome.source), s, 1, true))
                            or (tome.sourceEN and string.find(string.lower(tome.sourceEN), s, 1, true))
                        then
                            matchExtra = true
                            break
                        end
                    end
                end
            end
            if not matchExtra and beast.npcs then
                for _, n in ipairs(beast.npcs) do
                    if (n.name and string.find(string.lower(n.name), s, 1, true))
                        or (n.nameEN and string.find(string.lower(n.nameEN), s, 1, true))
                    then
                        matchExtra = true
                        break
                    end
                end
            end
            if not matchExtra then return false end
        end
    end

    return true
end

function addon:RefreshSideDock()
    if not ui.sideDock or not ui.sideDock:IsShown() then return end

    local isEN = self:IsEnglish()

    -- Режим вкладки «Фолианты (11)» — подробный гайд и маршрут в стиле MountCollector!
    if ui.viewMode == "TOMES" then
        if ui.dockTitle then
            ui.dockTitle:SetText(ICON_BOOK .. self:L("DOCK_TITLE_TOME"))
        end
        local tome = ui.selectedTome
        if not tome then
            ui.dockBeastName:SetText(isEN and "Select a tome in the grid" or "Выбери фолиант в сетке")
            ui.dockSubTitle:SetText("")
            ui.detailsFS:SetText("")
            return
        end

        ApplyBeastToModel(ui.bigModel, tome, 0.45)

        local tName = self:GetTomeName(tome)
        local tCat = self:GetTomeCategoryName(tome)
        ui.dockBeastName:SetText(tName)
        if isEN then
            ui.dockSubTitle:SetText(tCat)
        else
            ui.dockSubTitle:SetText((tome.enName and (tome.enName .. " • ") or "") .. tCat)
        end

        local learned = self:IsTomeLearned(tome.id)
        if learned then
            ui.dockStatusBadge:SetText(ICON_READY .. self:L("DOCK_STATUS_LEARNED"))
            ui.btnToggleCol:SetText(self:L("BTN_UNMARK"))
        else
            ui.dockStatusBadge:SetText(ICON_STAR .. self:L("DOCK_STATUS_UNLEARNED"))
            ui.btnToggleCol:SetText(ICON_READY .. self:L("BTN_MARK_LEARNED"))
        end

        if tome.accountWide then
            ui.dockRarityBadge:SetText(self:L("DOCK_SCOPE_ACCOUNT"))
            ui.dockRarityBadge:SetTextColor(0.2, 0.85, 1.0)
        else
            ui.dockRarityBadge:SetText(self:L("DOCK_SCOPE_CHAR"))
            ui.dockRarityBadge:SetTextColor(1.0, 0.72, 0.2)
        end

        ui.btnNavigate:SetText(ICON_PIN .. self:L("BTN_NAV_TOME"))
        if ui.btnWowhead then
            ui.btnWowhead:SetText(self:L("BTN_BEASTS_COUNT_FMT", tome.beastCount or 0))
        end
        if ui.btnPetopia then
            ui.btnPetopia:SetText("Wowhead")
        end

        local lines = {}
        table.insert(lines, self:L("TOME_UNLOCKS_FMT", ICON_BOOK, tCat ~= "" and tCat or tName))
        table.insert(lines, self:L("TOME_MODELS_COUNT_FMT", tome.beastCount or 0, tome.beastCount or 0))
        if tome.accountWide then
            table.insert(lines, self:L("TOME_SCOPE_ACCT_LINE"))
        else
            table.insert(lines, self:L("TOME_SCOPE_CHAR_LINE"))
        end
        local tAutoRace = self:GetTomeAutoRaceText(tome)
        if tAutoRace then
            table.insert(lines, self:L("TOME_INNATE_RACE_FMT", tAutoRace))
        end
        local tDropRate = self:GetTomeDropRateText(tome)
        if tDropRate then
            table.insert(lines, self:L("TOME_DROP_RATE_FMT", tDropRate))
        end
        local tExpKills = self:GetTomeExpectedKillsText(tome)
        if tExpKills then
            table.insert(lines, self:L("TOME_EXPECTED_KILLS_FMT", tExpKills))
        end
        if tome.isDrop then
            local tries, luckPct = self:GetTomeAttempts(tome.id)
            if luckPct and luckPct > 0 then
                table.insert(lines, self:L("TOME_TRIES_LUCK_FMT", tries, luckPct))
            else
                table.insert(lines, self:L("TOME_TRIES_SIMPLE_FMT", tries))
            end
        end

        local tHowTo = self:GetTomeHowTo(tome)
        if tHowTo then
            table.insert(lines, " ")
            table.insert(lines, ICON_STAR .. self:L("TOME_HOW_TO_HEADER"))
            table.insert(lines, "|cffffffff" .. tHowTo .. "|r")
        end

        table.insert(lines, " ")
        table.insert(lines, ICON_PIN .. self:L("TOME_LOCATION_HEADER"))
        table.insert(lines, self:L("TOME_ZONE_LINE_FMT", self:GetTomeZone(tome)))
        if tome.coords and #tome.coords > 0 then
            for i, c in ipairs(tome.coords) do
                local cNote = self:GetCoordNote(c)
                local notePart = cNote and (" — " .. cNote) or ""
                table.insert(lines, self:L("TOME_POINT_LINE_FMT", i, c.x, c.y, notePart))
            end
        end

        local fullText = table.concat(lines, "\n")
        ui.detailsFS:SetText(fullText)

        local textH = ui.detailsFS:GetStringHeight() or 220
        ui.infoContent:SetHeight(math.max(180, textH + 16))
        return
    end

    if ui.dockTitle then
        ui.dockTitle:SetText(ICON_PAW .. self:L("DOCK_TITLE_BEAST"))
    end
    ui.btnNavigate:SetText(ICON_PIN .. self:L("BTN_NAV_BEAST"))
    if ui.btnWowhead then
        ui.btnWowhead:SetText("Wowhead")
    end
    if ui.btnPetopia then
        ui.btnPetopia:SetText("Petopia")
    end

    local beast = ui.selectedBeast
    if not beast then
        ui.dockBeastName:SetText(self:L("DOCK_SELECT_BEAST"))
        ui.dockSubTitle:SetText("")
        ui.detailsFS:SetText("")
        return
    end

    local fam = self.FamilyByID[beast.family]
    local spec = fam and self.PetSpecs[fam.spec]
    local isCollected, colSource = self:IsBeastCollected(beast)

    ApplyBeastToModel(ui.bigModel, beast, 0.45)

    ui.dockBeastName:SetText(self:GetBeastName(beast))
    local subTxt = self:GetBeastSubTitle(beast)
    ui.dockSubTitle:SetText(subTxt ~= "" and subTxt or (fam and self:GetFamilyName(fam) or ""))

    if isCollected then
        ui.dockStatusBadge:SetText(ICON_READY .. " |cff00ff96" .. (colSource or (isEN and "Collected" or "В коллекции")) .. "|r")
        ui.btnToggleCol:SetText(self:L("BTN_UNMARK"))
    else
        ui.dockStatusBadge:SetText(ICON_STAR .. self:L("DOCK_STATUS_UNTAMED"))
        ui.btnToggleCol:SetText(ICON_READY .. self:L("BTN_MARK_COLLECTED"))
    end

    local rBadge = RARITY_BADGES[beast.rarity or "COMMON"] or RARITY_BADGES.COMMON
    ui.dockRarityBadge:SetText((isEN and rBadge.textEN) or rBadge.text)
    ui.dockRarityBadge:SetTextColor(unpack(rBadge.color))

    local lines = {}

    if fam and spec then
        local exoticStr = fam.exotic and self:L("TAG_EXOTIC_FULL") or self:L("TAG_ALL_SPECS_FULL")
        table.insert(lines, self:L("BEAST_FAMILY_LINE_FMT", ICON_PAW, self:GetFamilyName(fam), exoticStr))
        table.insert(lines, self:L("BEAST_SPEC_LINE_FMT", tostring(spec.icon or "Interface\\ICONS\\Ability_Hunter_BeastMastery"), spec.color, self:GetSpecName(spec)))
        table.insert(lines, self:L("BEAST_ACTIVE_LINE_FMT", self:GetSpecActiveName(spec), self:GetSpecActiveDesc(spec)))
        table.insert(lines, self:L("BEAST_PASSIVE_LINE_FMT", self:GetSpecPassiveName(spec), self:GetSpecPassiveDesc(spec)))
        table.insert(lines, self:L("BEAST_SKILL_LINE_FMT", self:GetFamilySkill(fam)))
        local exclDossierLine = self:GetBeastExclusivityLine(beast, true)
        if exclDossierLine then
            table.insert(lines, exclDossierLine)
        end
        if beast.questOnly then
            table.insert(lines, self:L("BEAST_QUEST_ONLY_LINE"))
        end
        local fDesc = self:GetFamilyDesc(fam)
        if fDesc then
            table.insert(lines, "|cffaaaaaa" .. fDesc .. "|r")
        end
    end

    local requiredTomes = beast.tomes or {}
    if #requiredTomes > 0 then
        for _, tKey in ipairs(requiredTomes) do
            local learned, tome = self:IsTomeLearned(tKey)
            if tome then
                local tName = self:GetTomeName(tome)
                local tCat = self:GetTomeCategoryName(tome)
                local tDrop = self:GetTomeDropRateText(tome)
                local tSrc = self:GetTomeSource(tome)
                table.insert(lines, " ")
                if tCat ~= "" then
                    table.insert(lines, self:L("BEAST_SPECIAL_GROUP_FMT", ICON_BOOK, tCat))
                end
                if learned then
                    table.insert(lines, self:L("BEAST_TOME_LEARNED_FMT", tName))
                else
                    table.insert(lines, self:L(tome.questID and "BEAST_TOME_REQ_RED_FMT" or "BEAST_TOME_REQ_YEL_FMT", tName))
                    if tDrop then
                        table.insert(lines, self:L("TOME_DROP_RATE_FMT", tDrop))
                    end
                    if tome.isDrop then
                        local tries, luckPct = self:GetTomeAttempts(tome.id)
                        if luckPct and luckPct > 0 then
                            table.insert(lines, self:L("TOME_TRIES_LUCK_FMT", tries, luckPct))
                        else
                            table.insert(lines, self:L("TOME_TRIES_SIMPLE_FMT", tries))
                        end
                    end
                    if tSrc then
                        table.insert(lines, self:L("BEAST_WHERE_GET_FMT", tSrc))
                    end
                end
            end
        end
    end

    table.insert(lines, " ")
    table.insert(lines, ICON_PIN .. self:L("BEAST_WHERE_HEADER"))
    table.insert(lines, self:L("BEAST_MAIN_ZONE_FMT", self:GetBeastZone(beast)))
    local bRespawn = self:GetBeastRespawn(beast)
    if bRespawn then
        table.insert(lines, self:L("BEAST_RESPAWN_FMT", bRespawn))
    end
    if beast.coords and #beast.coords > 0 then
        for i, c in ipairs(beast.coords) do
            local cNote = self:GetCoordNote(c)
            local notePart = cNote and (" — " .. cNote) or ""
            table.insert(lines, self:L("TOME_POINT_LINE_FMT", i, c.x, c.y, notePart))
        end
    end

    if beast.npcs and #beast.npcs > 0 then
        table.insert(lines, " ")
        table.insert(lines, ICON_PAW .. " " .. self:L("BEAST_NPCS_HEADER_FMT", #beast.npcs))
        for _, n in ipairs(beast.npcs) do
            local nName = (isEN and n.nameEN) or n.name or ("NPC #" .. tostring(n.id))
            local nTag = (isEN and n.tagEN) or n.tag
            local nZone = (isEN and n.zoneEN) or n.zone or ""
            local tagStr = (nTag and nTag ~= "") and (" |cffffaa00[" .. nTag .. "]|r") or ""
            local lvlStr = (n.level and n.level ~= "") and (" |cff888888(" .. (isEN and "lvl " or "ур. ") .. n.level .. ")|r") or ""
            table.insert(lines, string.format("   • |cffffffff%s|r%s%s — |cff00ccff%s|r", nName, tagStr, lvlStr, nZone))
        end
    end

    local bHowTo = self:GetBeastHowTo(beast)
    if bHowTo then
        table.insert(lines, " ")
        table.insert(lines, ICON_STAR .. self:L("BEAST_HOW_TO_HEADER"))
        table.insert(lines, "|cffffffff" .. bHowTo .. "|r")
    end

    local fullText = table.concat(lines, "\n")
    ui.detailsFS:SetText(fullText)

    local textH = ui.detailsFS:GetStringHeight() or 220
    ui.infoContent:SetHeight(math.max(180, textH + 16))
end

function addon:RefreshSettingsPanel()
    local r = ui.settingsRefs
    if not r or not self.db or not self.db.settings then return end
    local s = self.db.settings
    local en = self:IsEnglish()

    r.leftTitle:SetText(en and "3D Navigator Arrow [BC] & TomTom" or "3D-стрелка навигатора [BC] и TomTom")
    r.rightTitle:SetText(en and "Tooltips, Quest Radar & Interface" or "Тултипы, Квестовый радар и Интерфейс")

    local function fmtCB(cb, ruText, enText)
        local on = cb.getter()
        cb:SetText((on and ICON_CB_ON or ICON_CB_OFF) .. (en and enText or ruText))
        cb:SetActiveTab(on)
    end

    fmtCB(r.cbShowArrow,   "Показывать 3D-стрелку навигатора [BC]",       "Show [BC] 3D Navigator Arrow")
    fmtCB(r.cbArrowTitle,  "Плашка цели [BC • Имя] над стрелкой",          "Show [BC • Target] Header Pill")
    fmtCB(r.cbArrowETA,    "Показывать расчётное время подлёта (~ETA)",   "Show Flight / Travel ETA (~sec)")
    fmtCB(r.cbArrowLock,   "Закрепить позицию стрелки (замок от сдвига)", "Lock Arrow Position on Screen")

    local curScale = tonumber(s.arrowScale) or 1.0
    local scalePct = math.floor(curScale * 100 + 0.5)
    r.scaleLabel:SetText(string.format(en and "Arrow Scale: |cff00ff96%d%%|r |cff888888(or Ctrl + Wheel on arrow)|r" or "Масштаб стрелки: |cff00ff96%d%%|r |cff888888(или Ctrl + Колёсико)|r", scalePct))
    for _, b in ipairs(r.scaleBtns) do
        b:SetActiveTab(math.abs(curScale - b.scaleVal) < 0.02)
    end

    r.tomtomHeader:SetText(en and "TomTom Coexistence Mode (Zero Conflict):" or "Режим совместимости с TomTom (без конфликтов):")
    local ttLoaded = (_G.TomTom and _G.TomTom.AddWaypoint) and true or false
    if ttLoaded then
        r.tomtomStatus:SetText(en and "TomTom status: |cff00ff96Detected|r — choose how arrows behave" or "Статус TomTom: |cff00ff96Обнаружен|r — выбери режим работы стрелок")
    else
        r.tomtomStatus:SetText(en and "TomTom status: |cffaaaaaaNot installed (using built-in [BC] 3D Arrow)|r" or "Статус TomTom: |cffaaaaaaНе установлен (работает автономная 3D-стрелка [BC])|r")
    end

    local curMode = s.tomtomMode or "AUTO"
    for _, b in ipairs(r.tomtomBtns) do
        local isSel = (curMode == b.modeDef.id)
        local mark = isSel and "|cff00ff96[•]|r " or "|cff666666[ ]|r "
        b:SetText(mark .. (en and b.modeDef.en or b.modeDef.ru))
        b:SetActiveTab(isSel)
    end

    r.btnPreviewArrow:SetText(en and "Preview 3D Arrow" or "Показать 3D-стрелку")
    r.btnResetArrow:SetText(en and "Reset Position" or "Сбросить позицию")

    fmtCB(r.cbUnitTT,      "Тултипы зверей и фолиантов в мире",           "Open-World Beast & Tome Tooltips")
    fmtCB(r.cbQuestBanner, "Баннер-радар квестовых эксклюзивов",          "Quest-Exclusive Beast Alert Banner")
    fmtCB(r.cbQuestSound,  "Звуковой сигнал квестового радара",           "Quest-Exclusive Alert Sound")
    fmtCB(r.cbMinimap,     "Показывать круглую кнопку у миникарты",       "Show Round Minimap Button")

    local curIconIdx = (self.db.minimap and self.db.minimap.iconIdx) or 1
    local icInfo = MINIMAP_ICONS[curIconIdx] or MINIMAP_ICONS[1]
    r.btnCycleIcon:SetText(string.format("|T%s:14:14:0:0|t %s: |cffffd100%s|r", icInfo.icon, en and "Minimap Icon" or "Иконка миникарты", en and icInfo.nameEN or icInfo.name))

    r.langHeader:SetText(en and "Interface & Database Language:" or "Язык интерфейса и базы зверей:")
    local curLang = s.language or "AUTO"
    for _, b in ipairs(r.langChoiceBtns) do
        b:SetText(en and b.lc.en or b.lc.ru)
        b:SetActiveTab(curLang == b.langID)
    end

    r.slashHintFS:SetText(en
        and "|cffffd100Quick Commands:|r\n• |cff00ff96/bc|r — Open Wardrobe   • |cff00ff96/bc settings|r — Settings\n• |cff00ff96/bc arrow|r — Toggle / Preview 3D Arrow\n• |cff00ff96Shift + LMB on Arrow|r — Cycle spawn points"
        or "|cffffd100Быстрые команды:|r\n• |cff00ff96/bc|r — Гардероб зверей   • |cff00ff96/bc settings|r — Настройки\n• |cff00ff96/bc arrow|r — Тест / переключение 3D-стрелки\n• |cff00ff96Shift + ЛКМ по стрелке|r — След. точка спавна")

    r.btnTestAlert:SetText(en and "Test Quest Banner" or "Тест баннера квеста")
    r.btnRescanStables:SetText(en and "Rescan Stables" or "Сканировать стойла")
end

function addon:RegisterBlizzardOptions()
    if self.blizzOptionsRegistered or not _G.Settings or not _G.Settings.RegisterCanvasLayoutCategory then return end
    self.blizzOptionsRegistered = true

    local panel = CreateFrame("Frame", "BeastCollectorBlizzOptionsPanel", UIParent)
    panel.name = "BeastCollector"

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("|cff00ff96Beast|r|cffffaa00Collector|r |cff888888v1.1.1|r")

    local desc = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
    desc:SetWidth(560)
    desc:SetJustifyH("LEFT")
    desc:SetText("3D Hunter Pet Model Wardrobe (61 Families, 2,635 Looks, 11 Taming Tomes, Quest-Exclusive Radar & Customizable [BC] 3D Navigator Arrow).")

    local openSettingsBtn = CreateWardrobeButton(panel, 260, 30, "|TInterface\\Buttons\\UI-OptionsButton:14:14:0:0|t Открыть настройки BeastCollector", true)
    openSettingsBtn:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -18)
    openSettingsBtn:SetScript("OnClick", function()
        if _G.HideUIPanel and _G.SettingsPanel and _G.SettingsPanel:IsShown() then
            pcall(HideUIPanel, _G.SettingsPanel)
        end
        addon:OpenSettingsInUI()
    end)

    local previewArrowBtn = CreateWardrobeButton(panel, 220, 30, "Показать / Сбросить 3D-стрелку [BC]", false)
    previewArrowBtn:SetPoint("LEFT", openSettingsBtn, "RIGHT", 10, 0)
    previewArrowBtn:SetScript("OnClick", function()
        if addon.ResetArrowPosition then
            addon:ResetArrowPosition(true)
        end
    end)

    local ok, category = pcall(Settings.RegisterCanvasLayoutCategory, panel, "BeastCollector")
    if ok and category and Settings.RegisterAddOnCategory then
        pcall(Settings.RegisterAddOnCategory, category)
        self.blizzSettingsCategory = category
    end
end

function addon:OpenSettingsInUI()
    if not ui.mainFrame then
        self:InitUI()
    end
    ui.viewMode = "SETTINGS"
    ui.mainFrame:Show()
    self:RefreshUI()
end

function addon:RefreshUI()
    if not ui.mainFrame or not ui.mainFrame:IsShown() then return end

    local isEN = self:IsEnglish()
    local isSettingsMode = (ui.viewMode == "SETTINGS")
    local isTomesMode = (ui.viewMode == "TOMES")
    ui.tabAllModels:SetActiveTab(not isSettingsMode and not isTomesMode and not ui.onlyUncollected)
    ui.tabMissing:SetActiveTab(not isSettingsMode and not isTomesMode and ui.onlyUncollected)
    if ui.tabTomes then
        ui.tabTomes:SetActiveTab(isTomesMode)
    end
    if ui.settingsBtn then
        ui.settingsBtn:SetActiveTab(isSettingsMode)
        ui.settingsBtn:SetText("|TInterface\\Buttons\\UI-OptionsButton:13:13:0:0|t " .. self:L("SETTINGS_BTN_LABEL"))
    end
    if ui.langBtn then
        ui.langBtn:SetText(self:L("LANG_BTN_LABEL"))
    end

    if isSettingsMode then
        ui.winTitle:SetText("|cffffd100" .. self:L("TITLE_SETTINGS_TAB") .. "|r")
        ui.portraitIcon:SetTexture("Interface\\ICONS\\Ability_Hunter_BeastTaming")
        local colAll, totAll = self:GetCollectionProgress("ALL", "ALL")
        ui.progBar:SetMinMaxValues(0, math.max(1, totAll))
        ui.progBar:SetValue(colAll)
        ui.progText:SetText(string.format("%d / %d", colAll, totAll))

        if ui.filterBar then ui.filterBar:Hide() end
        if ui.gridContainer then ui.gridContainer:Hide() end
        if ui.pageBar then ui.pageBar:Hide() end
        if ui.sideDock then ui.sideDock:Hide() end
        if ui.settingsPanel then
            ui.settingsPanel:Show()
            self:RefreshSettingsPanel()
        end
        return
    else
        if ui.settingsPanel then ui.settingsPanel:Hide() end
        if ui.filterBar then ui.filterBar:Show() end
        if ui.gridContainer then ui.gridContainer:Show() end
        if ui.pageBar then ui.pageBar:Show() end
    end

    self:RefreshFamilyStrip()

    local activeRoleLabel, hasActiveFilters = GetActiveFilterDropdownSummary()
    ui.roleDropdownBtn:SetText(activeRoleLabel)
    ui.roleDropdownBtn:SetActiveTab(not isTomesMode and hasActiveFilters)

    -- Режим вкладки «Фолианты (11)»
    if isTomesMode then
        ui.winTitle:SetText("|cffffd100" .. self:L("TITLE_TOMES_TAB") .. "|r")
        ui.portraitIcon:SetTexture("Interface\\ICONS\\INV_Misc_Book_09")

        local learnedTomes, totalTomes = self:GetTomeProgress()
        ui.progBar:SetMinMaxValues(0, math.max(1, totalTomes))
        ui.progBar:SetValue(learnedTomes)
        ui.progText:SetText(self:L("PROGRESS_TOMES_FMT", learnedTomes, totalTomes))

        wipe(ui.filteredTomes)
        local s = ui.searchText or ""
        for _, tKey in ipairs(self.TamingTomesOrder or {}) do
            local tome = self.TamingTomes and self.TamingTomes[tKey]
            if tome then
                local match = true
                if s ~= "" then
                    match = (tome.name and string.find(string.lower(tome.name), s, 1, true))
                        or (tome.enName and string.find(string.lower(tome.enName), s, 1, true))
                        or (tome.categoryName and string.find(string.lower(tome.categoryName), s, 1, true))
                        or (tome.categoryNameEN and string.find(string.lower(tome.categoryNameEN), s, 1, true))
                        or (tome.searchKeywords and string.find(string.lower(tome.searchKeywords), s, 1, true))
                        or (tome.source and string.find(string.lower(tome.source), s, 1, true))
                        or (tome.sourceEN and string.find(string.lower(tome.sourceEN), s, 1, true))
                end
                if match then
                    table.insert(ui.filteredTomes, tome)
                end
            end
        end

        ui.totalPages = 1
        ui.currentPage = 1
        ui.pageText:SetText(self:L("PAGE_FMT", 1, 1))
        ui.prevBtn:SetAlpha(0.4)
        ui.nextBtn:SetAlpha(0.4)

        if not ui.selectedTome and ui.filteredTomes[1] then
            ui.selectedTome = ui.filteredTomes[1]
        end

        for i = 1, PAGE_SIZE do
            local card = ui.gridCards[i]
            local tome = ui.filteredTomes[i]
            if tome then
                card.tome = tome
                card.beast = nil
                card.nameFS:SetText(self:GetTomeShortTitle(tome))

                card.roleBadge:SetText(tome.accountWide
                    and self:L("BADGE_ACCT_FMT", tome.beastCount or 0)
                    or self:L("BADGE_CHAR_FMT", tome.beastCount or 0))

                if self:IsTomeLearned(tome.id) then
                    card.checkBadge:Show()
                else
                    card.checkBadge:Hide()
                end

                self:UpdateCardBorder(card)
                card:Show()
                ApplyBeastToModel(card.model, tome, 0.42)
            else
                card.tome = nil
                card.beast = nil
                card:Hide()
            end
        end

        self:RefreshSideDock()
        return
    end

    local activeFamDef = (ui.selectedFamily ~= "ALL") and self.FamilyByID[ui.selectedFamily] or nil
    local activeSpecDef = (ui.selectedSpec ~= "ALL") and self.PetSpecs[ui.selectedSpec] or nil
    local activeTomeDef = ui.selectedTomeFilter and self.TamingTomes and self.TamingTomes[ui.selectedTomeFilter] or nil
    if activeTomeDef then
        ui.winTitle:SetText("|cffffd100" .. self:L("TITLE_PREFIX") .. self:GetTomeName(activeTomeDef) .. "|r")
        ui.portraitIcon:SetTexture("Interface\\ICONS\\INV_Misc_Book_09")
    elseif activeFamDef then
        ui.winTitle:SetText("|cffffd100" .. self:L("TITLE_PREFIX") .. self:GetFamilyName(activeFamDef) .. "|r")
        ui.portraitIcon:SetTexture(activeFamDef.icon or "Interface\\ICONS\\Ability_Hunter_BeastMastery")
    elseif activeSpecDef then
        ui.winTitle:SetText("|cffffd100" .. self:L("TITLE_PREFIX") .. activeSpecDef.color .. self:GetSpecName(activeSpecDef) .. "|r |cffffd100(" .. (isEN and "All Families" or "Все семейства") .. ")|r")
        ui.portraitIcon:SetTexture(activeSpecDef.icon or "Interface\\ICONS\\Ability_Hunter_BeastMastery")
    else
        ui.winTitle:SetText("|cffffd100" .. self:L("TITLE_ALL_FAMILIES") .. "|r")
        ui.portraitIcon:SetTexture("Interface\\ICONS\\Ability_Hunter_BeastMastery")
    end

    local colCount, totCount = self:GetCollectionProgress(ui.selectedFamily, ui.selectedSpec)
    ui.progBar:SetMinMaxValues(0, math.max(1, totCount))
    ui.progBar:SetValue(colCount)
    ui.progText:SetText(string.format("%d / %d", colCount, totCount))

    wipe(ui.filteredBeasts)
    for _, beast in ipairs(self.Beasts or {}) do
        if BeastMatchesFilters(beast) then
            table.insert(ui.filteredBeasts, beast)
        end
    end

    -- Если при вводе поискового запроса в выбранном семействе/спеке ничего не нашлось — ищем сразу по всем 61 семейству!
    if #ui.filteredBeasts == 0 and ui.searchText ~= "" and (ui.selectedFamily ~= "ALL" or ui.selectedSpec ~= "ALL" or ui.selectedRole ~= "ALL" or HasAnyCheckFilter() or ui.selectedTomeFilter ~= nil) then
        ui.selectedFamily = "ALL"
        ui.selectedSpec = "ALL"
        ui.selectedRole = "ALL"
        wipe(ui.selectedCheckFilters)
        ui.selectedTomeFilter = nil
        local sumLabel = GetActiveFilterDropdownSummary()
        ui.roleDropdownBtn:SetText(sumLabel)
        ui.roleDropdownBtn:SetActiveTab(false)
        ui.winTitle:SetText("|cffffd100" .. self:L("TITLE_ALL_FAMILIES") .. "|r")
        ui.portraitIcon:SetTexture("Interface\\ICONS\\Ability_Hunter_BeastMastery")
        self:RefreshFamilyStrip()
        for _, beast in ipairs(self.Beasts or {}) do
            if BeastMatchesFilters(beast) then
                table.insert(ui.filteredBeasts, beast)
            end
        end
    end

    -- Если выбрано конкретное семейство/спек, с которым несовместим старый фильтр боевой абилки (без чекбоксов) — мягко сбрасываем абилку
    if #ui.filteredBeasts == 0 and ui.selectedRole ~= "ALL" and not HasAnyCheckFilter() and ui.searchText == "" and not ui.onlyUncollected then
        ui.selectedRole = "ALL"
        local sumLabel, hasAct = GetActiveFilterDropdownSummary()
        ui.roleDropdownBtn:SetText(sumLabel)
        ui.roleDropdownBtn:SetActiveTab(hasAct)
        self:RefreshFamilyStrip()
        for _, beast in ipairs(self.Beasts or {}) do
            if BeastMatchesFilters(beast) then
                table.insert(ui.filteredBeasts, beast)
            end
        end
    end

    ui.totalPages = math.max(1, math.ceil(#ui.filteredBeasts / PAGE_SIZE))
    if ui.currentPage > ui.totalPages then
        ui.currentPage = ui.totalPages
    end

    ui.pageText:SetText(self:L("PAGE_FMT", ui.currentPage, ui.totalPages))
    ui.prevBtn:SetAlpha(ui.currentPage > 1 and 1.0 or 0.4)
    ui.nextBtn:SetAlpha(ui.currentPage < ui.totalPages and 1.0 or 0.4)

    if not ui.selectedBeast and ui.filteredBeasts[1] then
        ui.selectedBeast = ui.filteredBeasts[1]
    end

    local startIdx = (ui.currentPage - 1) * PAGE_SIZE
    for i = 1, PAGE_SIZE do
        local card = ui.gridCards[i]
        local beast = ui.filteredBeasts[startIdx + i]
        if beast then
            card.tome = nil
            card.beast = beast
            card.nameFS:SetText(self:GetBeastName(beast))

            local fam = self.FamilyByID[beast.family]
            local badges = {}
            for _, r in ipairs((fam and fam.roles) or {}) do
                if r == "BL" then table.insert(badges, self:L("BADGE_BL"))
                elseif r == "MORTAL" then table.insert(badges, "|cffff9900-50%|r")
                elseif r == "DISPEL" then table.insert(badges, self:L("BADGE_DISPEL"))
                elseif r == "TANK" then table.insert(badges, self:L("BADGE_TANK"))
                end
            end
            if fam and fam.exotic then
                table.insert(badges, 1, self:L("BADGE_EXOTIC_BM"))
            end
            if beast.tomes and #beast.tomes > 0 then
                table.insert(badges, self:L("BADGE_TOME_UNLEARNED"))
            end
            if beast.questOnly then
                table.insert(badges, self:L("BADGE_QUEST"))
            end
            if beast.isUniqueModel then
                table.insert(badges, self:L("BADGE_UNIQUE_MODEL"))
            elseif beast.isUniqueNpc then
                table.insert(badges, self:L("BADGE_UNIQUE_SKIN"))
            end
            card.roleBadge:SetText(table.concat(badges, " "))

            if self:IsBeastCollected(beast) then
                card.checkBadge:Show()
            else
                card.checkBadge:Hide()
            end

            self:UpdateCardBorder(card)
            card:Show()
            ApplyBeastToModel(card.model, beast, 0.42)
        else
            card.tome = nil
            card.beast = nil
            card:Hide()
        end
    end

    -- Предварительно прогреваем кэш следующей страницы (18 моделей), чтобы перелистывание было мгновенным
    local nextStart = ui.currentPage * PAGE_SIZE
    for i = 1, PAGE_SIZE do
        local nextBeast = ui.filteredBeasts[nextStart + i]
        if nextBeast and nextBeast.npcID then
            WarmCreatureCache(nextBeast.npcID)
        end
    end

    self:RefreshSideDock()
end

function addon:OpenBeastInUI(beast)
    if not beast then return end
    if not ui.mainFrame then
        self:InitUI()
    end
    ui.viewMode = "BEASTS"
    ui.selectedFamily = beast.family or "ALL"
    local fam = self.FamilyByID and self.FamilyByID[beast.family]
    ui.selectedSpec = (fam and fam.spec) or "ALL"
    ui.selectedRole = "ALL"
    wipe(ui.selectedCheckFilters)
    ui.selectedTomeFilter = nil
    ui.onlyUncollected = false
    ui.searchText = ""
    if ui.searchBox then
        ui.searchBox:SetText("")
    end
    ui.selectedBeast = beast
    ui.mainFrame:Show()
    if ui.sideDock then
        ui.sideDock:Show()
    end
    self:RefreshUI()
    for idx, b in ipairs(ui.filteredBeasts or {}) do
        if b.id == beast.id then
            local targetPage = math.ceil(idx / PAGE_SIZE)
            if targetPage ~= ui.currentPage then
                ui.currentPage = targetPage
                self:RefreshUI()
            end
            break
        end
    end
end

function addon:ToggleMainWindow()
    if not ui.mainFrame then
        self:InitUI()
    end
    if ui.mainFrame:IsShown() then
        ui.mainFrame:Hide()
    else
        ui.mainFrame:Show()
        if ui.sideDock then
            ui.sideDock:Show()
        end
        self:RefreshUI()
    end
end

-- ============================================================================
-- ИНТЕГРАЦИЯ В СТАНДАРТНОЕ ОКНО «КОЛЛЕКЦИИ» (CollectionsJournal) + МИНИКАРТА
-- ============================================================================
function addon:HookCollectionsJournal()
    if self.collectionsHooked then return end

    local function AttachButtonToJournal()
        if self.collectionsHooked or not _G.CollectionsJournal then return end
        self.collectionsHooked = true

        local btn = CreateWardrobeButton(CollectionsJournal, 144, 22, ICON_PAW .. (addon:IsEnglish() and " Hunter Pets" or " Звери охотника"), true)
        btn:SetPoint("TOPLEFT", CollectionsJournal, "TOPLEFT", 62, -4)
        btn:SetFrameLevel((CollectionsJournal:GetFrameLevel() or 10) + 15)
        btn:SetScript("OnClick", function()
            addon:ToggleMainWindow()
        end)
        ui.journalBtn = btn
    end

    if _G.CollectionsJournal then
        AttachButtonToJournal()
    else
        hooksecurefunc("ToggleCollectionsJournal", function()
            AttachButtonToJournal()
        end)
    end
end

local MINIMAP_ICONS = {
    { icon = "Interface\\ICONS\\Ability_Hunter_BeastTaming",  name = "Приручение зверя",               nameEN = "Tame Beast" },
    { icon = "Interface\\ICONS\\Ability_Hunter_BeastMastery", name = "Повелитель зверей",              nameEN = "Beast Mastery" },
    { icon = "Interface\\ICONS\\Ability_Hunter_BeastCall",    name = "Призыв питомца (Охотничий рог)", nameEN = "Call Pet (Hunter Horn)" },
    { icon = "Interface\\ICONS\\Ability_Tracking",            name = "Выслеживание зверей",            nameEN = "Track Beasts" },
    { icon = "Interface\\ICONS\\INV_Misc_MonsterClaw_04",     name = "Коготь хищника",                 nameEN = "Predator Claw" },
}

local function PositionRoundMinimapButton(btn, angleDeg)
    local mm = _G.Minimap
    if not btn or not mm then return end
    local rad = math.rad(angleDeg or 175)
    local halfW = (mm:GetWidth() or 140) * 0.5 + 6
    local halfH = (mm:GetHeight() or 140) * 0.5 + 6
    local x = math.cos(rad) * halfW
    local y = math.sin(rad) * halfH

    local isSquare = (_G.GetMinimapShape and _G.GetMinimapShape() == "SQUARE") or (_G.ElvUI and _G.ElvUI[1])
    if isSquare then
        local maxW = (mm:GetWidth() or 140) * 0.5 + 2
        local maxH = (mm:GetHeight() or 140) * 0.5 + 2
        x = math.max(-maxW, math.min(maxW, x * 1.28))
        y = math.max(-maxH, math.min(maxH, y * 1.28))
    end

    btn:ClearAllPoints()
    btn:SetPoint("CENTER", mm, "CENTER", x, y)
end

function addon:SetupRoundMinimapButton()
    local mm = _G.Minimap
    if not mm then return end
    if not self.db then self:InitDB() end
    self.db.minimap = self.db.minimap or { hide = false }
    if type(self.db.minimap.angle) ~= "number" then
        self.db.minimap.angle = 175
    end
    if type(self.db.minimap.iconIdx) ~= "number" or not MINIMAP_ICONS[self.db.minimap.iconIdx] or not self.db.minimap.defaultTamingSet then
        self.db.minimap.iconIdx = 1
        self.db.minimap.defaultTamingSet = true
    end

    if not self.roundMinimapBtn then
        -- Анонимное имя фрейма (nil), чтобы HidingBar и BasicMinimap не прятали кнопку и не делали её квадратной
        local btn = CreateFrame("Button", nil, mm)
        btn:SetSize(32, 32)
        btn:SetFrameStrata("MEDIUM")
        if btn.SetFixedFrameStrata then btn:SetFixedFrameStrata(true) end
        btn:SetFrameLevel(22)
        if btn.SetFixedFrameLevel then btn:SetFixedFrameLevel(true) end
        btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        btn:RegisterForDrag("LeftButton")

        -- Круглая тёмная подложка миникарты
        local bg = btn:CreateTexture(nil, "BACKGROUND")
        bg:SetSize(25, 25)
        bg:SetPoint("CENTER", btn, "CENTER", 0, 1)
        bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
        bg:SetVertexColor(0.05, 0.05, 0.06, 0.95)
        btn.bg = bg

        -- Внутриигровая иконка охотника, обрезанная круглой маской портрета
        local icon = btn:CreateTexture(nil, "ARTWORK")
        icon:SetSize(20, 20)
        icon:SetPoint("CENTER", btn, "CENTER", 0, 1)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        if btn.CreateMaskTexture and icon.AddMaskTexture then
            local mask = btn:CreateMaskTexture()
            mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(icon)
            icon:AddMaskTexture(mask)
        end
        btn.icon = icon

        -- Классическое круглое золотистое кольцо миникарты WoW
        local border = btn:CreateTexture(nil, "OVERLAY")
        border:SetSize(54, 54)
        border:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
        border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        border:SetVertexColor(1.0, 0.90, 0.65, 1.0)
        btn.border = border

        -- Круглое свечение при наведении мышки
        btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")

        btn:SetScript("OnMouseDown", function(self)
            self.icon:SetSize(18, 18)
            self.icon:SetPoint("CENTER", self, "CENTER", 1, 0)
        end)
        btn:SetScript("OnMouseUp", function(self)
            self.icon:SetSize(20, 20)
            self.icon:SetPoint("CENTER", self, "CENTER", 0, 1)
        end)

        btn:SetScript("OnDragStart", function(self)
            GameTooltip:Hide()
            self:SetScript("OnUpdate", function(b)
                local mx, my = mm:GetCenter()
                local cx, cy = GetCursorPosition()
                local scale = mm:GetEffectiveScale() or 1
                if mx and my and cx and cy then
                    local dx = (cx / scale) - mx
                    local dy = (cy / scale) - my
                    local deg = math.deg(math.atan2(dy, dx)) % 360
                    addon.db.minimap.angle = deg
                    PositionRoundMinimapButton(b, deg)
                end
            end)
        end)

        btn:SetScript("OnDragStop", function(self)
            self:SetScript("OnUpdate", nil)
        end)

        btn:SetScript("OnClick", function(self, button)
            if button == "RightButton" and IsShiftKeyDown() then
                local nextIdx = (addon.db.minimap.iconIdx % #MINIMAP_ICONS) + 1
                addon.db.minimap.iconIdx = nextIdx
                local info = MINIMAP_ICONS[nextIdx]
                self.icon:SetTexture(info.icon)
                if addon.ldbObj then
                    addon.ldbObj.icon = info.icon
                end
                if GameTooltip:IsOwned(self) then
                    self:GetScript("OnEnter")(self)
                end
            elseif button == "RightButton" then
                addon:ScanHunterStables()
                if not ui.mainFrame or not ui.mainFrame:IsShown() then
                    ui.onlyUncollected = true
                    addon:ToggleMainWindow()
                else
                    ui.onlyUncollected = not ui.onlyUncollected
                    addon:RefreshUI()
                end
            else
                addon:ToggleMainWindow()
            end
        end)

        btn:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            local col, tot = addon:GetCollectionProgress("ALL", "ALL")
            local curIconInfo = MINIMAP_ICONS[addon.db.minimap.iconIdx] or MINIMAP_ICONS[1]
            local isEN = addon:IsEnglish()
            GameTooltip:AddLine("|cff00ff96Beast|r|cffffaa00Collector|r — " .. addon:L("MINIMAP_TT_SUBTITLE"))
            GameTooltip:AddLine(addon:L("MINIMAP_TT_COLLECTED", col, tot), 0.9, 0.9, 0.9)
            GameTooltip:AddLine((isEN and "Icon: |cff88ccff" or "Иконка: |cff88ccff") .. ((isEN and curIconInfo.nameEN) or curIconInfo.name) .. "|r", 0.75, 0.75, 0.75)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(addon:L("MINIMAP_TT_LCLICK"), 0.7, 0.9, 1.0)
            GameTooltip:AddLine(addon:L("MINIMAP_TT_RCLICK"), 0.7, 0.9, 1.0)
            GameTooltip:AddLine(isEN and "|cffffd100Shift + RMB:|r Cycle button icon" or "|cffffd100Shift + ПКМ:|r Сменить иконку кнопки", 0.7, 0.9, 1.0)
            GameTooltip:AddLine(addon:L("MINIMAP_TT_DRAG"), 0.65, 0.65, 0.65)
            GameTooltip:Show()
        end)

        btn:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)

        self.roundMinimapBtn = btn
    end

    local iconInfo = MINIMAP_ICONS[self.db.minimap.iconIdx] or MINIMAP_ICONS[1]
    self.roundMinimapBtn.icon:SetTexture(iconInfo.icon)
    PositionRoundMinimapButton(self.roundMinimapBtn, self.db.minimap.angle)

    if self.db.minimap.hide then
        self.roundMinimapBtn:Hide()
    else
        self.roundMinimapBtn:Show()
    end
end

function addon:InitLDB()
    self:SetupRoundMinimapButton()

    if not LDB or self.ldbObj then return end
    local iconInfo = (self.db and self.db.minimap and MINIMAP_ICONS[self.db.minimap.iconIdx]) or MINIMAP_ICONS[1]

    self.ldbObj = LDB:NewDataObject("BeastCollector", {
        type = "data source",
        text = "BeastCollector",
        icon = iconInfo.icon,
        OnClick = function(_, button)
            if button == "RightButton" then
                addon:ScanHunterStables()
            end
            addon:ToggleMainWindow()
        end,
        OnTooltipShow = function(tooltip)
            if not tooltip then return end
            local col, tot = addon:GetCollectionProgress("ALL", "ALL")
            tooltip:AddLine("|cff00ff96Beast|r|cffffaa00Collector|r — " .. addon:L("MINIMAP_TT_SUBTITLE"))
            tooltip:AddLine(addon:L("MINIMAP_TT_COLLECTED", col, tot), 0.9, 0.9, 0.9)
            tooltip:AddLine(" ")
            tooltip:AddLine(addon:L("MINIMAP_TT_LCLICK"), 0.7, 0.9, 1.0)
        end,
    })
end

SLASH_BEASTCOLLECTOR1 = "/bc"
SLASH_BEASTCOLLECTOR2 = "/beastcollector"
SlashCmdList["BEASTCOLLECTOR"] = function(msg)
    local cmd = strtrim(string.lower(msg or ""))
    if cmd == "scan" then
        addon:ScanHunterStables()
        print(addon:IsEnglish()
            and "|cff00ff96[BeastCollector]|r Stables and active pet scanned."
            or "|cff00ff96[BeastCollector]|r Стойла и активный питомец просканированы.")
    elseif cmd == "lang" or cmd == "en" or cmd == "ru" or cmd == "auto" or string.sub(cmd, 1, 5) == "lang " then
        local arg = (string.sub(cmd, 1, 5) == "lang ") and strtrim(string.sub(cmd, 6)) or cmd
        local map = {
            en = "enUS", enus = "enUS", engb = "enUS",
            ru = "ruRU", ruru = "ruRU",
            de = "deDE", dede = "deDE",
            fr = "frFR", frfr = "frFR",
            es = "esES", eses = "esES", esmx = "esMX",
            pt = "ptBR", ptbr = "ptBR",
            it = "itIT", itit = "itIT",
            ko = "koKR", kokr = "koKR",
            zh = "zhCN", zhcn = "zhCN", cn = "zhCN",
            tw = "zhTW", zhtw = "zhTW",
            auto = "AUTO",
        }
        if arg ~= "lang" and map[arg] and addon.db and addon.db.settings then
            addon.db.settings.language = map[arg]
            print(addon:L("CHAT_LANG_SWITCHED"))
            if addon.ApplyLocaleToStaticUI then addon:ApplyLocaleToStaticUI() end
            if addon.RefreshUI then addon:RefreshUI() end
            return
        end
        addon:ToggleLanguage()
    elseif cmd == "testalert" or cmd == "alert" then
        local testBeast = (addon.BeastByNpcID and addon.BeastByNpcID[255847]) or (addon.Beasts and addon.Beasts[1])
        if testBeast and addon.TriggerQuestBeastAlert then
            addon:TriggerQuestBeastAlert(testBeast, addon:GetBeastName(testBeast), true)
        end
    elseif cmd == "settings" or cmd == "config" or cmd == "options" then
        addon:OpenSettingsInUI()
    elseif cmd == "arrow" or cmd == "arrow reset" then
        if cmd == "arrow reset" then
            if addon.ResetArrowPosition then addon:ResetArrowPosition(true) end
        elseif addon.db and addon.db.settings then
            if addon.db.settings.show3DArrow == false then
                addon.db.settings.show3DArrow = true
                if addon.ShowArrowDemo then addon:ShowArrowDemo(8.0) end
                print(addon:IsEnglish()
                    and "|cff00ff96[BeastCollector]|r 3D Navigator Arrow enabled."
                    or "|cff00ff96[BeastCollector]|r 3D-стрелка навигатора включена.")
            else
                if addon.ShowArrowDemo then addon:ShowArrowDemo(8.0) end
            end
            if addon.RefreshSettingsPanel then addon:RefreshSettingsPanel() end
        end
    elseif cmd == "minimap" or cmd == "mm" then
        if addon.db and addon.db.minimap then
            addon.db.minimap.hide = not addon.db.minimap.hide
            addon:SetupRoundMinimapButton()
            local state = addon.db.minimap.hide
                and (addon:IsEnglish() and "hidden" or "скрыта")
                or (addon:IsEnglish() and "shown" or "показана")
            print("|cff00ff96[BeastCollector]|r " .. (addon:IsEnglish() and ("Minimap button is now " .. state .. ".") or ("Круглая кнопка у миникарты " .. state .. ".")))
        end
    else
        addon:ToggleMainWindow()
    end
end
