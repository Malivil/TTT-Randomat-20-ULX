-- Only execute the following code if it's a terrortown gamemode
if GetConVar("gamemode"):GetString() ~= "terrortown" then return end

local hook = hook
local ipairs = ipairs
local math = math
local pairs = pairs
local table = table
local util = util

local TableHasValue = table.HasValue
local TableInsert = table.insert
local MathRound = math.Round

util.AddNetworkString("RDMTULXEventsTransfer_Request")
util.AddNetworkString("RDMTULXEventsTransfer_Part")
util.AddNetworkString("RDMTULXEventsTransfer_Complete")

local replicationPrefix = "rep_"
local function ReplicationExists(cvar)
    return ConVarExists(replicationPrefix .. cvar)
end

local commands = {}
local function init()
    TableInsert(commands, "ttt_randomat_auto")
    TableInsert(commands, "ttt_randomat_auto_min_rounds")
    TableInsert(commands, "ttt_randomat_auto_chance")
    TableInsert(commands, "ttt_randomat_auto_silent")
    TableInsert(commands, "ttt_randomat_auto_choose")
    TableInsert(commands, "ttt_randomat_chooseevent")
    TableInsert(commands, "ttt_randomat_rebuyable")
    TableInsert(commands, "ttt_randomat_event_weight")
    TableInsert(commands, "ttt_randomat_event_hint")
    TableInsert(commands, "ttt_randomat_event_hint_chat")
    TableInsert(commands, "ttt_randomat_event_hint_chat_secret")
    TableInsert(commands, "ttt_randomat_event_history")
    TableInsert(commands, "ttt_randomat_allow_client_list")
    TableInsert(commands, "ttt_randomat_always_silently_trigger")

    for _, v in ipairs(commands) do
        if ConVarExists(v) and not ReplicationExists(v) then
            ULib.replicatedWritableCvar(v, replicationPrefix .. v, GetConVar(v):GetString(), false, false, "xgui_gmsettings")
        end
    end
end

local function MinimizeConVarData(data)
    return {
        c = data.cmd,
        d = data.dsc
    }
end

local function MinimizeNumberConVarData(data)
    local min = MinimizeConVarData(data)
    if data.dcm then
        min.e = data.dcm
    end
    if data.min then
        min.m = MathRound(data.min, min.e)
    end
    if data.max then
        min.x = MathRound(data.max, min.e)
    end
    return min
end

local events = {}

