-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2022-2026 ESX Framework

local config = Config.Reports
local ready = false
local creating = {}

local categories <const> = { general = true, player = true, bug = true, other = true }
local statuses <const> = { active = true, open = true, claimed = true, resolved = true, all = true }

local createLimiter = xLib.rateLimiter({ capacity = 1, refill = 1, interval = math.max(1000, config.CooldownMs) })
local requestLimiter = xLib.rateLimiter({ capacity = 4, refill = 4, interval = 1000 })
local listLimiter = xLib.rateLimiter({ capacity = 5, refill = 5, interval = 1000 })

local pageSize = math.max(1, math.min(50, math.floor(tonumber(config.PageSize) or 25)))
local maxDbRequests = math.max(2, math.floor(tonumber(config.MaxConcurrentDbRequests) or 16))
local reservedWriteSlots = math.max(1, math.min(maxDbRequests - 1, math.floor(tonumber(config.ReservedWriteSlots) or 4)))
local readRate = math.max(1, math.floor(tonumber(config.GlobalReadRate) or 80))
local writeRate = math.max(1, math.floor(tonumber(config.GlobalWriteRate) or 40))
local readBudget = xLib.rateLimiter({ capacity = readRate, refill = readRate, interval = 1000 })
local writeBudget = xLib.rateLimiter({ capacity = writeRate, refill = writeRate, interval = 1000 })
local dbRequests, dbReads = 0, 0

local recentAttempts, recentCount, nextPrune = {}, 0, 0
local recentTtl = math.max(120, math.ceil(config.CooldownMs / 1000) + 60)

local function fail(key)
    return { success = false, err = Helpers.getTranslation(key) }
end

local function withDatabase(isWrite, handler)
    if dbRequests >= maxDbRequests or (not isWrite and dbReads >= maxDbRequests - reservedWriteSlots) then
        return fail('reports_busy')
    end

    local budget = isWrite and writeBudget or readBudget

    if not budget:consume('reports') then
        return fail('reports_busy')
    end

    dbRequests = dbRequests + 1

    if not isWrite then
        dbReads = dbReads + 1
    end

    local ok, response = pcall(handler)
    dbRequests = dbRequests - 1

    if not isWrite then
        dbReads = dbReads - 1
    end

    if not ok then
        print(('[esx-adminmenu] Report database request failed: %s'):format(tostring(response)))

        return fail('reports_unavailable')
    end

    return response
end

-- A small cache of recent *attempts*, not report contents or permission state.
-- Matching confirmed retries avoid SQL. Unknown tokens after a restart/cache
-- miss still reconcile with the unique DB key; an uncertain insert is retried
-- against SQL rather than being assumed successful.
local function recentAttempt(identifier)
    local now = os.time()

    if now >= nextPrune then
        nextPrune = now + 30

        for key, entry in pairs(recentAttempts) do
            if entry.expires <= now then
                recentAttempts[key] = nil
                recentCount = recentCount - 1
            end
        end
    end

    local entry = recentAttempts[identifier]

    if entry and entry.expires <= now then
        recentAttempts[identifier] = nil
        recentCount = recentCount - 1

        return nil
    end

    return entry
end

local function rememberAttempt(identifier, token)
    if not recentAttempt(identifier) then
        if recentCount >= 4096 then
            return nil
        end

        recentCount = recentCount + 1
    end

    local entry = { token = token, expires = os.time() + recentTtl }
    recentAttempts[identifier] = entry

    return entry
end

local function canManage(source)
    return config.Enabled and Helpers.hasPermission(source) and Helpers.hasFeaturePermission(source, 'reportManagement')
end

local function getPlayer(source)
    local player = ESX.GetPlayerFromId(source)

    if not player or type(player.identifier) ~= 'string' or #player.identifier == 0 or #player.identifier > 100 or not GetPlayerName(source) then
        return nil
    end

    return player
end

local function getOnline(identifier)
    local player = ESX.GetPlayerFromIdentifier(identifier)

    if player and GetPlayerName(player.source) and player.identifier == identifier then
        local current = ESX.GetPlayerFromId(player.source)

        if current and current.identifier == identifier then
            return current
        end
    end
end

local function cleanText(value, minLength, maxLength)
    if type(value) ~= 'string' or #value > maxLength * 4 then
        return nil
    end

    value = value:gsub('\r\n', '\n'):gsub('\r', '\n'):match('^%s*(.-)%s*$')

    if value:find('[%z\1-\8\11\12\14-\31\127]') then
        return nil
    end

    local length = utf8.len(value)

    if not length or length < minLength or length > maxLength then
        return nil
    end

    return value
