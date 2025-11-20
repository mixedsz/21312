-- Initialize ESX
ESX = nil

-- Variables
local isInRedzone = false
local redzoneBlip = nil
local isDead = false
local reviveCountdown = 0
local isReviving = false
local isBeingRevived = false
local lastDamageSource = nil
local lastDamageTime = 0
local uiVisible = false

local redzoneSettings = {
    semiAutoOnly = Config.WeaponRestrictions.semiAutoOnly.default
}

local teleportInProgress = false
local teleportStartTime = 0
local playerStartPosition = nil
local playerStartHealth = 0

-- Initialize ESX and NUI
CreateThread(function()
    ESX = exports['es_extended']:getSharedObject()
    
    Wait(1000)
    TriggerServerEvent('redzone:requestSettings')
    
    SendNUIMessage({
        type = 'init',
        config = Config,
        serverName = Config.ServerName,
        uiColors = Config.UI
    })
end)

function GetPlayerLicenseIdentifier(playerId)
    return GetPlayerServerId(playerId) or 'unknown'
end

CreateThread(function()
    while true do
        if uiVisible and IsControlJustPressed(0, 322) then
            uiVisible = false
            SetNuiFocus(false, false)
            SendNUIMessage({ type = 'hideUI' })
        end
        Wait(0)
    end
end)

RegisterNetEvent('redzone:receiveSettings')
AddEventHandler('redzone:receiveSettings', function(settings)
    redzoneSettings = settings
end)

RegisterNetEvent('redzone:settingsUpdated')
AddEventHandler('redzone:settingsUpdated', function(settings)
    redzoneSettings = settings
end)

function IsCoordInRedzone(coords)
    local redzoneCenter = Config.Redzone.center
    local redzoneRadius = Config.Redzone.radius
    local distance = #(coords - redzoneCenter)
    return distance <= redzoneRadius
end

function IsWeaponAllowed(weaponHash)
    if weaponHash == GetHashKey('WEAPON_UNARMED') then
        return true
    end
    
    if not redzoneSettings.semiAutoOnly then
        return true
    end
    
    local weaponName = string.upper(tostring(weaponHash))
    for _, weapon in pairs(Config.WeaponRestrictions.allowedWeapons) do
        if GetHashKey(weapon) == weaponHash or weapon == weaponName then
            return true
        end
    end
    
    return false
end

CreateThread(function()
    while true do
        Wait(100)
        
        if isInRedzone and Config.WeaponRestrictions.enabled and redzoneSettings.semiAutoOnly then
            local playerPed = PlayerPedId()
            local currentWeapon = GetSelectedPedWeapon(playerPed)
            
            if currentWeapon ~= GetHashKey('WEAPON_UNARMED') then
                if not IsWeaponAllowed(currentWeapon) then
                    RemoveWeaponFromPed(playerPed, currentWeapon)
                    SetCurrentPedWeapon(playerPed, GetHashKey('WEAPON_UNARMED'), true)
                    
                    lib.notify({
                        title = Config.ServerName .. ' Redzone',
                        description = 'This weapon is not allowed in Semi-Auto Mode!',
                        type = 'error',
                        duration = 3000
                    })
                end
            end
        else
            Wait(1000)
        end
    end
end)

CreateThread(function()
    Wait(1000)
    
    if Config.Redzone.enabled then
        redzoneBlip = AddBlipForRadius(Config.Redzone.center.x, Config.Redzone.center.y, Config.Redzone.center.z, Config.Redzone.radius)
        SetBlipHighDetail(redzoneBlip, true)
        SetBlipColour(redzoneBlip, Config.Redzone.blipColor)
        SetBlipAlpha(redzoneBlip, 128)
        
        local centerBlip = AddBlipForCoord(Config.Redzone.center.x, Config.Redzone.center.y, Config.Redzone.center.z)
        SetBlipSprite(centerBlip, Config.Redzone.blipSprite)
        SetBlipDisplay(centerBlip, 4)
        SetBlipScale(centerBlip, Config.Redzone.blipScale)
        SetBlipColour(centerBlip, Config.Redzone.blipColor)
        SetBlipAsShortRange(centerBlip, true)
        BeginTextCommandSetBlipName("STRING")
        AddTextComponentString(Config.ServerName .. " " .. (Config.Redzone.name or "Redzone"))
        EndTextCommandSetBlipName(centerBlip)
    end
end)