local function BuildRandomatULXData()
    events = {}
    commands = {}

    init()

    for _, v in pairs(Randomat.Events) do
        local convar = "ttt_randomat_" .. v.id
        if not TableHasValue(commands, convar) then
            local sliders, checks, textboxes, layout
            if v.GetConVars then
                sliders, checks, textboxes, layout = v:GetConVars()
            end

            local positions = {}
            local groups = {}
            if type(layout) == "table" then
                for key, layoutData in pairs(layout) do
                    if type(layoutData) == "table" then
                        for k, item in pairs(layoutData.items or {}) do
                            if type(k) == "number" then
                                positions[item] = k
                                groups[item] = key
                            else
                                positions[k] = item
                                groups[k] = key
                            end
                        end
                    else
                        positions[key] = layoutData
                    end
                end
            end

            local data = {}
            -- Only save the properties that are being used
            local title = Randomat.GetEventTitle and Randomat:GetEventTitle(v, true) or v.Title
            local altTitle = Randomat.GetEventAltTitle and Randomat:GetEventAltTitle(v) or v.AltTitle
            if title and #title > 0 and title ~= altTitle then
                data.n = title
            end
            if altTitle and #altTitle > 0 then
                data.an = altTitle
            end
            if v.ExtDescription and #v.ExtDescription > 0 then
                data.d = v.ExtDescription
            else
                local description = Randomat.GetEventDescription and Randomat:GetEventDescription(v) or v.Description
                if description and #description > 0 then
                    data.d = description
                end
            end
            if type(v.Categories) == "table" and #v.Categories > 0 then
                data.ct = v.Categories
            end

            -- Prep for ordered list
            local allEntries = {}
            local groupOrder = {}
            local insertionIndex = 1

            local function GetGroup(groupName)
                if not groupOrder[groupName] then
                    local groupConfig = (type(layout) == "table" and type(layout[groupName]) == "table" and layout[groupName]) or {}

                    local isCollapsible = groupConfig.collapsible and groupConfig.collapsible or false
                    local isExpanded = groupConfig.expanded and groupConfig.expanded or false

                    groupOrder[groupName] = {
                        type = "group",
                        name = groupName,
                        collapsible = isCollapsible,
                        expanded = isExpanded,
                        pos = groupConfig.pos,
                        children = {},
                        -- idx as a fallback for sorting
                        idx = insertionIndex
                    }
                    insertionIndex = insertionIndex + 1
                    TableInsert(allEntries, groupOrder[groupName])
                end
                return groupOrder[groupName]
            end

            -- Process Sliders
            if sliders and #sliders > 0 then
                data.s = {}
                for _, s in ipairs(sliders) do
                    local min_data = MinimizeNumberConVarData(s)
                    TableInsert(data.s, min_data)

                    local node = { sort_type = 1, type = "s", data = min_data, pos = s.pos or positions[s.cmd], idx = insertionIndex }
                    insertionIndex = insertionIndex + 1

                    local group = s.grp or groups[s.cmd]
                    if group then
                        TableInsert(GetGroup(group).children, node)
                    else
                        TableInsert(allEntries, node)
                    end

                    local cmd = "randomat_" .. v.id .. "_" .. s.cmd
                    if ConVarExists(cmd) then
                        TableInsert(commands, cmd)
                        if not ReplicationExists(cmd) then
                            ULib.replicatedWritableCvar(cmd, replicationPrefix .. cmd, GetConVar(cmd):GetString(), false, false, "xgui_gmsettings")
                        end
                    end
                end
            end

            -- Process Checkboxes
            if checks and #checks > 0 then
                data.c = {}
                for _, c in ipairs(checks) do
                    local min_data = MinimizeConVarData(c)
                    TableInsert(data.c, min_data)

                    local node = { sort_type = 2, type = "c", data = min_data, pos = c.pos or positions[c.cmd], idx = insertionIndex }
                    insertionIndex = insertionIndex + 1

                    local group = c.grp or groups[c.cmd]
                    if group then
                        TableInsert(GetGroup(group).children, node)
                    else
                        TableInsert(allEntries, node)
                    end

                    local cmd = "randomat_" .. v.id .. "_" .. c.cmd
                    if ConVarExists(cmd) then
                        TableInsert(commands, cmd)
                        if not ReplicationExists(cmd) then
                            ULib.replicatedWritableCvar(cmd, replicationPrefix .. cmd, GetConVar(cmd):GetString(), false, false, "xgui_gmsettings")
                        end
                    end
                end
            end

            -- Process Textboxes
            if textboxes and #textboxes > 0 then
                data.t = {}
                for _, t in ipairs(textboxes) do
                    local min_data = MinimizeConVarData(t)
                    TableInsert(data.t, min_data)

                    local node = { sort_type = 3, type = "t", data = min_data, pos = t.pos or positions[t.cmd], idx = insertionIndex }
                    insertionIndex = insertionIndex + 1

                    local group = t.grp or groups[t.cmd]
                    if group then
                        TableInsert(GetGroup(group).children, node)
                    else
                        TableInsert(allEntries, node)
                    end

                    local cmd = "randomat_" .. v.id .. "_" .. t.cmd
                    if ConVarExists(cmd) then
                        TableInsert(commands, cmd)
                        if not ReplicationExists(cmd) then
                            ULib.replicatedWritableCvar(cmd, replicationPrefix .. cmd, GetConVar(cmd):GetString(), false, false, "xgui_gmsettings")
                        end
                    end
                end
            end

            -- Sort entries within groups
            for _, grp in pairs(groupOrder) do
                if #grp.children > 0 then
                    table.sort(grp.children, function(a, b)
                        if a.pos and b.pos then
                            if a.pos == b.pos then return a.idx < b.idx end
                            return a.pos < b.pos
                        end
                        if a.pos then return true end
                        if b.pos then return false end
                        if a.sort_type == b.sort_type then return a.idx < b.idx end
                        return a.sort_type < b.sort_type
                    end)
                end
            end

            -- Sort top-level bits (i.e. groups and standalone cvars)
            if #allEntries > 0 then
                table.sort(allEntries, function(a, b)
                    -- Anything without a specified position goes last
                    local posA = a.pos or 99
                    local posB = b.pos or 99

                    if posA ~= posB then
                        return posA < posB
                    end

                    -- Use insertion order if there's a tie
                    return a.idx < b.idx
                end)

                -- Stick in a nice minimized table to pass through to ULX
                data.ordered = {}
                for _, item in ipairs(allEntries) do
                    if item.type == "group" then
                        local min_children = {}
                        for _, child in ipairs(item.children) do
                            TableInsert(min_children, { t = child.type, md = child.data })
                        end
                        TableInsert(data.ordered, {
                            t = "grp",
                            n = item.name,
                            cb = item.collapsible and item.collapsible or false,
                            ex = item.expanded and item.collapsible or false,
                            ch = min_children
                        })
                    else
                        TableInsert(data.ordered, { t = item.type, md = item.data })
                    end
                end
            end

            if ConVarExists(convar) then
                TableInsert(commands, convar)
                if not ReplicationExists(convar) then
                    ULib.replicatedWritableCvar(convar, replicationPrefix .. convar, GetConVar(convar):GetString(), false, false, "xgui_gmsettings")
                end
            end

            local min_players = convar .. "_min_players"
            if ConVarExists(min_players) then
                TableInsert(commands, min_players)

                local min_cvar = GetConVar(min_players)
                data.mp = {
                    m = min_cvar:GetMin(),
                    x = min_cvar:GetMax()
                }

                if not ReplicationExists(min_players) then
                    ULib.replicatedWritableCvar(min_players, replicationPrefix .. min_players, min_cvar:GetString(), false, false, "xgui_gmsettings")
                end
            end

            local weight = convar .. "_weight"
            if ConVarExists(weight) then
                TableInsert(commands, weight)
                if not ReplicationExists(weight) then
                    ULib.replicatedWritableCvar(weight, replicationPrefix .. weight, GetConVar(weight):GetString(), false, false, "xgui_gmsettings")
                end
            end

            events[v.id] = data
        end
    end