end

local function playerName(player)
    local name = player.getName() or GetPlayerName(player.source) or 'Unknown'

    if type(name) ~= 'string' or not utf8.len(name) then
        return 'Unknown'
    end

    local boundary = utf8.offset(name, 101)

    return boundary and name:sub(1, boundary - 1) or name
end

local function positiveId(value)
    if type(value) ~= 'number' or not xLib.validation.isSafeNumber(value) or value < 1 or value > 4294967295 or value % 1 ~= 0 then
        return nil
    end

    return value
end

local function notifyStaffSources(sources, newId, newCount)
    for i = 1, #sources do
        local src = sources[i]

        if GetPlayerName(src) then
            TriggerClientEvent('esx-adminmenu:client:reportsChanged', src, newId, newCount)
        end
    end
end

local function notifyStaff(newId, newCount)
    if not config.Enabled then
        return
    end

    local permissions = Config.FeaturePermissions and Config.FeaturePermissions.reportManagement
    local allowed = Config.AllowedGroups

    if type(permissions) ~= 'table' or type(allowed) ~= 'table' then
        return
    end

    local groups = {}

    for group, enabled in pairs(permissions) do
        if type(group) == 'string' and enabled == true and allowed[group] == true then
            groups[#groups + 1] = group
        end
    end

    if #groups == 0 then
        return
    end

    if #groups == 1 then
        return notifyStaffSources(ESX.GetExtendedPlayers('group', groups[1], true), newId, newCount)
    end

    local playersByGroup = ESX.GetExtendedPlayers('group', groups, true)

    for i = 1, #groups do
        notifyStaffSources(playersByGroup[groups[i]] or {}, newId, newCount)
    end
end

local staffChangeScheduled, pendingNewId, pendingNewCount = false, nil, 0

local function queueStaffChange(newId)
    if newId then
        pendingNewId = newId
        pendingNewCount = pendingNewCount + 1
    end

    if staffChangeScheduled then
        return
    end

    staffChangeScheduled = true

    SetTimeout(math.max(250, math.floor(tonumber(config.NotifyIntervalMs) or 1000)), function()
        local id, count = pendingNewId, pendingNewCount
        staffChangeScheduled, pendingNewId, pendingNewCount = false, nil, 0
        pcall(notifyStaff, id, count)
    end)
end

local function notifyReporter(identifier, id, key)
    local player = getOnline(identifier)

    if player then
        player.showNotification(Helpers.getTranslation(key):format(id), 'info', nil, Helpers.getTranslation('reports_title'))
    end
end

if config.Enabled then
    MySQL.ready(function()
        local result = Helpers.safeQuery([[
            CREATE TABLE IF NOT EXISTS admin_reports (
                id INT UNSIGNED NOT NULL AUTO_INCREMENT,
                request_id CHAR(32) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
                reporter_identifier VARCHAR(100) NOT NULL,
                reporter_name VARCHAR(100) NOT NULL,
                category VARCHAR(20) NOT NULL,
                message TEXT NOT NULL,
                status ENUM('open', 'claimed', 'resolved') NOT NULL DEFAULT 'open',
                assignee_identifier VARCHAR(100) NULL,
                assignee_name VARCHAR(100) NULL,
                resolution TEXT NULL,
                version INT UNSIGNED NOT NULL DEFAULT 1,
                created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
                updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
                resolved_at TIMESTAMP NULL DEFAULT NULL,
                PRIMARY KEY (id),
                UNIQUE KEY uq_admin_reports_request (reporter_identifier, request_id),
                KEY idx_admin_reports_status_id (status, id),
                KEY idx_admin_reports_reporter_status (reporter_identifier, status),
                KEY idx_admin_reports_reporter_id (reporter_identifier, id),
                KEY idx_admin_reports_reporter_name (reporter_name)
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
        ]])
        local engine = result ~= nil and Helpers.safeScalar([[
            SELECT ENGINE FROM information_schema.TABLES
            WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'admin_reports'
        ]])
        ready = type(engine) == 'string' and engine:lower() == 'innodb'

        if not ready then
            print('[esx-adminmenu] Report storage unavailable; reports disabled until schema is ready.')
        end
    end)
end

Helpers.registerCallback('esx-adminmenu:server:createReport', function(source, data)
    if not config.Enabled or not ready then
        return fail('reports_unavailable')
    end

    local player = getPlayer(source)

    if not player or type(data) ~= 'table' or not categories[data.category] then
        return fail('reports_invalid')
    end

    local message = cleanText(data.message, config.MinMessageLength, config.MaxMessageLength)
    local requestId = data.requestId

    if not message or type(requestId) ~= 'string' or #requestId ~= 32 or not requestId:match('^[0-9a-f]+$') then
        return fail('reports_invalid')
    end

    local identifier = player.identifier
    local name = playerName(player)

    if not requestLimiter:consume(identifier) or creating[identifier] then
        return fail('reports_cooldown')
    end

    local recent = recentAttempt(identifier)

    if recent then
        if recent.token == requestId and recent.id then
            return { success = true, id = recent.id }
        end

        if recent.token ~= requestId and createLimiter:retryAfter(identifier) > 0 then
            return fail('reports_cooldown')
        end
    end

    creating[identifier] = true
    local response = withDatabase(true, function()
        -- A retry after a lost response returns the existing ID, not a second report.
        local existing = Helpers.safeQuery('SELECT id FROM admin_reports WHERE reporter_identifier = ? AND request_id = ? LIMIT 1', { identifier, requestId })

        if not existing then
            return fail('reports_unavailable')
        end

        if existing[1] then
            if recent and recent.token == requestId then
                recent.id = existing[1].id
            end

            return { success = true, id = existing[1].id }
        end

        if not createLimiter:consume(identifier) then
            return fail('reports_cooldown')
        end

        local attempt = rememberAttempt(identifier, requestId)
        local count = Helpers.safeScalar("SELECT COUNT(*) FROM admin_reports WHERE reporter_identifier = ? AND status IN ('open', 'claimed')", { identifier })
        count = tonumber(count)

        if not count then
            return fail('reports_unavailable')
        end

        if count >= config.MaxOpenPerPlayer then
            return fail('reports_limit')
        end

        local current = getPlayer(source)

        if not current or current.identifier ~= identifier then
            return fail('reports_invalid')
        end

        local inserted, id = pcall(MySQL.insert.await, [[
            INSERT INTO admin_reports (request_id, reporter_identifier, reporter_name, category, message)
            VALUES (?, ?, ?, ?, ?)
        ]], { requestId, identifier, name, data.category, message })

        if not inserted or not id or id < 1 then
            return fail('reports_unavailable')
        end

        if attempt then
            attempt.id = id
        end
        -- A notification failure must not change the result of a committed insert.
        pcall(queueStaffChange, id)

        return { success = true, id = id }
    end)

    creating[identifier] = nil

    return response
end)

Helpers.registerCallback('esx-adminmenu:server:listReports', function(source, data)
    if not canManage(source) then
        return fail('reports_permission')
    end

    if not ready then
        return fail('reports_unavailable')
    end

    local player = getPlayer(source)

    if not player or not listLimiter:consume(source) then
        return fail('reports_cooldown')
    end

    local identifier = player.identifier
    data = type(data) == 'table' and data or {}
    local status = data.status or 'active'

    if not statuses[status] then
        return fail('reports_invalid')
    end

    local beforeId = data.beforeId and positiveId(data.beforeId)

    if data.beforeId ~= nil and not beforeId then
        return fail('reports_invalid')
    end

    local search = data.search

    if search ~= nil and search ~= '' then
        search = cleanText(search, 1, 100)

        if not search then
            return fail('reports_invalid')
        end
    end
    -- IDs are exact; a name prefix must contain at least two characters to
    -- avoid an unrestricted prefix scan. A single-character ID is still valid.
    local searchId = search and search ~= '' and positiveId(tonumber(search:match('^#?(%d+)$'))) or nil

    if search and search ~= '' and not searchId and utf8.len(search) < 2 then
        return fail('reports_search_short')
    end

    local limit = pageSize

    return withDatabase(false, function()
        local rows

        if status == 'active' and (not search or search == '') then
            -- Fetch two independent, bounded ranges using (status, id). The
            -- global ordering now sees at most 2 * (PageSize + 1) IDs, even
            -- if millions of newer resolved rows exist. Fetch summaries only
            -- for the chosen page, not for the entire candidate history.
            local upper = beforeId or 4294967296
            local requested = limit + 1
            rows = Helpers.safeQuery([[
                SELECT r.id, r.reporter_name, r.category, LEFT(r.message, 180) AS preview,
                    r.status, r.version, UNIX_TIMESTAMP(r.created_at) AS created_at
                FROM admin_reports r
                INNER JOIN (
                    SELECT id FROM (
                        SELECT id FROM (
                            SELECT id FROM admin_reports WHERE status = 'open' AND id < ? ORDER BY id DESC LIMIT ?
                        ) AS open_page
                        UNION ALL
                        SELECT id FROM (
                            SELECT id FROM admin_reports WHERE status = 'claimed' AND id < ? ORDER BY id DESC LIMIT ?
                        ) AS claimed_page
                    ) AS candidates ORDER BY id DESC LIMIT ?
                ) AS page ON page.id = r.id
                ORDER BY r.id DESC
            ]], { upper, requested, upper, requested, requested })
        else
            local where, params = {}, {}

            if status == 'active' then
                where[#where + 1] = "status IN ('open', 'claimed')"
            elseif status ~= 'all' then
                where[#where + 1] = 'status = ?'
                params[#params + 1] = status
            end

            if beforeId then
                where[#where + 1] = 'id < ?'
                params[#params + 1] = beforeId
            end

            if search and search ~= '' then
                if searchId then
                    where[#where + 1] = 'id = ?'
                    params[#params + 1] = searchId
                else
                    where[#where + 1] = "reporter_name LIKE ? ESCAPE '!'"
                    params[#params + 1] = search:gsub('[!%%_]', '!%0') .. '%'
                end
            end

            params[#params + 1] = limit + 1
            rows = Helpers.safeQuery([[
                SELECT id, reporter_name, category, LEFT(message, 180) AS preview, status, version,
                    UNIX_TIMESTAMP(created_at) AS created_at
                FROM admin_reports
            ]] .. (#where > 0 and ' WHERE ' .. table.concat(where, ' AND ') or '') .. ' ORDER BY id DESC LIMIT ?', params)
        end

        if not rows then
            return fail('reports_unavailable')
        end

        local current = getPlayer(source)

        if not current or current.identifier ~= identifier or not canManage(source) then
            return fail('reports_permission')
        end

        local hasMore = #rows > limit

        if hasMore then
            rows[#rows] = nil
        end

        return { success = true, reports = rows, hasMore = hasMore, nextCursor = hasMore and rows[#rows].id or nil }
    end)
end)

-- Only the selected report transfers its complete text, assignment and online
-- information. Authorization and identity are checked again after the await.
Helpers.registerCallback('esx-adminmenu:server:getReportDetail', function(source, data)
    if not canManage(source) then
        return fail('reports_permission')
    end

    if not ready then
        return fail('reports_unavailable')
    end

    local player = getPlayer(source)

    if not player or not listLimiter:consume(source) then
        return fail('reports_cooldown')
    end

    local id = type(data) == 'table' and positiveId(data.id)

    if not id then
        return fail('reports_invalid')
    end

    local identifier = player.identifier

    return withDatabase(false, function()
        local rows = Helpers.safeQuery([[
            SELECT id, reporter_identifier, reporter_name, category, message, status, assignee_identifier,
                assignee_name, resolution, version, UNIX_TIMESTAMP(created_at) AS created_at,
                UNIX_TIMESTAMP(updated_at) AS updated_at, UNIX_TIMESTAMP(resolved_at) AS resolved_at
            FROM admin_reports WHERE id = ? LIMIT 1
        ]], { id })

        if not rows then
            return fail('reports_unavailable')
        end

        local current = getPlayer(source)

        if not current or current.identifier ~= identifier or not canManage(source) then
            return fail('reports_permission')
        end

        local row = rows[1]

        if not row then
            return fail('reports_conflict')
        end

        local online = getOnline(row.reporter_identifier)
        row.reporterSource = online and tonumber(online.source) or nil
        row.assignedToMe = row.assignee_identifier == identifier
        row.reporter_identifier = nil
        row.assignee_identifier = nil

        return { success = true, report = row, maxResolutionLength = config.MaxResolutionLength }
    end)
end)

-- Players can inspect ONLY their own history, including the public resolution note.
Helpers.registerCallback('esx-adminmenu:server:listMyReports', function(source, data)
    if not config.Enabled or not ready then
        return fail('reports_unavailable')
    end

    local player = getPlayer(source)

    if not player or not listLimiter:consume(source) then
        return fail('reports_cooldown')
    end

    local identifier = player.identifier
    data = type(data) == 'table' and data or {}
    local beforeId = data.beforeId and positiveId(data.beforeId)

    if data.beforeId ~= nil and not beforeId then
        return fail('reports_invalid')
    end

    local limit = pageSize
    local params = { identifier }

    if beforeId then
        params[#params + 1] = beforeId
    end

    params[#params + 1] = limit + 1

    return withDatabase(false, function()
        local rows = Helpers.safeQuery([[
            SELECT id, category, message, status, resolution, UNIX_TIMESTAMP(created_at) AS created_at,
                UNIX_TIMESTAMP(resolved_at) AS resolved_at FROM admin_reports WHERE reporter_identifier = ?
        ]] .. (beforeId and ' AND id < ?' or '') .. ' ORDER BY id DESC LIMIT ?', params)

        if not rows then
            return fail('reports_unavailable')
        end

        local current = getPlayer(source)

        if not current or current.identifier ~= identifier then
            return fail('reports_invalid')
        end

        local hasMore = #rows > limit

        if hasMore then
            rows[#rows] = nil
        end

        return { success = true, reports = rows, hasMore = hasMore, nextCursor = hasMore and rows[#rows].id or nil }
    end)
end)

Helpers.registerCallback('esx-adminmenu:server:updateReport', function(source, data)
    if not canManage(source) then
        return fail('reports_permission')
    end

    if not ready then
        return fail('reports_unavailable')
    end

    local player = getPlayer(source)

    if not player or not requestLimiter:consume(source) then
        return fail('reports_cooldown')
    end

    if type(data) ~= 'table' then
        return fail('reports_invalid')
    end

    local id, version = positiveId(data.id), positiveId(data.version)
    local action = data.action

    if not id or not version or (action ~= 'claim' and action ~= 'release' and action ~= 'resolve') then
        return fail('reports_invalid')
    end

    local actorIdentifier, actorName = player.identifier, playerName(player)
    local resolution

    if action == 'resolve' then
        resolution = cleanText(data.resolution, 1, config.MaxResolutionLength)

        if not resolution then
            return fail('reports_invalid_resolution')
        end
    end

    return withDatabase(true, function()
        local rows = Helpers.safeQuery('SELECT reporter_identifier, reporter_name FROM admin_reports WHERE id = ? LIMIT 1', { id })

        if not rows then
            return fail('reports_unavailable')
        end

        if not rows[1] then
            return fail('reports_conflict')
        end

        local current = getPlayer(source)

        if not current or current.identifier ~= actorIdentifier or not canManage(source) then
            return fail('reports_permission')
        end

        local affected
        -- Optimistic concurrency: status + revision are compared in the UPDATE itself.
        -- Exactly one staff member can claim an open report, even under simultaneous requests.
        if action == 'claim' then
            affected = Helpers.safeUpdate([[
                UPDATE admin_reports SET status = 'claimed', assignee_identifier = ?, assignee_name = ?, version = version + 1
                WHERE id = ? AND version = ? AND status = 'open'
            ]], { actorIdentifier, actorName, id, version })
        elseif action == 'release' then
            -- Other authorized staff can release abandoned tickets after a disconnect.
            affected = Helpers.safeUpdate([[
                UPDATE admin_reports SET status = 'open', assignee_identifier = NULL, assignee_name = NULL, version = version + 1
                WHERE id = ? AND version = ? AND status = 'claimed'
            ]], { id, version })
        else
            affected = Helpers.safeUpdate([[
                UPDATE admin_reports SET status = 'resolved', resolution = ?, resolved_at = CURRENT_TIMESTAMP, version = version + 1
                WHERE id = ? AND version = ? AND status = 'claimed' AND assignee_identifier = ?
            ]], { resolution, id, version, actorIdentifier })
        end

        if affected == nil then
            return fail('reports_unavailable')
        end

        if affected ~= 1 then
            return fail('reports_conflict')
        end

        local reporter = rows[1]
        Logs.record({ namespace = 'moderation', action = 'report_' .. action, actor = actorIdentifier, actorName = actorName,
            target = reporter.reporter_identifier, targetName = reporter.reporter_name, success = true, payload = { reportId = id } })
        pcall(queueStaffChange)

        if action ~= 'release' then
            pcall(notifyReporter, reporter.reporter_identifier, id, action == 'claim' and 'reports_notice_claimed' or 'reports_notice_resolved')
        end

        return { success = true }
    end)
end)