CreateThread(function()
    while true do
        Wait(0)
        
        if Config.Redzone.enabled then
            local playerPed = PlayerPedId()
            local playerCoords = GetEntityCoords(playerPed)
            local distance = #(playerCoords - Config.Redzone.center)
            
            local inZone = distance <= Config.Redzone.radius
            
            if inZone and not isInRedzone then
                isInRedzone = true
                TriggerServerEvent('redzone:playerEnteredZone')
                lib.notify({
                    title = Config.ServerName .. ' Redzone',
                    description = 'You have entered the Redzone!',
                    type = 'warning',
                    duration = 5000
                })
                SendNUIMessage({type = 'toggleRedzone', show = true})
            elseif not inZone and isInRedzone then
                isInRedzone = false
                TriggerServerEvent('redzone:playerLeftZone')
                lib.notify({
                    title = Config.ServerName .. ' Redzone',
                    description = 'You have left the Redzone.',
                    type = 'inform',
                    duration = 5000
                })
                SendNUIMessage({type = 'toggleRedzone', show = false})
                if Config.KillFeed.onlyInRedzone then
                    SendNUIMessage({type = 'clearKillFeed'})
                end
            end
            
            if distance <= Config.Redzone.radius + 50.0 then
                DrawMarker(
                    Config.Redzone.markerType,
                    Config.Redzone.center.x, Config.Redzone.center.y, Config.Redzone.center.z - 1.0,
                    0.0, 0.0, 0.0,
                    0.0, 0.0, 0.0,
                    Config.Redzone.radius * 2.0, Config.Redzone.radius * 2.0, 1.0,
                    Config.Redzone.markerColor.r, Config.Redzone.markerColor.g, Config.Redzone.markerColor.b, Config.Redzone.markerColor.a,
                    false, true, 2, false, nil, nil, false
                )
            end
        else
            Wait(1000)
        end
    end
end)

CreateThread(function()
    while true do
        Wait(100)
        
        if isInRedzone and not isDead then
            local playerPed = PlayerPedId()
            
            if HasEntityBeenDamagedByAnyPed(playerPed) then
                ClearEntityLastDamageEntity(playerPed)
                
                local playerCoords = GetEntityCoords(playerPed)
                
                for _, playerId in ipairs(GetActivePlayers()) do
                    if playerId ~= PlayerId() then
                        local otherPed = GetPlayerPed(playerId)
                        local otherCoords = GetEntityCoords(otherPed)
                        local distance = #(playerCoords - otherCoords)
                        
                        if distance < 50.0 then
                            local weapon = GetSelectedPedWeapon(otherPed)
                            if weapon ~= GetHashKey('WEAPON_UNARMED') then
                                lastDamageSource = playerId
                                lastDamageTime = GetGameTimer()
                            end
                        end
                    end
                end
            end
        else
            Wait(1000)
        end
    end
end)

