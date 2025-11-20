ESX = nil
local playerStats = {}
local redzoneSettings = {
    semiAutoOnly = Config.WeaponRestrictions.semiAutoOnly.default
}
local playersInRedzone = {}

-- Load settings from file
local function LoadSettings()
    local success, data = pcall(function()
        return LoadResourceFile(GetCurrentResourceName(), Config.WeaponRestrictions.settingsFile)
    end)
    
    if success and data then
        local settings = json.decode(data)
        if settings then
            redzoneSettings = settings
            return true
        end
    end
    return false
end

-- Save settings to file
local function SaveSettings()
    local success = pcall(function()
        SaveResourceFile(GetCurrentResourceName(), Config.WeaponRestrictions.settingsFile, json.encode(redzoneSettings, {indent = true}), -1)
    end)
    return success
end

-- Wait for ESX to be ready
CreateThread(function()
    while ESX == nil do
        ESX = exports['es_extended']:getSharedObject()
        Wait(100)
    end
    
    print('[' .. Config.ServerName .. ' Redzone] ESX loaded successfully')
    
    -- Load settings on start
    if not LoadSettings() then
        print('[' .. Config.ServerName .. ' Redzone] No settings file found, using defaults')
        SaveSettings()
    end

    -- Admin commands MUST be registered after ESX is ready
    ESX.RegisterCommand('rzreset', 'admin', function(xPlayer, args, showError)
        MySQL.query('TRUNCATE TABLE redzone_stats', {}, function(success)
            if success then
                TriggerClientEvent('esx:showNotification', xPlayer.source, '^2All ' .. Config.ServerName .. ' Redzone stats have been reset!')
            else
                TriggerClientEvent('esx:showNotification', xPlayer.source, '^1Error resetting stats!')
            end
        end)
    end, false, {help = 'Reset all redzone statistics'})
    
    -- Initialize database
    Wait(1000)
    MySQL.query([[
        CREATE TABLE IF NOT EXISTS `redzone_stats` (
            `identifier` VARCHAR(60) NOT NULL,
            `name` VARCHAR(100) NOT NULL DEFAULT 'Unknown',
            `kills` INT(11) NOT NULL DEFAULT 0,
            `deaths` INT(11) NOT NULL DEFAULT 0,
            `best_streak` INT(11) NOT NULL DEFAULT 0,
            `current_streak` INT(11) NOT NULL DEFAULT 0,
            `total_playtime` INT(11) NOT NULL DEFAULT 0,
            `last_kill` BIGINT(20) DEFAULT NULL,
            PRIMARY KEY (`identifier`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
    ]], {}, function(success)
        if success then
            print('[' .. Config.ServerName .. ' Redzone] Database table ready')
            
            -- Check if name column exists, if not add it
            MySQL.query([[
                SELECT COUNT(*) as count 
                FROM information_schema.COLUMNS 
                WHERE TABLE_SCHEMA = DATABASE() 
                AND TABLE_NAME = 'redzone_stats' 
                AND COLUMN_NAME = 'name'
            ]], {}, function(result)
                if result and result[1] and result[1].count == 0 then
                    MySQL.query([[
                        ALTER TABLE redzone_stats 
                        ADD COLUMN `name` VARCHAR(100) NOT NULL DEFAULT 'Unknown' AFTER `identifier`
                    ]], {}, function()
                        print('[' .. Config.ServerName .. ' Redzone] Added missing name column')
                    end)
                end
            end)
        else
            print('[' .. Config.ServerName .. ' Redzone] Error creating database table')
        end
    end)
end)

-- Get player stats from database
function GetPlayerStats(identifier)
    local result = MySQL.query.await('SELECT * FROM redzone_stats WHERE identifier = ?', {identifier})
    
    if result and result[1] then
        return result[1]
    else
        return nil
    end
end

-- Create new player stats
function CreatePlayerStats(identifier, name)
    MySQL.insert('INSERT INTO redzone_stats (identifier, name, kills, deaths, best_streak, current_streak) VALUES (?, ?, 0, 0, 0, 0)', {
        identifier,
        name
    })
end

-- Update player stats
function UpdatePlayerStats(identifier, stats)
    MySQL.update([[
        UPDATE redzone_stats SET 
            kills = ?,
            deaths = ?,
            best_streak = ?,
            current_streak = ?,
            last_kill = ?,
            name = ?
        WHERE identifier = ?
    ]], {
        stats.kills,
        stats.deaths,
        stats.best_streak,
        stats.current_streak,
        stats.last_kill,
        stats.name,
        identifier
    })
end

-- Player entered redzone
RegisterNetEvent('redzone:playerEnteredZone')
AddEventHandler('redzone:playerEnteredZone', function()
    local src = source
    playersInRedzone[src] = true
end)

-- Player left redzone
RegisterNetEvent('redzone:playerLeftZone')
AddEventHandler('redzone:playerLeftZone', function()
    local src = source
    playersInRedzone[src] = nil
end)

-- Get players in redzone count
function GetPlayersInRedzone()
    local count = 0
    for k, v in pairs(playersInRedzone) do
        if v then
            count = count + 1
        end
    end
    return count
end

-- Request settings
RegisterNetEvent('redzone:requestSettings')
AddEventHandler('redzone:requestSettings', function()
    local src = source
    TriggerClientEvent('redzone:receiveSettings', src, redzoneSettings)
end)

-- Check permission
RegisterNetEvent('redzone:checkPermission')
AddEventHandler('redzone:checkPermission', function()
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    
    if not xPlayer then return end
    
    local hasPermission = IsPlayerAceAllowed(src, Config.WeaponRestrictions.requiredAce) or 
                         xPlayer.getGroup() == 'admin' or 
                         xPlayer.getGroup() == 'superadmin'
    
    TriggerClientEvent('redzone:permissionResult', src, hasPermission)
end)

-- Update setting
RegisterNetEvent('redzone:updateSetting')
AddEventHandler('redzone:updateSetting', function(setting, value)
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    
    if not xPlayer then return end
    
    local hasPermission = IsPlayerAceAllowed(src, Config.WeaponRestrictions.requiredAce) or 
                         xPlayer.getGroup() == 'admin' or 
                         xPlayer.getGroup() == 'superadmin'
    
    if hasPermission then
        redzoneSettings[setting] = value
        SaveSettings()
        
        -- Broadcast to all clients
        TriggerClientEvent('redzone:settingsUpdated', -1, redzoneSettings)
        
        print(('[%s Redzone] %s updated %s to %s'):format(Config.ServerName, xPlayer.getName(), setting, tostring(value)))
    end
end)

-- Player kill
RegisterNetEvent('redzone:playerKill')
AddEventHandler('redzone:playerKill', function(killerData, victimData)
    local src = source
    
    -- Load killer stats
    local killerStats = GetPlayerStats(killerData.identifier)
    if not killerStats then
        CreatePlayerStats(killerData.identifier, killerData.name)
        killerStats = {
            identifier = killerData.identifier,
            name = killerData.name,
            kills = 0,
            deaths = 0,
            best_streak = 0,
            current_streak = 0,
            last_kill = 0
        }
    end
    
    -- Load victim stats
    local victimStats = GetPlayerStats(victimData.identifier)
    if not victimStats then
        CreatePlayerStats(victimData.identifier, victimData.name)
        victimStats = {
            identifier = victimData.identifier,
            name = victimData.name,
            kills = 0,
            deaths = 0,
            best_streak = 0,
            current_streak = 0,
            last_kill = 0
        }
    end
    
    -- Update stats
    killerStats.kills = killerStats.kills + 1
    killerStats.current_streak = killerStats.current_streak + 1
    killerStats.last_kill = os.time()
    killerStats.name = killerData.name
    
    if killerStats.current_streak > killerStats.best_streak then
        killerStats.best_streak = killerStats.current_streak
    end
    
    victimStats.deaths = victimStats.deaths + 1
    victimStats.current_streak = 0
    victimStats.name = victimData.name
    
    -- Save to database
    UpdatePlayerStats(killerData.identifier, killerStats)
    UpdatePlayerStats(victimData.identifier, victimStats)
    
    -- Check for kill streak rewards
    if Config.KillStreakRewards.enabled then
        local reward = Config.KillStreakRewards.rewards[killerStats.current_streak]
        if reward then
            TriggerClientEvent('redzone:giveReward', killerData.source, reward)
            TriggerClientEvent('esx:showNotification', killerData.source, reward.message)
        end
    end
    
    -- Broadcast kill feed
    if Config.KillFeed.enabled then
        local killData = {
            killer = killerData.name,
            victim = victimData.name,
            killStreak = killerStats.current_streak,
            timestamp = os.time()
        }
        
        TriggerClientEvent('redzone:updateKillFeed', -1, killData)
    end
end)

-- Player death (no killer)
RegisterNetEvent('redzone:playerDeath')
AddEventHandler('redzone:playerDeath', function(playerData)
    local victimStats = GetPlayerStats(playerData.identifier)
    if not victimStats then
        CreatePlayerStats(playerData.identifier, playerData.name)
        victimStats = {
            identifier = playerData.identifier,
            name = playerData.name,
            kills = 0,
            deaths = 0,
            best_streak = 0,
            current_streak = 0,
            last_kill = 0
        }
    end
    
    victimStats.deaths = victimStats.deaths + 1
    victimStats.current_streak = 0
    victimStats.name = playerData.name
    
    UpdatePlayerStats(playerData.identifier, victimStats)
end)

-- Revive player
RegisterNetEvent('redzone:revivePlayer')
AddEventHandler('redzone:revivePlayer', function()
    local src = source
    
    -- Wait for the countdown
    SetTimeout(Config.Redzone.reviveTime, function()
        local xPlayer = ESX.GetPlayerFromId(src)
        if not xPlayer then return end
        
        -- First revive at death location
        if GetResourceState('wasabi_ambulance') == 'started' then
            exports.wasabi_ambulance:RevivePlayer(src)
        else
            TriggerClientEvent('redzone:forceRevive', src)
        end
        
        -- Wait a moment for revive to complete
        Wait(500)
        
        -- Then teleport to spawn point
        local spawn = Config.Redzone.spawnCoords
        local randomOffset = vector3(
            math.random(-Config.Redzone.spawnRadius, Config.Redzone.spawnRadius),
            math.random(-Config.Redzone.spawnRadius, Config.Redzone.spawnRadius),
            0
        )
        
        local spawnPos = vector3(spawn.x, spawn.y, spawn.z) + randomOffset
        
        TriggerClientEvent('redzone:spawnPlayer', src, spawnPos.x, spawnPos.y, spawnPos.z, spawn.w or 0.0)
    end)
end)

-- Clear inventory
RegisterNetEvent('redzone:clearInventory')
AddEventHandler('redzone:clearInventory', function()
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    
    if not xPlayer then return end
    
    -- Clear inventory items
    for i=1, #xPlayer.inventory, 1 do
        if xPlayer.inventory[i].count > 0 then
            xPlayer.setInventoryItem(xPlayer.inventory[i].name, 0)
        end
    end
end)

-- Request monthly stats
RegisterNetEvent('redzone:requestMonthlyStats')
AddEventHandler('redzone:requestMonthlyStats', function()
    local src = source
    local xPlayer = ESX.GetPlayerFromId(src)
    
    if not xPlayer then return end
    
    -- Get top killer today
    MySQL.query([[
        SELECT name, kills, best_streak 
        FROM redzone_stats 
        WHERE DATE(FROM_UNIXTIME(COALESCE(last_kill, 0))) = CURDATE()
        AND last_kill IS NOT NULL
        ORDER BY kills DESC 
        LIMIT 1
    ]], {}, function(topKillerResult)
        local topKiller = (topKillerResult and topKillerResult[1]) and topKillerResult[1] or { name = 'No data', kills = 0 }
        
        -- Get best streak today
        MySQL.query([[
            SELECT name, best_streak 
            FROM redzone_stats 
            WHERE DATE(FROM_UNIXTIME(COALESCE(last_kill, 0))) = CURDATE()
            AND last_kill IS NOT NULL
            ORDER BY best_streak DESC 
            LIMIT 1
        ]], {}, function(bestStreakResult)
            local bestStreak = (bestStreakResult and bestStreakResult[1]) and bestStreakResult[1] or { name = 'No data', best_streak = 0 }
            
            -- Get recent kills (last 10)
            MySQL.query([[
                SELECT name, kills, last_kill as timestamp
                FROM redzone_stats 
                WHERE last_kill IS NOT NULL
                ORDER BY last_kill DESC 
                LIMIT 10
            ]], {}, function(recentKills)
                -- Format recent kills for display
                local formattedKills = {}
                if recentKills then
                    for i, kill in ipairs(recentKills) do
                        table.insert(formattedKills, {
                            killer = kill.name,
                            victim = "Unknown",
                            timestamp = kill.timestamp or os.time()
                        })
                    end
                end
                
                -- Get player's personal stats
                local playerStats = GetPlayerStats(xPlayer.identifier)
                local sessionKills = playerStats and playerStats.kills or 0
                local personalBestStreak = playerStats and playerStats.best_streak or 0
                
                -- Calculate reset timer (end of day)
                local now = os.time()
                local midnight = os.time(os.date("*t", now + 86400))
                midnight = midnight - (midnight % 86400)
                local secondsUntilReset = midnight - now
                
                local days = math.floor(secondsUntilReset / 86400)
                local hours = math.floor((secondsUntilReset % 86400) / 3600)
                local minutes = math.floor((secondsUntilReset % 3600) / 60)
                local seconds = secondsUntilReset % 60
                
                local stats = {
                    topKiller = topKiller,
                    bestStreak = {
                        name = bestStreak.name,
                        streak = bestStreak.best_streak or 0
                    },
                    playersInZone = GetPlayersInRedzone(),
                    semiAutoOnly = redzoneSettings.semiAutoOnly,
                    recentKills = formattedKills,
                    sessionKills = sessionKills,
                    personalBestStreak = personalBestStreak,
                    resetTimer = {
                        formatted = string.format("%dd %02dh %02dm %02ds", days, hours, minutes, seconds),
                        totalSeconds = secondsUntilReset
                    }
                }
                
                -- Get leaderboard data
                MySQL.query([[
                    SELECT name, kills, deaths, best_streak,
                           CASE WHEN deaths = 0 THEN kills ELSE kills / deaths END as kdr
                    FROM redzone_stats
                    WHERE kills > 0 OR deaths > 0
                    ORDER BY kills DESC
                    LIMIT 10
                ]], {}, function(killsLB)
                    MySQL.query([[
                        SELECT name, kills, deaths, best_streak,
                               CASE WHEN deaths = 0 THEN kills ELSE kills / deaths END as kdr
                        FROM redzone_stats
                        WHERE best_streak > 0
                        ORDER BY best_streak DESC
                        LIMIT 10
                    ]], {}, function(streakLB)
                        MySQL.query([[
                            SELECT name, kills, deaths, best_streak,
                                   CASE WHEN deaths = 0 THEN kills ELSE kills / deaths END as kdr
                            FROM redzone_stats
                            WHERE deaths > 0 AND kills > 0
                            ORDER BY kdr DESC
                            LIMIT 10
                        ]], {}, function(kdrLB)
                            local leaderboard = {
                                kills = killsLB or {},
                                streak = streakLB or {},
                                kdr = kdrLB or {}
                            }
                            
                            TriggerClientEvent('redzone:receiveMonthlyStats', src, stats, leaderboard)
                        end)
                    end)
                end)
            end)
        end)
    end)
end)

-- Export functions
exports('GetPlayerStats', GetPlayerStats)
exports('GetPlayersInRedzone', GetPlayersInRedzone)
exports('IsPlayerInRedzone', function(source)
    return playersInRedzone[source] ~= nil
end)