end

hook.Add("Initialize", "InitRandomatULXEventTransfer", BuildRandomatULXData)

net.Receive("RDMTULXEventsTransfer_Request", function(len, ply)
    BuildRandomatULXData()

    local eventsJSON = util.TableToJSON(events)
    local compressedString = util.Compress(eventsJSON)
    local compressedLen = #compressedString
    timer.Simple(1, function()
        if not IsValid(ply) then return end

        print("[RANDOMAT IMPORT EVENT ULX] Transfering randomat addon tables to: " .. tostring(ply))

        local blockSize = 2560
        local offset = 1
        local idx = 1
        while (compressedLen > 0) do
            local sendSize = compressedLen
            if sendSize > blockSize then
                sendSize = blockSize
            end

            net.Start("RDMTULXEventsTransfer_Part")
                net.WriteUInt(sendSize, 16)
                net.WriteUInt(idx, 16)
                net.WriteData(string.sub(compressedString, offset, offset + sendSize))
            net.Send(ply)

            -- Move up the string
            offset = offset + sendSize
            idx = idx + 1

            -- Keep track of how much we've sent
            compressedLen = compressedLen - sendSize
        end

        -- We've sent everything, so tell the client
        net.Start("RDMTULXEventsTransfer_Complete")
        net.Send(ply)
    end)
end)

-------------------
-- Chat commands --
-------------------

local WRONG_GAMEMODE = "The current gamemode is not Trouble in Terrorist Town!"
local CATEGORY_NAME = "Randomat"

