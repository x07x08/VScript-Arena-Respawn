local __plugName = "ArenaRes"

local ROOT = getroottable()

if (this != ROOT) {
    plugName <- __plugName
}

local plugName = null

if (this != ROOT) {
    plugName = this.plugName
} else {
    plugName = __plugName
}

local selfPlugin = {
    name = plugName,
    Enabled = false,
    CanProtect = false,
    ProtectionTime = 5.0,
    OthersDistance = 128.0,
    CollisionProtection = true,
    DamageProtection = true,
    OthersProtection = true,
    ProtPlayers = [],
    BlockPrimaryAtt = true,
    BlockPrimaryTime = 5.0,
    BlockSecondaryAtt = true,
    BlockSecondaryTime = 5.0,
    AllowSelfDamage = true,
    ProtColor = (255 << 0) | (255 << 8) | (255 << 16) | (128 << 24),
    TeleportOnDeath = true,
}

local parentFolder = "arena_respawn"
local utilsPath = parentFolder + "/" + "utils"

local utilsInfo = {}
IncludeScript(utilsPath + "/" + "base.nut", utilsInfo)

local utils = GetScriptPlugin(utilsInfo.plugName)
local spns = utilsInfo.spns
local entSPScopeStr = "::" + spns + "[" + "\"" + plugName + "\"" + "]"
local remProtStr = entSPScopeStr + "." + "RemovePlayerProtection(self, this)"
local blockAttStr = entSPScopeStr + "." + "BlockPlayerAttack(self, this)"
local safeRespStr = entSPScopeStr + "." + "SafePlayerRespawn(self)"

local utilsScripts = [
    "defines.nut",
    "functions.nut",
    "printing.nut",
]

foreach (script in utilsScripts) {
    utils.LoadUtilSubPlugin(utilsPath + "/" + script)
}

local hGameRules = Entities.FindByClassname(null, "tf_gamerules")

local m_lifeState = "m_lifeState"
local m_nRenderMode = "m_nRenderMode"
local m_clrRender = "m_clrRender"
local m_hMyWeapons = "DataMap.m_hMyWeapons"
local m_flNextPrimaryAttack = "m_flNextPrimaryAttack"
local m_flNextSecondaryAttack = "m_flNextSecondaryAttack"
local m_nGameType = "m_nGameType"
local m_iDesiredPlayerClass = "m_Shared.m_iDesiredPlayerClass"
local m_flNextRespawnWave = "m_flNextRespawnWave"

local playerCol = COLLISION_GROUP_PLAYER
local playerSolidFl = FSOLID_NOT_STANDABLE
local playerSolidT = SOLID_BBOX

local protCol = COLLISION_GROUP_DEBRIS_TRIGGER
local protSolidFl = FSOLID_NOT_STANDABLE | FSOLID_NOT_SOLID | FSOLID_CUSTOMBOXTEST
local protSolidT = SOLID_NONE

local fakeRespawnMode = false

local spTblRef = ROOT[spns]

if (plugName in spTblRef) {
    spTblRef[plugName].DisableArenaRes()
    spTblRef[plugName].DisableFakeRespawn()

    delete spTblRef[plugName]
}

selfPlugin.InitPlayer <- function(hClient) {
    local hClientScope = hClient.GetScriptScope()

    if (!(spns in hClientScope)) {
        hClientScope[spns] <- {}
    }

    local spScope = hClientScope[spns]

    //if (plugName in spScope) {
    //    return
    //}

    spScope[plugName] <- {
        SpawnTime = 0.0,
        RemProtDelay = 0.0,
        DamageProtection = false,
        CollisionProtection = false,
        InProtList = false,
        LifeStateChanged = false,
        DeathPos = null,
        DeathVel = null,
        DeathAng = null,
    }
}

selfPlugin.RemovePlayerProtection <- function(hClient, hClientScope, bForce = false) {
    if (!utils.IsValidClient(hClient)) {
        return
    }

    local spScope = hClientScope[spns][plugName]

    if (!bForce && ((Time() - spScope.SpawnTime) < spScope.RemProtDelay)) {
        return
    }

    //utils.CPrintToChat(hClient, "Removed protection")

    if (spScope.LifeStateChanged) {
        spScope.LifeStateChanged = false

        if (hClient.GetTeam() > TEAM_SPECTATOR) {
            SetPropInt(hClient, m_lifeState, LIFE_ALIVE)
        }
    }

    if (spScope.DamageProtection) {
        spScope.DamageProtection = false
    }

    if (spScope.CollisionProtection) {
        spScope.CollisionProtection = false

        if (utils.IsPlayerAlive(hClient)) {
            hClient.SetCollisionGroup(playerCol)
            hClient.SetSolidFlags(playerSolidFl)
            hClient.SetSolid(playerSolidT)
        }
    }

    if (spScope.InProtList) {
        spScope.InProtList = false

        local index = selfPlugin.ProtPlayers.find(hClient)

        if (index != null) {
            selfPlugin.ProtPlayers.remove(index)
        }

        SetPropInt(hClient, m_nRenderMode, kRenderNormal)
        SetPropInt(hClient, m_clrRender, -1)
    }
}

