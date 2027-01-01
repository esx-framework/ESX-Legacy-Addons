-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2022-2026 ESX Framework

local config = Config.Reports
local requestId
local submitting = false
local uiReady = false

xLib.nui.register('reports:ready', function()
    uiReady = true

    return { success = true }
end)

local function translate(key)
    local locale = Locales[Config.Locale] or Locales.en or {}

    return locale[key] or (Locales.en and Locales.en[key]) or key
end

local function notify(message, kind)
    ESX.ShowNotification(message, kind, nil, translate('reports_title'))
end

local function serverRequest(name, data, callback)
    local done = false

    local function finish(res)
        if done then
            return
        end

        done = true
        callback(type(res) == 'table' and res or { success = false, err = translate('reports_unavailable') })
    end

    SetTimeout(8000, function()
        finish({ success = false, err = translate('reports_unconfirmed') })
    end)

    local ok = pcall(xLib.callback, 'esx-adminmenu:server:' .. name, false, finish, data)

    if not ok then
        finish({ success = false, err = translate('reports_unavailable') })
    end
end

local function submit(data, token, callback)
    if submitting then
        return callback({ success = false, err = translate('reports_cooldown') })
    end

    submitting = true
    serverRequest('createReport', { category = data.category, message = data.message, requestId = token }, function(res)
        submitting = false
        callback(res)
    end)
end

local function openReportForm()
    if AdminOpen or submitting or IsNuiFocused() then
        return
    end

    if not uiReady then
        return notify(translate('reports_command_fallback'):format(config.Command), 'info')
    end

    requestId = xLib.string.randomHex(32)
    ToggleNUIFocus(true, 'report')
    xLib.nui.send({ action = 'openReportForm', data = {
        translations = Locales[Config.Locale] or Locales.en or {},
        minMessageLength = config.MinMessageLength,
        maxMessageLength = config.MaxMessageLength,
    } })
end

if config.Enabled then
    RegisterCommand(config.Command, function(_, args)
        if AdminOpen or submitting then
            return
        end

        local message = table.concat(args, ' ')

        if message ~= '' then
            submit({ category = 'general', message = message }, xLib.string.randomHex(32), function(res)
                notify(res.success and translate('reports_sent'):format(res.id) or res.err, res.success and 'success' or 'error')
            end)

            return
        end

        if uiReady then
            return openReportForm()
        end

        xLib.nui.send({ action = 'reportFormPing' })
        SetTimeout(750, openReportForm)
    end, false)
end

xLib.nui.register('reports:create', function(data, cb)
    if not config.Enabled or not AdminOpen or AdminMode ~= 'report' or not requestId or type(data) ~= 'table' then
        return { success = false, err = translate('reports_unavailable') }
    end

    local token = requestId
    submit(data, token, function(res)
        if res.success then
            if requestId == token and AdminMode == 'report' then
                requestId = nil
                ToggleNUIFocus(false)
            end

            notify(translate('reports_sent'):format(res.id), 'success')
        end

        cb(res)
    end)

    return xLib.nui.defer
end)

xLib.nui.register('reports:listMyReports', function(data, cb)
    if not config.Enabled or not AdminOpen or AdminMode ~= 'report' then
        return { success = false, err = translate('reports_unavailable') }
    end

    serverRequest('listMyReports', data, cb)

    return xLib.nui.defer
end)

for _, name in ipairs({ 'listReports', 'getReportDetail', 'updateReport' }) do
    xLib.nui.register('reports:' .. name, function(data, cb)
        if not AdminOpen or AdminMode ~= 'dashboard' then
            return { success = false, err = translate('reports_permission') }
        end

        serverRequest(name, data, cb)

        return xLib.nui.defer
    end)
end

RegisterNetEvent('esx-adminmenu:client:reportsChanged', function(newId, newCount)
    if source ~= 65535 then
        return
    end

    if type(newCount) == 'number' and newCount > 1 then
        notify(translate('reports_notice_new_batch'):format(newCount), 'info')
    elseif newId then
        notify(translate('reports_notice_new'):format(newId), 'info')
    end

    if AdminOpen and AdminMode == 'dashboard' then
        xLib.nui.send({ action = 'reportsChanged' })
    end
end)