ulx.rdmt_events = {}
local function updateEventIds()
    if GAMEMODE.FolderName ~= "terrortown" then return end

    table.Empty(ulx.rdmt_events) -- Don't reassign so we don't lose our refs

    for _, e in pairs(Randomat.Events) do
        TableInsert(ulx.rdmt_events, e.Id or e.id)
    end
    table.sort(ulx.rdmt_events, function(a, b) return a < b end)
end
hook.Add(ULib.HOOK_UCLCHANGED, "ULXRandomatEventIdsUpdate", updateEventIds)
hook.Add("TTTPrepareRound", "ULXRandomatEventIdsUpdate_PrepareRound", updateEventIds)

function ulx.rdmt(calling_ply, target_event, safe)
    if GetConVar("gamemode"):GetString() ~= "terrortown" then
        ULib.tsayError(calling_ply, WRONG_GAMEMODE, true)
        return
    end

    local method = ""
    if safe then
        method = "safely "
        Randomat:SafeTriggerEvent(target_event, calling_ply, true)
    else
        Randomat:TriggerEvent(target_event, calling_ply)
    end
    ulx.fancyLogAdmin(calling_ply, false, "#A " .. method .. "started a Randomat event with an ID of #s.", target_event)
end

local rdmt = ulx.command(CATEGORY_NAME, "ulx rdmt", ulx.rdmt, "!rdmt")
rdmt:addParam { type = ULib.cmds.StringArg, completes = ulx.rdmt_events, hint = "Event ID", error = "Invalid Event ID \"%s\" specified", ULib.cmds.restrictToCompletes }
rdmt:addParam { type = ULib.cmds.BoolArg, invisible = true }
rdmt:defaultAccess(ULib.ACCESS_SUPERADMIN)
rdmt:setOpposite("ulx srdmt", { _, _, true }, "!srdmt", true)
rdmt:help("Starts a Randomat event with the given ID")

local next_round_rdmt = nil
hook.Add("TTTRandomatShouldAuto", "ULX_TTTRandomatShouldAuto", function(should_auto)
    if not next_round_rdmt then return end

    -- Save these and clear the tracking variable so if the trigger errors, it doesn't keep happening every round
    local id = next_round_rdmt.id
    local owner = next_round_rdmt.owner
    local safe = next_round_rdmt.safe
    next_round_rdmt = nil

    if safe then
        Randomat:SafeTriggerEvent(id, owner, true)
    else
        Randomat:TriggerEvent(id, owner)
    end
    return false
end)

function ulx.rdmtnr(calling_ply, target_event, safe)
    if GetConVar("gamemode"):GetString() ~= "terrortown" then
        ULib.tsayError(calling_ply, WRONG_GAMEMODE, true)
        return
    end

    next_round_rdmt = { id = target_event, owner = calling_ply }
    local method = ""
    if safe then
        method = "safely "
        next_round_rdmt.safe = safe
    end
    ulx.fancyLogAdmin(calling_ply, true, "#A scheduled a Randomat event with an ID of #s to " .. method .. "start next round.", target_event)
end

local rdmtnr = ulx.command(CATEGORY_NAME, "ulx rdmtnr", ulx.rdmtnr, "!rdmtnr")
rdmtnr:addParam { type = ULib.cmds.StringArg, completes = ulx.rdmt_events, hint = "Event ID", error = "Invalid Event ID \"%s\" specified", ULib.cmds.restrictToCompletes }
rdmtnr:addParam { type = ULib.cmds.BoolArg, invisible = true }
rdmtnr:defaultAccess(ULib.ACCESS_SUPERADMIN)
rdmtnr:setOpposite("ulx srdmtnr", { _, _, true }, "!srdmtnr", true)
rdmtnr:help("Starts a Randomat event with the given ID next round")

function ulx.clearnr(calling_ply)
    if GetConVar("gamemode"):GetString() ~= "terrortown" then
        ULib.tsayError(calling_ply, WRONG_GAMEMODE, true)
        return
    end

    if next_round_rdmt == nil then
        ULib.tsayError(calling_ply, "No event is scheduled for the next round!", true)
    else
        ulx.fancyLogAdmin(calling_ply, true, "#A has unscheduled a Randomat event with an ID of #s.", next_round_rdmt.id)
    end