selfPlugin.DeinitPlayer <- function(hClient) {
    local hClientScope = hClient.GetScriptScope()

    if (!(spns in hClientScope)) {
        return
    }

    local spScope = hClientScope[spns]

    if (!(plugName in spScope)) {
        return
    }

    selfPlugin.RemovePlayerProtection(hClient, hClientScope, true)
    selfPlugin.AllowPlayerAttack(hClient, hClientScope)

    spScope = spScope[plugName]
    spScope.SpawnTime = 0.0
    spScope.RemProtDelay = 0.0
    spScope.DamageProtection = false
    spScope.CollisionProtection = false
    spScope.InProtList = false
    spScope.LifeStateChanged = false
    spScope.DeathPos = null
    spScope.DeathVel = null
    spScope.DeathAng = null
}

selfPlugin.InitPlayers <- function() {
    local hClient

    for (local iIndex = 1; iIndex <= MAX_PLAYERS; iIndex++) {
        hClient = PlayerInstanceFromIndex(iIndex)

        if (hClient == null) {
            continue
        }

        if (!hClient.ValidateScriptScope()) {
            // Maybe disable and / or warn?

            continue
        }

        selfPlugin.InitPlayer(hClient)
    }
}

selfPlugin.DeinitPlayers <- function() {
    local hClient

    for (local iIndex = 1; iIndex <= MAX_PLAYERS; iIndex++) {
        hClient = PlayerInstanceFromIndex(iIndex)

        if (hClient == null) {
            continue
        }

        if (!hClient.ValidateScriptScope()) {
            continue
        }

        selfPlugin.DeinitPlayer(hClient)
    }

    selfPlugin.ProtPlayers.clear()
}

selfPlugin.ProtectPlayer <- function(hClient, hClientScope) {
    local spScope = hClientScope[spns][plugName]

    //utils.CPrintToChat(hClient, "Protected")

    if (selfPlugin.DamageProtection) {
        spScope.DamageProtection = true
    }

    if (selfPlugin.CollisionProtection) {
        spScope.CollisionProtection = true

        hClient.SetCollisionGroup(protCol)
        hClient.SetSolidFlags(protSolidFl)
        hClient.SetSolid(protSolidT)
    }

    if ((spScope.DamageProtection || spScope.CollisionProtection) &&
        !spScope.InProtList) {
        spScope.InProtList = true

        selfPlugin.ProtPlayers.append(hClient)

        SetPropInt(hClient, m_nRenderMode, kRenderTransColor)
        SetPropInt(hClient, m_clrRender, selfPlugin.ProtColor)
    }

    if (fakeRespawnMode && !spScope.LifeStateChanged && (spScope.DeathPos != null)) {
        spScope.LifeStateChanged = true

        SetPropInt(hClient, m_lifeState, LIFE_DEAD)

        if (selfPlugin.TeleportOnDeath) {
            hClient.Teleport(
                true, spScope.DeathPos,
                false, QAngle(),
                true, spScope.DeathVel
            )
            hClient.SnapEyeAngles(spScope.DeathAng)
        }

        spScope.DeathPos = null
        spScope.DeathAng = null
        spScope.DeathVel = null
    }
}

selfPlugin.BlockPlayerAttack <- function(hClient, hClientScope) {
    local spScope = hClientScope[spns][plugName]

    local hWeapon = null

    for (local iSlot = 0; iSlot < 5; iSlot++) {
        hWeapon = GetPropEntityArray(hClient, m_hMyWeapons, iSlot)

        if (selfPlugin.BlockPrimaryAtt) {
            SetPropFloat(
                hWeapon,
                m_flNextPrimaryAttack,
                spScope.SpawnTime + selfPlugin.BlockPrimaryTime
            )
        }

        if (selfPlugin.BlockSecondaryAtt) {
            SetPropFloat(
                hWeapon,
                m_flNextSecondaryAttack,
                spScope.SpawnTime + selfPlugin.BlockSecondaryTime
            )
        }
    }
}

