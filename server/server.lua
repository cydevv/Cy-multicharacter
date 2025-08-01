local QBCore = exports['qb-core']:GetCoreObject()



local DB_TABLES = { users = "identifier" }
local hasDonePreloading = {}


local function RegisterCallback(name, cb)
    RegisterNetEvent(name, function(id, args)
        local src = source
        local eventName = "qb-multichar:triggerCallback:" .. id
        CreateThread(function()
            local result = cb(src, table.unpack(args))
            TriggerClientEvent(eventName, src, result)
        end)
    end)
end

local function InsertToMDT(source)
    -- local src = source
    -- local Player = QBCore.Functions.GetPlayer(src)
    -- if Player then
    --     MySQL.Async.insert('INSERT INTO mdt_data (cid, fingerprint) VALUES (:cid, :fingerprint) ON DUPLICATE KEY UPDATE cid = :cid, fingerprint = :fingerprint', {
    --         cid = Player.PlayerData.citizenid,
    --         fingerprint = Player.PlayerData.metadata['fingerprint'],
    --     })
    -- end
end

local function GiveStarterItems(source)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
    exports['qb-inventory']:AddItem(src, 'starterbag', 1)
end

RegisterServerEvent("setplayerbucket", function(bucket)
    local src = source
    -- -- -- -- print("bucket is set to", bucket)
    SetPlayerRoutingBucket(src, bucket)
end)

RegisterServerEvent("qb-multicharacter:saveappearance", function(skin)
    local src = source
		local Player = QBCore.Functions.GetPlayer(src)
		if skin.model ~= nil and skin ~= nil then
			-- TODO: Update primary key to be citizenid so this can be an insert on duplicate update query
			MySQL.query('DELETE FROM playerskins WHERE citizenid = ?', { Player.PlayerData.citizenid }, function()
				MySQL.insert('INSERT INTO playerskins (citizenid, model, skin, active) VALUES (?, ?, ?, ?)', {
					Player.PlayerData.citizenid,
					skin.model,
					json.encode(skin),
					1
				})
			end)
		end
	return true
end) -- only used on fivemappearance character creator

QBCore.Functions.CreateUseableItem("starterbag", function(source, item)
    local src = source
    local Player = QBCore.Functions.GetPlayer(src)
	if Player.Functions.RemoveItem(item.name, 1, item.slot) then
        for k, v in pairs(QBCore.Shared.StarterItems) do
            local info = {}
            if v.item == "id_card" then
                info.citizenid = Player.PlayerData.citizenid
                info.firstname = Player.PlayerData.charinfo.firstname
                info.lastname = Player.PlayerData.charinfo.lastname
                info.birthdate = Player.PlayerData.charinfo.birthdate
                info.gender = Player.PlayerData.charinfo.gender
                info.nationality = Player.PlayerData.charinfo.nationality
            elseif v.item == "driver_license" then
                info.firstname = Player.PlayerData.charinfo.firstname
                info.lastname = Player.PlayerData.charinfo.lastname
                info.birthdate = Player.PlayerData.charinfo.birthdate
                info.type = "Class C Driver License"
            end
            exports['qb-inventory']:AddItem(src, v.item, v.amount, nil, info)
        end
            exports['qb-inventory']:AddItem(src, 'lockpick', 1)
    end
end)

local function loadHouseData(src)
    local HouseGarages = {}
    local Houses = {}
    local result = MySQL.query.await('SELECT * FROM houselocations', {})
    if result[1] ~= nil then
        for _, v in pairs(result) do
            local owned = false
            if tonumber(v.owned) == 1 then
                owned = true
            end
            local garage = v.garage ~= nil and json.decode(v.garage) or {}
            Houses[v.name] = {
                coords = json.decode(v.coords),
                owned = owned,
                price = v.price,
                locked = true,
                adress = v.label,
                tier = v.tier,
                garage = garage,
                decorations = {},
            }
            HouseGarages[v.name] = {
                label = v.label,
                takeVehicle = garage,
            }
        end
    end
    TriggerClientEvent("qb-garages:client:houseGarageConfig", src, HouseGarages)
    TriggerClientEvent("qb-houses:client:setHouseConfig", src, Houses)
end


AddEventHandler('QBCore:Server:PlayerLoaded', function(Player)
    Wait(1000) -- 1 second should be enough to do the preloading in other resources
    hasDonePreloading[Player.PlayerData.source] = true
end)

AddEventHandler('QBCore:Server:OnPlayerUnload', function(src)
    hasDonePreloading[src] = false
end)