end

local clearnr = ulx.command(CATEGORY_NAME, "ulx clearnr", ulx.clearnr, "!clearnr")
clearnr:defaultAccess(ULib.ACCESS_SUPERADMIN)
clearnr:help("Clears the scheduled Randomat event if there is one")

function ulx.clearevent(calling_ply, target_event)
    if GetConVar("gamemode"):GetString() ~= "terrortown" then
        ULib.tsayError(calling_ply, WRONG_GAMEMODE, true)
        return
    end

    Randomat:EndActiveEvent(target_event)
    ulx.fancyLogAdmin(calling_ply, false, "#A stopped a Randomat event with an ID of #s.", target_event)
end

local clearevent = ulx.command(CATEGORY_NAME, "ulx clearevent", ulx.clearevent, "!clearevent")
clearevent:addParam { type = ULib.cmds.StringArg, hint = "Event ID" }
clearevent:defaultAccess(ULib.ACCESS_SUPERADMIN)
clearevent:setOpposite("ulx stopevent", {}, "!stopevent", true)
clearevent:help("Stops a Randomat event with the given ID")

function ulx.clearevents(calling_ply)
    if GetConVar("gamemode"):GetString() ~= "terrortown" then
        ULib.tsayError(calling_ply, WRONG_GAMEMODE, true)
        return
    end

    Randomat:EndActiveEvents()
    ulx.fancyLogAdmin(calling_ply, false, "#A stopped all active Randomat events.")
end

local clearevents = ulx.command(CATEGORY_NAME, "ulx clearevents", ulx.clearevents, "!clearevents")
clearevents:defaultAccess(ULib.ACCESS_SUPERADMIN)
clearevents:setOpposite("ulx stopevents", {}, "!stopevents", true)
clearevents:help("Stops all active Randomat events")

-------------
-- Buttons --
-------------

util.AddNetworkString("rdmtdisableall")
util.AddNetworkString("rdmtenableall")
util.AddNetworkString("rdmtclear")
util.AddNetworkString("rdmtreset")
util.AddNetworkString("rdmtrandom")
util.AddNetworkString("rdmtresetweights")
util.AddNetworkString("rdmtclearhistory")
util.AddNetworkString("rdmttestconditions")

net.Receive("rdmtdisableall", function()
    RunConsoleCommand("ttt_randomat_disableall")
end)

net.Receive("rdmtenableall", function()
    RunConsoleCommand("ttt_randomat_enableall")
end)

net.Receive("rdmtclear", function()
    RunConsoleCommand("ttt_randomat_clearevents")
    for _, v in pairs(player.GetAll()) do
        v:PrintMessage(HUD_PRINTTALK, "Cleared all active randomat events")
    end
end)

net.Receive("rdmtrandom", function()
    RunConsoleCommand("ttt_randomat_triggerrandom")
end)

net.Receive("rdmtresetweights", function()
    RunConsoleCommand("ttt_randomat_resetweights")
end)

net.Receive("rdmtclearhistory", function()
    RunConsoleCommand("ttt_randomat_clearhistory")
end)

net.Receive("rdmtreset", function()
    RunConsoleCommand("ttt_randomat_clearevents")
    for _, v in ipairs(commands) do
        RunConsoleCommand(v, GetConVar(v):GetDefault())
    end

    for _, v in player.Iterator() do
        v:PrintMessage(HUD_PRINTTALK, "Reset configs to default values")
    end
end)

net.Receive("rdmttestconditions", function(len, ply)
    local eventId = net.ReadString()
    local canTrigger, reason = Randomat:CanEventRun(eventId)
    if canTrigger then
        ply:PrintMessage(HUD_PRINTTALK, "The event with ID '" .. eventId .. "' can be triggered.")
    else
        ply:PrintMessage(HUD_PRINTTALK, "The event with ID '" .. eventId .. "' cannot be triggered. Reason: " .. reason)
    end
end)

xgui.addSVModule("randomat", init)