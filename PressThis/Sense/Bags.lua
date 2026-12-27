-- Press This: is there a shield in your bags or on your arm?
local ADDON, Press = ...
local Safe = Press.Safe

local Bags = { shield = nil, dirty = true }
Press.Bags = Bags
local LAST_BAG = 4

local function isShield(id)
    local info = C_Item and C_Item.GetItemInfoInstant
    if not (id and info) then return false end
    return Safe.plain((select(4, info(id)))) == "INVTYPE_SHIELD"
end

-- true, false, or nil when the game will not say
function Bags.Shield()
    if Press.Kick.Shield() == true then return true end
    if not Bags.dirty then return Bags.shield end
    local B = C_Container
    if not (B and B.GetContainerNumSlots and B.GetContainerItemID) then return nil end
    Bags.dirty, Bags.shield = false, false
    for bag = 0, LAST_BAG do
        for slot = 1, Safe.num(B.GetContainerNumSlots(bag)) or 0 do
            if isShield(Safe.plain(B.GetContainerItemID(bag, slot))) then
                Bags.shield = true
                return true
            end
        end
    end
    return false
end

local function changed() Bags.dirty = true end
Press.On("BAG_UPDATE_DELAYED", changed)
Press.On("PLAYER_EQUIPMENT_CHANGED", changed)