selfPlugin.AllowPlayerAttack <- function(hClient, hClientScope) {
    local cT = Time()
    local spScope = hClientScope[spns][plugName]

    local hWeapon = null

    for (local iSlot = 0; iSlot < 5; iSlot++) {
        hWeapon = GetPropEntityArray(hClient, m_hMyWeapons, iSlot)

        if (selfPlugin.BlockPrimaryAtt) {
            SetPropFloat(
                hWeapon,
                m_flNextPrimaryAttack,
                cT
            )
        }

        if (selfPlugin.BlockSecondaryAtt) {
            SetPropFloat(
                hWeapon,
                m_flNextSecondaryAttack,
                cT
            )
        }
    }
}

selfPlugin.OnPlayerSpawn <- function(hParams) {
    if (!selfPlugin.Enabled) {
        return
    }

    local hClient = GetPlayerFromUserID(hParams.userid)

    if (hParams.team == TF_TEAM_UNASSIGNED) {
        if (!hClient.ValidateScriptScope()) {
            return
        }

        selfPlugin.InitPlayer(hClient)
    }

    if (!utils.IsPlayerAlive(hClient)) {
        return
    }

    local hClientScope = hClient.GetScriptScope()
    local spScope = hClientScope[spns][plugName]

    spScope.SpawnTime = Time()
    spScope.RemProtDelay = selfPlugin.ProtectionTime

    if (!selfPlugin.CanProtect || (selfPlugin.ProtectionTime < 0.0)) {
        return
    }

    selfPlugin.ProtectPlayer(hClient, hClientScope)

    DoEntFire(
        "!self",
        "RunScriptCode",
        remProtStr,
        selfPlugin.ProtectionTime,
        null,
        hClient
    )

    if (selfPlugin.BlockPrimaryAtt || selfPlugin.BlockSecondaryAtt) {
        selfPlugin.BlockPlayerAttack(hClient, hClientScope)
    }
}

selfPlugin.OnRoundStart <- function(hParams) {
    if (!selfPlugin.Enabled) {
        return
    }

    selfPlugin.CanProtect = false
}

selfPlugin.OnSetupFinished <- function(hParams) {
    if (!selfPlugin.Enabled) {
        return
    }

    selfPlugin.CanProtect = true
}

selfPlugin.OnRoundEnd <- function(hParams) {
    if (!selfPlugin.Enabled) {
        return
    }

    selfPlugin.CanProtect = false
}

local prevGameMode = null

selfPlugin.EnableArenaRes <- function() {
    if (selfPlugin.Enabled) {
        return
    }

    selfPlugin.Enabled = true

    local isArena = IsInArenaMode()
    local iRoundRunning = GR_STATE_RND_RUNNING
    local iRoundState = GetRoundState()

    if (isArena && (iRoundState == GR_STATE_STALEMATE)) {
        iRoundRunning = GR_STATE_STALEMATE
    }

    selfPlugin.CanProtect = (iRoundState == iRoundRunning) ? true : false
    selfPlugin.InitPlayers()

    // Technically arena is active and will be disabled

    prevGameMode = GetPropInt(hGameRules, m_nGameType)

    if (prevGameMode == TF_GAMETYPE_ARENA) {
        SetPropInt(hGameRules, m_nGameType, TF_GAMETYPE_UNKNOWN)
    }
}

selfPlugin.DisableArenaRes <- function() {
    if (!selfPlugin.Enabled) {
        return
    }

    selfPlugin.Enabled = false
    selfPlugin.CanProtect = false
    selfPlugin.DeinitPlayers()

    if (prevGameMode == TF_GAMETYPE_ARENA) {
        SetPropInt(hGameRules, m_nGameType, prevGameMode)
    }
}

selfPlugin.SafePlayerRespawn <- function(hClient) {
    if (utils.IsValidClientEx(hClient, true) ||
        (GetPropInt(hClient, m_iDesiredPlayerClass) <= TF_CLASS_UNDEFINED) ||
        (hClient.GetTeam() <= TEAM_SPECTATOR)) {
        return
    }

    hClient.ForceRespawn()
}

selfPlugin.EnableFakeRespawn <- function() {
    if (fakeRespawnMode) {
        return
    }

    fakeRespawnMode = true

    Convars.SetValue("mp_respawnwavetime", "999999")

    local hClient

    for (local iIndex = 1; iIndex <= MAX_PLAYERS; iIndex++) {
        hClient = PlayerInstanceFromIndex(iIndex)

        if (hClient == null) {
            continue
        }

        selfPlugin.SafePlayerRespawn(hClient)
        SetPropFloatArray(
            hGameRules,
            m_flNextRespawnWave,
            Time(),
            iIndex
        )
    }
}

