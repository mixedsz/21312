local uiState = {
    leaderboardOpen = false,
    killFeedEntries = {},
    redzoneIndicator = false,
    reviveTimer = false
}

CreateThread(function()
    local maxAttempts = 200
    local attempt = 0
    
    repeat
        Wait(50)
        attempt = attempt + 1
        
        if Config and type(Config) == 'table' then
            break
        end
        
        if attempt % 20 == 0 then
        end
    until attempt >= maxAttempts
    
    Wait(500)
    
    local safeConfig = {}
    if Config and type(Config) == 'table' then
        safeConfig = {
            killFeed = (Config.KillFeed and type(Config.KillFeed) == 'table') and Config.KillFeed or {},
            redzone = (Config.Redzone and type(Config.Redzone) == 'table') and Config.Redzone or {}
        }
    else
        safeConfig = {
            killFeed = {},
            redzone = {}
        }
    end
    
    SendNUIMessage({
        type = 'init',
        config = safeConfig
    })
end)

function ToggleRedzoneIndicator(show)
    uiState.redzoneIndicator = show
    SendNUIMessage({
        type = 'toggleRedzone',
        show = show
    })
end

function UpdateKillFeed(killData)
    table.insert(uiState.killFeedEntries, 1, killData)
    
    local maxEntries = Config and Config.KillFeed and Config.KillFeed.maxEntries or 5
    if #uiState.killFeedEntries > maxEntries then
        table.remove(uiState.killFeedEntries, #uiState.killFeedEntries)
    end
    
    SendNUIMessage({
        type = 'updateKillFeed',
        entries = uiState.killFeedEntries
    })
    
    local displayTime = Config and Config.KillFeed and Config.KillFeed.displayTime or 5000
    SetTimeout(displayTime, function()
        for i, entry in ipairs(uiState.killFeedEntries) do
            if entry.timestamp == killData.timestamp then
                table.remove(uiState.killFeedEntries, i)
                SendNUIMessage({
                    type = 'updateKillFeed',
                    entries = uiState.killFeedEntries
                })
                break
            end
        end
    end)
end

function ToggleLeaderboard(show, data)
    uiState.leaderboardOpen = show
    
    if show then
        SendNUIMessage({
            type = 'showLeaderboard',
            data = data or {}
        })
        SetNuiFocus(true, true)
    else
        SendNUIMessage({type = 'hideLeaderboard'})
        SetNuiFocus(false, false)
    end
end

function ShowReviveTimer(time)
    uiState.reviveTimer = true
    SendNUIMessage({
        type = 'showReviveTimer',
        time = time
    })
end

function HideReviveTimer()
    uiState.reviveTimer = false
    SendNUIMessage({type = 'hideReviveTimer'})
end

function UpdateReviveTimer(time)
    if uiState.reviveTimer then
        SendNUIMessage({
            type = 'updateReviveTimer',
            time = time
        })
    end
end

function ShowKillStreakNotification(streak, reward)
    SendNUIMessage({
        type = 'showKillStreak',
        streak = streak,
        reward = reward
    })
end

function CleanupUI()
    uiState = {
        leaderboardOpen = false,
        killFeedEntries = {},
        redzoneIndicator = false,
        reviveTimer = false
    }
    
    SendNUIMessage({type = 'cleanup'})
    SetNuiFocus(false, false)
end

exports('ToggleRedzoneIndicator', ToggleRedzoneIndicator)
exports('UpdateKillFeed', UpdateKillFeed)
exports('ToggleLeaderboard', ToggleLeaderboard)
exports('ShowReviveTimer', ShowReviveTimer)
exports('HideReviveTimer', HideReviveTimer)
exports('UpdateReviveTimer', UpdateReviveTimer)
exports('ShowKillStreakNotification', ShowKillStreakNotification)
exports('CleanupUI', CleanupUI)