AddEventHandler('esx:onPlayerDeath', function(data)
    if isInRedzone and not isBeingRevived then
        isDead = true
        isReviving = true
        isBeingRevived = true
        reviveCountdown = Config.Redzone.reviveTime / 1000
        
        local playerData = {
            identifier = ESX.GetPlayerData().identifier,
            name = GetPlayerName(PlayerId()),
            source = GetPlayerServerId(PlayerId())
        }
        
        local killerFound = false
        
        if data and data.killerServerId and data.killerServerId ~= GetPlayerServerId(PlayerId()) then
            local killerPlayer = GetPlayerFromServerId(data.killerServerId)
            if killerPlayer ~= -1 then
                local killerData = {
                    identifier = GetPlayerLicenseIdentifier(killerPlayer),
                    name = GetPlayerName(killerPlayer),
                    source = data.killerServerId
                }
                
                TriggerServerEvent('redzone:playerKill', killerData, playerData)
                killerFound = true
            end
        end
        
        if not killerFound and lastDamageSource and (GetGameTimer() - lastDamageTime) < 5000 then
            local killerData = {
                identifier = GetPlayerLicenseIdentifier(lastDamageSource),
                name = GetPlayerName(lastDamageSource),
                source = GetPlayerServerId(lastDamageSource)
            }
            
            TriggerServerEvent('redzone:playerKill', killerData, playerData)
            killerFound = true
        end
        
        if not killerFound then
            TriggerServerEvent('redzone:playerDeath', playerData)
        end
        
        lastDamageSource = nil
        lastDamageTime = 0
        
        TriggerServerEvent('redzone:revivePlayer')
        StartReviveCountdown()
    end
end)

function StartReviveCountdown()
    -- Show persistent notification for 10 seconds
    lib.notify({
        id = 'redzone_revive',
        title = Config.ServerName .. ' Redzone',
        description = 'You will be revived and teleported in 10 seconds...',
        type = 'inform',
        duration = 10000,
        position = 'top'
    })
    
    -- Progress circle for visual countdown
    lib.progressCircle({
        duration = Config.Redzone.reviveTime,
        position = 'bottom',
        label = 'Respawning in 10s...',
        useWhileDead = true,
        canCancel = false,
        disable = {
            car = true,
            move = true,
            combat = true
        }
    })
end

AddEventHandler('esx_ambulancejob:revive', function()
    if isBeingRevived then
        isDead = false
        isReviving = false
        reviveCountdown = 0
        isBeingRevived = false
    end
end)

RegisterNetEvent('redzone:forceRevive')
AddEventHandler('redzone:forceRevive', function()
    local playerPed = PlayerPedId()
    
    if IsEntityDead(playerPed) then
        if GetResourceState('wasabi_ambulance') == 'started' then
            exports.wasabi_ambulance:RevivePlayer(GetPlayerServerId(PlayerId()))
        else
            ResurrectPed(playerPed)
        end
    end
    
    SetEntityHealth(playerPed, GetEntityMaxHealth(playerPed))
    SetPedArmour(playerPed, 0)
    
    isDead = false
    isReviving = false
    isBeingRevived = false
end)

RegisterNetEvent('redzone:spawnPlayer')
AddEventHandler('redzone:spawnPlayer', function(x, y, z, heading)
    local playerPed = PlayerPedId()
    
    -- Show teleporting notification
    lib.notify({
        title = Config.ServerName .. ' Redzone',
        description = 'Teleporting to safety...',
        type = 'inform',
        duration = 3000
    })
    
    Wait(500)
    
    -- Teleport player
    SetEntityCoords(playerPed, x, y, z, false, false, false, true)
    SetEntityHeading(playerPed, heading)
    
    -- Brief ragdoll for smooth transition
    SetPedToRagdoll(playerPed, 100, 100, 0, false, false, false)
    Wait(100)
    ClearPedTasks(playerPed)
    
    isDead = false
    isReviving = false
    isBeingRevived = false
    reviveCountdown = 0
    
    local respawnSettings = Config.Redzone.respawnSettings
    
    SetEntityHealth(playerPed, respawnSettings.health or 200)
    SetPedArmour(playerPed, respawnSettings.armor or 0)
    
    if respawnSettings.removeWeapons then
        RemoveAllPedWeapons(playerPed, true)
    end
    
    if respawnSettings.clearInventory then
        TriggerServerEvent('redzone:clearInventory')
    end
    
    -- Success notification
    lib.notify({
        title = Config.ServerName .. ' Redzone',
        description = 'You have respawned safely!',
        type = 'success',
        duration = 5000
    })
end)