selfPlugin.DisableFakeRespawn <- function() {
    if (!fakeRespawnMode) {
        return
    }

    fakeRespawnMode = false

    Convars.SetValue("mp_respawnwavetime", "10")

    local hClient

    for (local iIndex = 1; iIndex <= MAX_PLAYERS; iIndex++) {
        hClient = PlayerInstanceFromIndex(iIndex)

        if (hClient == null) {
            continue
        }

        selfPlugin.SafePlayerRespawn(hClient)
        SetPropFloatArray(
            hGameRules,
            m_flNextRespawnWave,
            Time(),
            iIndex
        )
    }
}

selfPlugin.EnableArenaRes()

selfPlugin.OnTakeDamage <- function(hParams) {
    if (!selfPlugin.Enabled) {
        return
    }

    local hVictim = hParams.const_entity
    local hAttacker = hParams.attacker
    local hVictimScope = hVictim.GetScriptScope()

    if (!(spns in hVictimScope)) {
        // Somehow this can happen

        return
    }

    local spScope = hVictimScope[spns][plugName]

    if (selfPlugin.DamageProtection) {
        if (spScope.DamageProtection) {
            if (selfPlugin.AllowSelfDamage) {
                if (hAttacker == hVictim) {
                    return
                }
            }

            hParams.damage = 0

            return
        }
    }

    if (selfPlugin.OthersProtection) {
        if (hAttacker != null) {
            local hAttackerScope = hAttacker.GetScriptScope()

            if (spns in hAttackerScope) {
                local attackerSPScope = hAttackerScope[spns][plugName]

                if (attackerSPScope.DamageProtection ||
                    attackerSPScope.CollisionProtection) {
                    hParams.damage = 0

                    return
                }
            }
        }
    }

    if (selfPlugin.OthersDistance > 0.0) {
        local protDist

        foreach (hProtected in selfPlugin.ProtPlayers) {
            if (hProtected == hVictim) {
                continue
            }

            protDist = (hProtected.GetOrigin() - hVictim.GetOrigin()).Length()

            if (protDist <= selfPlugin.OthersDistance) {
                hParams.damage = 0

                return //break
            }
        }
    }
}

selfPlugin.OnClientDisconnect <- function(hParams) {
    local hClient = GetPlayerFromUserID(hParams.userid)

    if (hClient == null) {
        return
    }

    local hClientScope = hClient.GetScriptScope()

    if ((hClientScope == null) || !(spns in hClientScope)) {
        return
    }

    local spScope = hClientScope[spns][plugName]

    if (spScope.InProtList) {
        spScope.InProtList = false

        local index = selfPlugin.ProtPlayers.find(hClient)

        if (index != null) {
            selfPlugin.ProtPlayers.remove(index)
        }
    }
}

selfPlugin.OnPlayerDeath <- function(hParams) {
    if (!selfPlugin.Enabled) {
        return
    }

    local hClient = GetPlayerFromUserID(hParams.userid)
    local hClientScope = hClient.GetScriptScope()
    local spScope = hClientScope[spns][plugName]

    if (!fakeRespawnMode) {
        return
    }

    spScope.DeathPos = hClient.GetOrigin()
    spScope.DeathVel = hClient.GetAbsVelocity()
    spScope.DeathAng = hClient.EyeAngles()

    DoEntFire(
        "!self",
        "RunScriptCode",
        safeRespStr,
        0,
        null,
        hClient
    )
}

selfPlugin.OnPlayerClass <- function(hParams) {
    if (!selfPlugin.Enabled) {
        return
    }

    local hClient = GetPlayerFromUserID(hParams.userid)
    local hClientScope = hClient.GetScriptScope()
    local spScope = hClientScope[spns][plugName]

    if (!fakeRespawnMode) {
        return
    }

    DoEntFire(
        "!self",
        "RunScriptCode",
        safeRespStr,
        0,
        null,
        hClient
    )
}

selfPlugin.OnGameEvent_player_spawn <- selfPlugin.OnPlayerSpawn
selfPlugin.OnGameEvent_teamplay_round_start <- selfPlugin.OnRoundStart
selfPlugin.OnGameEvent_teamplay_round_active <- selfPlugin.OnSetupFinished
selfPlugin.OnGameEvent_arena_round_start <- selfPlugin.OnSetupFinished
selfPlugin.OnGameEvent_teamplay_round_win <- selfPlugin.OnRoundEnd
selfPlugin.OnGameEvent_player_disconnect <- selfPlugin.OnClientDisconnect
selfPlugin.OnGameEvent_player_death <- selfPlugin.OnPlayerDeath
selfPlugin.OnGameEvent_player_changeclass <- selfPlugin.OnPlayerClass
selfPlugin.OnGameEvent_player_team <- selfPlugin.OnPlayerClass

selfPlugin.OnScriptHook_OnTakeDamage <- selfPlugin.OnTakeDamage

spTblRef[plugName] <- selfPlugin

__CollectGameEventCallbacks(selfPlugin)
