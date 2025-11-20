Config = {}

-- Server Configuration
Config.ServerName = "COC" -- Change this to your server name

-- UI Configuration
Config.UI = {
    primaryColor = "#1d44f1ff", -- Main UI color (purple by default)
    secondaryColor = "#1d44f1ff", -- Secondary UI color
    accentColor = "#3270ccff" -- Accent UI color
}

-- Redzone Configuration
Config.Redzone = {
    center = vector3(-220.7409, -2663.4043, 5.9931), -- Center of the redzone
    radius = 50.0, -- Radius in meters
    blipSprite = 84, -- Skull blip
    blipColor = 27, -- Purple color
    blipScale = 1.5,
    markerType = 1, -- Circle marker
    markerColor = {r = 128, g = 0, b = 128, a = 100}, -- Purple with transparency
    reviveTime = 10000, -- 10 seconds in milliseconds
    enabled = true,
    name = "Redzone", -- Will be prefixed with Config.ServerName
    spawnCoords = vector4(-274.7510, -2609.6299, 6.0340, 193.4189), -- Where players spawn after death (x, y, z, heading)
    spawnRadius = 1.0, -- Random spawn radius around spawnCoords
    respawnSettings = {
        health = 200, -- Health on respawn (max 200)
        armor = 0, -- Armor on respawn (0-100)
        clearInventory = false, -- Clear player inventory on death
        removeWeapons = true -- Remove weapons on respawn
    }
}

-- Leaderboard Configuration
Config.Leaderboard = {
    enabled = true, -- Enable leaderboard
    resetTime = "01", -- Monthly reset (day of month, 1-28)
    maxEntries = 10, -- Top 10 players shown
    command = "rzlb", -- Command to show leaderboard (/redzonelb)
    showInStatsUI = true, -- Include leaderboard data in the main stats UI
    trackSessionKills = true, -- Track kills since server restart
    trackPersonalBests = true, -- Track personal best streaks
    showResetTimer = true, -- Show time until next monthly reset
    categories = {
        kills = { enabled = true, label = "Most Kills", icon = "🎯" },
        deaths = { enabled = true, label = "Most Deaths", icon = "💀" },
        killStreak = { enabled = true, label = "Best Kill Streak", icon = "🔥" },
        kdr = { enabled = true, label = "Best K/D Ratio", icon = "📊" }
    },
    autoCloseTime = 45000, -- Auto-close after 45 seconds (in milliseconds)
    emergencyCommands = {
        close = "closelb", -- Manual close command
        reset = "resetui"  -- Emergency UI reset command
    }
}

-- Kill Streak Rewards Configuration
Config.KillStreakRewards = {
    enabled = true,
    rewards = {
        [3] = {type = "health", amount = 25, message = "3 Kill Streak! +25 Health"},
        [5] = {type = "armor", amount = 25, message = "5 Kill Streak! +25 Armor"},
        [7] = {type = "money", amount = 5000, message = "7 Kill Streak! +$5000"},
        [10] = {type = "both", health = 50, armor = 50, message = "10 Kill Streak! +50 Health & Armor"},
        [15] = {type = "money", amount = 15000, message = "15 Kill Streak! +$15000"},
        [20] = {type = "jackpot", health = 100, armor = 100, money = 25000, message = "20 Kill Streak! JACKPOT!"}
    }
}

-- Kill Feed Configuration
Config.KillFeed = {
    enabled = true,
    onlyInRedzone = true, -- Only show kill feed to players inside the redzone
    maxEntries = 5, -- Maximum kill feed entries shown
    displayTime = 8000, -- 8 seconds
    position = {x = 10, y = 200}, -- CSS positioning
    testCommands = {
        enabled = true, -- Enable test commands
        singleKill = "testkill", -- Command to test single kill
        multiKill = "testmultikill" -- Command to test multiple kills
    }
}

-- Database Configuration
Config.Database = {
    table = "redzone_stats"
}

-- Notification Settings
Config.Notifications = {
    type = "esx", -- Can be "esx", "mythic", "custom"
    enterZone = "You have entered the ~p~" .. Config.ServerName .. " REDZONE~s~!",
    exitZone = "You have left the ~p~" .. Config.ServerName .. " REDZONE~s~.",
    reviving = "Reviving in ~p~%s~s~ seconds...",
    revived = "You have been revived!",
    respawned = "You respawned outside the ~p~" .. Config.ServerName .. " REDZONE~s~!",
    killStreak = "Kill Streak: ~p~%s~s~"
}