RegisterNetEvent('redzone:giveReward')
AddEventHandler('redzone:giveReward', function(reward)
    local playerPed = PlayerPedId()
    
    if reward.type == "health" or reward.type == "both" then
        local currentHealth = GetEntityHealth(playerPed)
        local newHealth = math.min(currentHealth + (reward.health or reward.amount), 200)
        SetEntityHealth(playerPed, newHealth)
    end
    
    if reward.type == "armor" or reward.type == "both" then
        local currentArmor = GetPedArmour(playerPed)
        local newArmor = math.min(currentArmor + (reward.armor or reward.amount), 100)
        SetPedArmour(playerPed, newArmor)
    end
    
    if reward.type == "money" then
        TriggerServerEvent('esx:addAccountMoney', 'money', reward.amount)
    end
    
    if reward.type == "jackpot" then
        local currentHealth = GetEntityHealth(playerPed)
        local currentArmor = GetPedArmour(playerPed)
        SetEntityHealth(playerPed, math.min(currentHealth + reward.health, 200))
        SetPedArmour(playerPed, math.min(currentArmor + reward.armor, 100))
        TriggerServerEvent('esx:addAccountMoney', 'money', reward.money)
    end
end)

RegisterNetEvent('redzone:updateKillFeed')
AddEventHandler('redzone:updateKillFeed', function(killData)
    if Config.KillFeed.onlyInRedzone then
        if isInRedzone then
            SendNUIMessage({
                type = 'addKillFeed',
                data = killData
            })
        end
    else
        SendNUIMessage({
            type = 'addKillFeed',
            data = killData
        })
    end
end)

RegisterNUICallback('closeUI', function(data, cb)
    uiVisible = false
    SetNuiFocus(false, false)
    cb('ok')
end)

RegisterCommand(Config.Teleport.command, function(source, args, rawCommand)
    if not Config.Teleport.enabled then
        lib.notify({
            title = Config.ServerName .. ' Redzone',
            description = 'Teleport command is disabled!',
            type = 'error',
            duration = 3000
        })
        return
    end
    
    if isInRedzone then
        lib.notify({
            title = Config.ServerName .. ' Redzone',
            description = Config.Teleport.notifications.alreadyInside,
            type = 'warning',
            duration = 3000
        })
        return
    end
    
    if teleportInProgress then
        lib.notify({
            title = Config.ServerName .. ' Redzone',
            description = 'Teleport already in progress!',
            type = 'warning',
            duration = 3000
        })
        return
    end
    
    StartTeleport()
end, false)

function StartTeleport()
    local playerPed = PlayerPedId()
    
    playerStartPosition = GetEntityCoords(playerPed)
    playerStartHealth = GetEntityHealth(playerPed)
    teleportInProgress = true
    teleportStartTime = GetGameTimer()
    
    if lib.progressBar({
        duration = Config.Teleport.channelTime,
        label = 'Teleporting to ' .. Config.ServerName .. ' Redzone...',
        useWhileDead = false,
        canCancel = true,
        disable = {
            car = true,
            move = Config.Teleport.cancelOnMovement,
            combat = true
        },
        anim = {
            dict = 'amb@medic@standing@timeofdeath@base',
            clip = 'base'
        }
    }) then
        CompleteTeleport()
    else
        CancelTeleport()
    end
end

function CancelTeleport()
    if not teleportInProgress then
        return
    end
    
    teleportInProgress = false
    lib.notify({
        title = Config.ServerName .. ' Redzone',
        description = Config.Teleport.notifications.cancelled,
        type = 'error',
        duration = 3000
    })
end