RegisterServerEvent("player:join", function()
    local src = source
    local license = getPlayerIdentifier(src)
    -- -- -- -- -- -- -- print("license: " .. license)
    SetPlayerRoutingBucket(source,math.random(99,999))
    local plyChars = {}
    local availableSlots = {}

    if Config.LockedSlotsIsPaid and not Config.LockedSlotsAllowedPlayers[license] then
        local unlockedSlots = MySQL.query.await("SELECT * FROM multi_unlockedslots WHERE license = ?", { license })
        if unlockedSlots[1] ~= nil then
            -- -- -- -- -- -- -- print("no nil found something")
            availableSlots = json.decode(unlockedSlots[1].slots)
        end
    end
        MySQL.query('SELECT * FROM players WHERE license = ?', { license }, function(result)
            for i = 1, (#result), 1 do
                result[i].charinfo = json.decode(result[i].charinfo)
                result[i].money = json.decode(result[i].money)
                result[i].job = json.decode(result[i].job)
                result[i].position = result[i].position and result[i].position ~= '' and json.decode(result[i].position) or vec3(280.03,-584.29,43.29)
                plyChars[#plyChars + 1] = result[i]
            end
            TriggerClientEvent("qb-multicharacter:client:setChars", src, plyChars, availableSlots)
        end)
end)


RegisterNetEvent("qb-multicharacter:server:deleteCharacter", function(data)
    local src = source
    local cid = data.citizenid
    -- -- -- -- -- -- print(cid, 238)
    if cid then
            local license = QBCore.Functions.GetIdentifier(src, 'license')
            local result = MySQL.query.await('SELECT * FROM players WHERE license = ?', {license})
            for i = 1, (#result), 1 do
                if result[i].citizenid == cid then
                    -- -- -- -- -- -- print("deleting", src, result[i].citizenid)
                    QBCore.Player.DeleteCharacter(src, result[i].citizenid)
                    TriggerClientEvent('QBCore:Notify', src, 'Character Deleted' , "success")
                    break
                end
            end
    else
        return
    end
end)

RegisterNetEvent('0resmon-multicharacter:createCharacter', function(data)
    local src = source
    local newData = {}
    newData.cid = data.cid or 1
    newData.charinfo = data 
    
    SetPlayerRoutingBucket(src,0)
        if QBCore.Player.Login(src, false, newData) then
            repeat
                Wait(10)
            until hasDonePreloading[src]
            QBCore.Commands.Refresh(src)
            loadHouseData(src)
            GiveStarterItems(src)
                -- -- -- -- -- -- print('^2[qb-core]^7 '..GetPlayerName(src)..' has successfully loaded!')
                QBCore.Commands.Refresh(src)
                loadHouseData(src)
                QBCore.Functions.CreateLog(
                    "loaded",
                    "New Character",
                    "green",
                    "**".. GetPlayerName(src) .. "** Just Created New Character | "..newData.cid.."",
                    false
                )
                TriggerClientEvent("qb-multicharacter:client:closeNUIdefault", src)
                InsertToMDT(src)
    end
end)


function GetPlayerFromId(src)
	self = {}
	self.src = src
		xPlayer = QBCore.Functions.GetPlayer(self.src)
		xPlayer.identifier = xPlayer.citizenid
		if not xPlayer then return end
		return xPlayer
end

LoadPlayer = function(source)
	-- local source = source
	-- local ts = 0
	-- while not GetPlayerFromId(source) and ts < 1000 do ts = ts + 1 Wait(0) end
	-- local ply = Player(source).state
	-- local identifier = GetPlayerFromId(source).identifier
	-- if identifier then
	-- 	ply:set('identifier',GetPlayerFromId(source).identifier,true)
	-- end
	-- return true
end

AddEventHandler('onResourceStop', function(name)
    if name == GetCurrentResourceName() then
            for k, v in pairs(GetPlayers()) do
                v = tonumber(v)
                local player = QBCore.Functions.GetPlayer(v)
                if player then
                    QBCore.Player.Logout(player)
                end
            end
    end
end)




RegisterNetEvent("qb-multicharacter:server:loadUserData", function(cData)
    local src = source
    SetPlayerRoutingBucket(src,0)
        if QBCore.Player.Login(src, cData.citizenid) then
            repeat
                Wait(10)
            until hasDonePreloading[src]
            -- -- -- -- -- -- -- print('^2[qb-core]^7 ' .. GetPlayerName(src) .. ' (Citizen ID: ' .. cData.citizenid ..
                -- ') has successfully loaded!')
            QBCore.Commands.Refresh(src)
            loadHouseData(src)
            -- -- print(json.encode(cData.position, {indent = true}))
            local coords = cData.position
            if Config.SkipSelection then
    
                -- -- -- -- -- -- print("coords", coords)
                -- -- -- print(json.encode(coords))
                TriggerClientEvent('qb-multicharacter:client:spawnLastLocation', src, coords, cData)
            else
                -- -- -- print(json.encode(coords))
                if GetResourceState('qb-apartments') == 'started' then
                    TriggerClientEvent('apartments:client:setupSpawnUI', src, cData, coords)
                else
                    local player = QBCore.Functions.GetPlayer(src)
                    TriggerClientEvent('qb-spawn:client:setupSpawns', src, cData, false, nil)
                    TriggerClientEvent('qb-spawn:client:openUI', src, true, coords)
                end
            end
            TriggerEvent("qb-log:server:CreateLog", "joinleave", "Loaded", "green",
                "**" ..
                GetPlayerName(src) ..
                "** (<@" ..
                (QBCore.Functions.GetIdentifier(src, 'discord'):gsub("discord:", "") or "unknown") ..
                "> |  ||" ..
                (QBCore.Functions.GetIdentifier(src, 'ip') or 'undefined') ..
                "|| | " ..
                (QBCore.Functions.GetIdentifier(src, 'license') or 'undefined') ..
                " | " .. cData.citizenid .. " | " .. src .. ") loaded..")
        end
end)


CreateThread(function()
    Wait(1000)
        -- -- -- -- -- -- print("callbacks creating")
        QBCore.Functions.CreateCallback("qb-multicharacter:server:getSkin", function(_, cb, cid)
            -- -- -- -- -- -- print("citizenid test", cid)
            local result = MySQL.query.await('SELECT * FROM playerskins WHERE citizenid = ? AND active = ?', { cid, 1 })
            if result[1] ~= nil then
                -- -- -- print(result[1].model, "asdsadada")
                cb(result[1].model, json.decode(result[1].skin))
            else
                cb(nil)
            end
        end)
        
        QBCore.Functions.CreateCallback('qb-spawn:server:getOwnedHouses', function(_, cb, cid)
            if cid ~= nil then
                local houses = MySQL.query.await('SELECT * FROM player_houses WHERE citizenid = ?', { cid })
                if houses[1] ~= nil then
                    cb(houses)
                else
                    cb({})
                end
            else
                cb({})
            end
        end)
        
        QBCore.Functions.CreateCallback("qb-multicharacter:server:checkCode", function(source, cb, data)
            local code = data[1]
            local cid = data[2]
            local license = QBCore.Functions.GetIdentifier(source, 'license')
            local result = MySQL.query.await('SELECT * FROM auth_codes WHERE transaction = ?', { code })
            -- -- -- -- -- -- -- print(result[1])
            if result[1] ~= nil then
                -- Burada transaction sütunu üzerinden silme i?lemi yap?l?yor
                MySQL.query.await('DELETE FROM auth_codes WHERE transaction = ?', { code })
                -- insert or update slots
                local slots = {}
                local unlockedSlots = MySQL.query.await("SELECT * FROM multi_unlockedslots WHERE license = ?", { license })
                if unlockedSlots[1] ~= nil then
                    slots = json.decode(unlockedSlots[1].slots)
                    table.insert(slots, tonumber(cid))
                    MySQL.query.await("UPDATE multi_unlockedslots SET slots = ? WHERE license = ?", { json.encode(slots), license })
                else
                    MySQL.query.await("INSERT INTO multi_unlockedslots (license, slots) VALUES (?, ?)",
                        { license, json.encode({ tonumber(cid) }) })
                end
                cb(true)
            else
                cb(false)
            end
        end)
end)



RegisterCommand("buylockedslot", function(source, args)
    local src = source
    local transactionId = args[1]
    if transactionId == nil then
        return
    end
    MySQL.Async.execute("INSERT INTO auth_codes (transaction) VALUES (?)", { transactionId })
end)


-- QBCore.Functions.CreateCallback("qb-multicharacter:server:setupCharacters", function(source, cb)
--     local license = QBCore.Functions.GetIdentifier(source, 'license')
--     local plyChars = {}
--     MySQL.query('SELECT * FROM players WHERE license = ?', {license}, function(result)
--         for i = 1, (#result), 1 do
--             result[i].charinfo = json.decode(result[i].charinfo)
--             result[i].money = json.decode(result[i].money)
--             result[i].job = json.decode(result[i].job)
--             plyChars[#plyChars+1] = result[i]
--         end
--         cb(plyChars)
--     end)
-- end)