-- Weapon Restrictions Configuration
Config.WeaponRestrictions = {
    enabled = true,
    settingsFile = "redzone_settings.json",
    command = "rzoptions", -- Command to open settings menu
    requiredAce = "owner_group", -- ACE permission required to access settings
    
    -- Semi-automatic only mode (can be toggled via menu)
    semiAutoOnly = {
        default = false, -- Default state when server starts
        mode = "whitelist", -- "whitelist" = only allowed weapons can be used, "blacklist" = only listed weapons are restricted
        message = {
            enabled = "~p~" .. Config.ServerName .. " Redzone~s~ is now in ~g~Semi-Automatic Only~s~ mode! Only specific weapons allowed.",
            disabled = "~p~" .. Config.ServerName .. " Redzone~s~ weapon restrictions ~r~disabled~s~. All weapons allowed."
        }
    },
    
    -- Whitelist: Only these weapons are allowed in semi-auto mode (all others are blocked)
    allowedWeapons = {
        -- Pistols
        "WEAPON_PISTOL",
        "WEAPON_PISTOL_MK2",
        "WEAPON_COMBATPISTOL",
        "WEAPON_STUNGUN",
        "WEAPON_PISTOL50",
        "WEAPON_SNSPISTOL",
        "WEAPON_SNSPISTOL_MK2",
        "WEAPON_HEAVYPISTOL",
        "WEAPON_VINTAGEPISTOL",
        "WEAPON_FLAREGUN",
        "WEAPON_MARKSMANPISTOL",
        "WEAPON_REVOLVER",
        "WEAPON_REVOLVER_MK2",
        "WEAPON_DOUBLEACTION",
        "WEAPON_CERAMICPISTOL",
        "WEAPON_NAVYREVOLVER",
        
        -- Shotguns
        "WEAPON_PUMPSHOTGUN",
        "WEAPON_PUMPSHOTGUN_MK2",
        "WEAPON_SAWNOFFSHOTGUN",
        "WEAPON_BULLPUPSHOTGUN",
        "WEAPON_MUSKET",
        "WEAPON_HEAVYSHOTGUN",
        "WEAPON_DBSHOTGUN",
        "WEAPON_COMBATSHOTGUN",
        
        -- Sniper Rifles
        "WEAPON_SNIPERRIFLE",
        "WEAPON_HEAVYSNIPER",
        "WEAPON_HEAVYSNIPER_MK2",
        "WEAPON_MARKSMANRIFLE",
        "WEAPON_MARKSMANRIFLE_MK2",
        
        -- Melee
        "WEAPON_UNARMED",
        "WEAPON_KNIFE",
        "WEAPON_NIGHTSTICK",
        "WEAPON_HAMMER",
        "WEAPON_BAT",
        "WEAPON_CROWBAR",
        "WEAPON_GOLFCLUB",
        "WEAPON_BOTTLE",
        "WEAPON_DAGGER",
        "WEAPON_HATCHET",
        "WEAPON_KNUCKLE",
        "WEAPON_MACHETE",
        "WEAPON_FLASHLIGHT",
        "WEAPON_SWITCHBLADE",
        "WEAPON_BATTLEAXE",
        "WEAPON_POOLCUE",
        "WEAPON_WRENCH",
        
        -- Throwables
        "WEAPON_GRENADE",
        "WEAPON_BZGAS",
        "WEAPON_MOLOTOV",
        "WEAPON_STICKYBOMB",
        "WEAPON_PROXMINE",
        "WEAPON_SNOWBALL",
        "WEAPON_PIPEBOMB",
        "WEAPON_BALL",
        "WEAPON_SMOKEGRENADE",
        "WEAPON_FLARE"
    }
}

-- Teleport Configuration
Config.Teleport = {
    enabled = true,
    command = "tprz", -- Command to teleport to redzone
    destination = {
        x = -274.7510,
        y = -2609.6299,
        z = 6.0149,
        heading = 326.9354
    },
    channelTime = 10000, -- 10 seconds in milliseconds
    cancelOnMovement = true,
    cancelOnDamage = true,
    notifications = {
        started = "~p~Teleporting to " .. Config.ServerName .. " Redzone~s~ in ~g~10 seconds~s~...",
        cancelled = "~r~Teleport cancelled!~s~ You moved or took damage.",
        success = "~g~Teleported~s~ to ~p~" .. Config.ServerName .. " Redzone~s~!",
        alreadyInside = "~y~You are already inside the " .. Config.ServerName .. " Redzone!"
    }
}