function CompleteTeleport()
    if not teleportInProgress then
        return
    end
    
    teleportInProgress = false
    
    local playerPed = PlayerPedId()
    local destination = Config.Teleport.destination
    
    SetEntityCoords(playerPed, destination.x, destination.y, destination.z, false, false, false, true)
    SetEntityHeading(playerPed, destination.heading or 0.0)
    
    lib.notify({
        title = Config.ServerName .. ' Redzone',
        description = Config.Teleport.notifications.success,
        type = 'success',
        duration = 3000
    })
end

RegisterCommand('rzlb', function(source, args, rawCommand)
    TriggerServerEvent('redzone:requestMonthlyStats')
end, false)

RegisterNetEvent('redzone:receiveMonthlyStats')
AddEventHandler('redzone:receiveMonthlyStats', function(stats, leaderboard)
    local uiData = {
        topKiller = stats.topKiller or { name = 'No data', kills = 0 },
        bestStreak = stats.bestStreak or { name = 'No data', streak = 0 },
        playersInZone = stats.playersInZone or 0,
        semiAutoOnly = redzoneSettings.semiAutoOnly,
        recentKills = stats.recentKills or {},
        sessionKills = stats.sessionKills or 0,
        personalBestStreak = stats.personalBestStreak or 0,
        resetTimer = stats.resetTimer or { formatted = "--:--:--", totalSeconds = 0 }
    }
    
    uiVisible = true
    SetNuiFocus(true, true)
    
    SendNUIMessage({
        type = 'showUI',
        stats = uiData,
        leaderboard = leaderboard
    })
end)

RegisterCommand('mercuryhelp', function(source, args, rawCommand)
    lib.notify({
        title = Config.ServerName .. ' Redzone Commands',
        description = '/rzlb - View leaderboards\n/' .. Config.WeaponRestrictions.command .. ' - Settings\n/' .. Config.Teleport.command .. ' - Teleport',
        type = 'inform',
        duration = 8000
    })
end, false)

RegisterCommand('rzclose', function(source, args, rawCommand)
    uiVisible = false
    SetNuiFocus(false, false)
    SendNUIMessage({ type = 'hideUI' })
    lib.notify({
        title = Config.ServerName .. ' Redzone',
        description = 'UI hidden',
        type = 'success',
        duration = 2000
    })
end, false)

RegisterCommand(Config.WeaponRestrictions.command, function(source, args, rawCommand)
    TriggerServerEvent('redzone:checkPermission')
end, false)

RegisterNetEvent('redzone:permissionResult')
AddEventHandler('redzone:permissionResult', function(hasPermission)
    if not hasPermission then
        lib.notify({
            title = Config.ServerName .. ' Redzone',
            description = "You don't have permission!",
            type = 'error',
            duration = 3000
        })
        return
    end
    
    local currentStatus = redzoneSettings.semiAutoOnly and "🟢 Enabled" or "🔴 Disabled"
    
    lib.registerContext({
        id = 'redzone_menu',
        title = '🔫 ' .. Config.ServerName .. ' Redzone Settings',
        options = {
            {
                title = 'Semi-Automatic Only Mode',
                description = 'Current Status: ' .. currentStatus,
                icon = redzoneSettings.semiAutoOnly and 'fa-solid fa-toggle-on' or 'fa-solid fa-toggle-off',
                onSelect = function()
                    local newValue = not redzoneSettings.semiAutoOnly
                    redzoneSettings.semiAutoOnly = newValue
                    TriggerServerEvent('redzone:updateSetting', 'semiAutoOnly', newValue)
                    
                    lib.notify({
                        title = Config.ServerName .. ' Redzone',
                        description = 'Semi-Auto Mode: ' .. (newValue and "Enabled" or "Disabled"),
                        type = newValue and 'success' or 'inform',
                        duration = 3000
                    })
                    
                    Wait(500)
                    ExecuteCommand(Config.WeaponRestrictions.command)
                end
            },
            {
                title = 'Close Menu',
                icon = 'fa-solid fa-times',
                onSelect = function()
                    lib.hideContext()
                end
            }
        }
    })
    
    lib.showContext('redzone_menu')
end)