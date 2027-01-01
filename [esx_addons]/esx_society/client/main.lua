-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2022-2026 ESX Framework

function OpenBossMenu(society, close, options)
    options = options or {}

    local elements = {
        { unselectable = true, icon = 'fas fa-user', title = TranslateCap('boss_menu') },
    }

    xLib.callback('esx_society:isBoss', false, function(isBoss)
        if isBoss then
            local defaultOptions = {
                checkBal = true,
                withdraw = true,
                deposit = true,
                wash = true,
                employees = true,
                salary = true,
                grades = true,
                uniforms = Config.EnableUniformManagement == true,
            }

            for k, v in pairs(defaultOptions) do
                if options[k] == nil then
                    options[k] = v
                end
            end

            if options.checkBal then
                elements[#elements + 1] = {
                    icon = 'fas fa-wallet',
                    title = TranslateCap('check_society_balance'),
                    value = 'check_society_balance',
                }
            end

            if options.withdraw then
                elements[#elements + 1] = {
                    icon = 'fas fa-wallet',
                    title = TranslateCap('withdraw_society_money'),
                    value = 'withdraw_society_money',
                }
            end

            if options.deposit then
                elements[#elements + 1] = {
                    icon = 'fas fa-wallet',
                    title = TranslateCap('deposit_society_money'),
                    value = 'deposit_money',
                }
            end

            if options.wash then
                elements[#elements + 1] = {
                    icon = 'fas fa-wallet',
                    title = TranslateCap('wash_money'),
                    value = 'wash_money',
                }
            end

            if options.employees then
                elements[#elements + 1] = {
                    icon = 'fas fa-users',
                    title = TranslateCap('employee_management'),
                    value = 'manage_employees',
                }
            end

            if options.salary then
                elements[#elements + 1] = {
                    icon = 'fas fa-wallet',
                    title = TranslateCap('salary_management'),
                    value = 'manage_salary',
                }
            end

            if options.grades then
                elements[#elements + 1] = {
                    icon = 'fas fa-scroll',
                    title = TranslateCap('grade_management'),
                    value = 'manage_grades',
                }
            end

            if options.uniforms then
                elements[#elements + 1] = {
                    icon = 'fas fa-shirt',
                    title = TranslateCap('uniform_management'),
                    value = 'manage_uniforms',
                }
            end

            ESX.OpenContext('right', elements, function(menu, element)
                if element.value == 'check_society_balance' then
                    TriggerServerEvent('esx_society:checkSocietyBalance', society)
                elseif element.value == 'withdraw_society_money' then
                    local elements = {
                        {
                            unselectable = true,
                            icon = 'fas fa-wallet',
                            title = TranslateCap('withdraw_amount'),
                            description = TranslateCap('withdraw_description'),
                        },
                        {
                            icon = 'fas fa-wallet',
                            title = TranslateCap('amount_title'),
                            input = true,
                            inputType = 'number',
                            inputPlaceholder = TranslateCap('withdraw_amount_placeholder'),
                            inputMin = 1,
                            inputMax = 250000,
                            name = 'withdraw',
                        },
                        {
                            icon = 'fas fa-check',
                            title = TranslateCap('confirm'),
                            value = 'confirm',
                        },
                        {
                            icon = 'fas fa-arrow-left',
                            title = TranslateCap('return'),
                            value = 'return',
                        },
                    }
                    ESX.RefreshContext(elements)
                elseif element.value == 'confirm' then
                    local amount = tonumber(menu.eles[2].inputValue)

                    if amount == nil then
                        ESX.ShowNotification(TranslateCap('invalid_amount'), 'error', nil, TranslateCap('notification_title'), nil)
                    else
                        TriggerServerEvent('esx_society:withdrawMoney', society, amount)
                        ESX.CloseContext()
                    end
                elseif element.value == 'deposit_money' then
                    local elements = {
                        {
                            unselectable = true,
                            icon = 'fas fa-wallet',
                            title = TranslateCap('deposit_amount'),
                            description = TranslateCap('deposit_description'),
                        },
                        {
                            icon = 'fas fa-wallet',
                            title = TranslateCap('amount_title'),
                            input = true,
                            inputType = 'number',
                            inputPlaceholder = TranslateCap('deposit_amount_placeholder'),
                            inputMin = 1,
                            inputMax = 250000,
                            name = 'deposit',
                        },
                        {
                            icon = 'fas fa-check',
                            title = TranslateCap('confirm'),
                            value = 'confirm2',
                        },
                        {
                            icon = 'fas fa-arrow-left',
                            title = TranslateCap('return'),
                            value = 'return',
                        },
                    }
                    ESX.RefreshContext(elements)
                elseif element.value == 'confirm2' then
                    local amount = tonumber(menu.eles[2].inputValue)

                    if amount == nil then
                        ESX.ShowNotification(TranslateCap('invalid_amount'), 'error', nil, TranslateCap('notification_title'), nil)
                    else
                        TriggerServerEvent('esx_society:depositMoney', society, amount)
                        ESX.CloseContext()
                    end
                elseif element.value == 'wash_money' then
                    local elements = {
                        {
                            unselectable = true,
                            icon = 'fas fa-wallet',
                            title = TranslateCap('wash_money_amount'),
                            description = TranslateCap('wash_money_description'),
                        },
                        {
                            icon = 'fas fa-wallet',
                            title = TranslateCap('amount_title'),
                            input = true,
                            inputType = 'number',
                            inputPlaceholder = TranslateCap('money_wash_amount_placeholder'),
                            inputMin = 1,
                            inputMax = 250000,
                            name = 'wash',
                        },
                        {
                            icon = 'fas fa-check',
                            title = TranslateCap('confirm'),
                            value = 'confirm3',
                        },
                        {
                            icon = 'fas fa-arrow-left',
                            title = TranslateCap('return'),
                            value = 'return',
                        },
                    }
                    ESX.RefreshContext(elements)
                elseif element.value == 'confirm3' then
                    local amount = tonumber(menu.eles[2].inputValue)

                    if amount == nil then
                        ESX.ShowNotification(TranslateCap('invalid_amount'), 'error', nil, TranslateCap('notification_title'), nil)
                    else
                        TriggerServerEvent('esx_society:washMoney', society, amount)
                        ESX.CloseContext()
                    end
                elseif element.value == 'manage_employees' then
                    OpenManageEmployeesMenu(society, options)
                elseif element.value == 'manage_salary' then
                    OpenManageSalaryMenu(society, options)
                elseif element.value == 'manage_grades' then
                    OpenManageGradesMenu(society, options)
                elseif element.value == 'manage_uniforms' then
                    OpenManageUniformsMenu(society, options)
                elseif element.value == 'return' then
                    OpenBossMenu(society, nil, options)
                end
            end, close)
        end
    end, society)
end

function OpenManageEmployeesMenu(society, options)
    local elements = {
        { unselectable = true, icon = 'fas fa-users', title = TranslateCap('employee_management') },
        { icon = 'fas fa-users', title = TranslateCap('employee_list'), value = 'employee_list' },
        { icon = 'fas fa-users', title = TranslateCap('recruit'), value = 'recruit' },
    }

    elements[#elements + 1] = { icon = 'fas fa-arrow-left', title = TranslateCap('return'), value = 'return' }

    ESX.OpenContext('right', elements, function(menu, element)
        if element.value == 'employee_list' then
            OpenEmployeeList(society, options)
        elseif element.value == 'recruit' then
            OpenRecruitMenu(society, options)
        elseif element.value == 'return' then
            OpenBossMenu(society, nil, options)
        end
    end)
end

function OpenEmployeeList(society, options, cursor, history)
    history = history or { false }

    xLib.callback('esx_society:getEmployees', false, function(employees, nextCursor)
        if type(employees) ~= 'table' then
            return
        end

        local elements = {
            {
                unselectable = true,
                icon = 'fas fa-user',
                title = TranslateCap('employees_title'),
            },
        }

        for i = 1, #employees do
            local employee = employees[i]
            local gradeLabel = employee.job.grade_label ~= '' and employee.job.grade_label or employee.job.label

            elements[#elements + 1] = {
                icon = 'fas fa-user',
                title = employee.name .. ' | ' .. gradeLabel,
                gradeLabel = gradeLabel,
                data = employee,
            }
        end

        local locale = Locales[Config.Locale] or Locales.en

        if #history > 1 then
            elements[#elements + 1] = {
                icon = 'fas fa-chevron-left',
                title = locale.previous_page or Locales.en.previous_page,
                value = 'previous_page',
            }
        end

        if nextCursor then
            elements[#elements + 1] = {
                icon = 'fas fa-chevron-right',
                title = locale.next_page or Locales.en.next_page,
                value = 'next_page',
            }
        end

        elements[#elements + 1] = {
            icon = 'fas fa-arrow-left',
            title = TranslateCap('return'),
            value = 'return',
        }

        ESX.OpenContext('right', elements, function(menu, element)
            if element.value == 'return' then
                OpenManageEmployeesMenu(society, options)
            elseif element.value == 'next_page' then
                history[#history + 1] = nextCursor
                OpenEmployeeList(society, options, nextCursor, history)
            elseif element.value == 'previous_page' then
                history[#history] = nil
                OpenEmployeeList(society, options, history[#history], history)
            else
                local elements2 = {
                    { unselectable = true, icon = 'fas fa-user', title = element.title },
                    { icon = 'fas fa-user', title = TranslateCap('promote'), value = 'promote' },
                    { icon = 'fas fa-user', title = TranslateCap('fire'), value = 'fire' },
                    {
                        icon = 'fas fa-arrow-left',
                        title = TranslateCap('return'),
                        value = 'return',
                    },
                }

                ESX.OpenContext('right', elements2, function(menu2, element2)
                    local employee = element.data

                    if element2.value == 'promote' then
                        ESX.CloseContext()
                        OpenPromoteMenu(society, employee, options)
                    elseif element2.value == 'fire' then
                        ESX.ShowNotification(TranslateCap('you_have_fired', employee.name), 'error', nil, TranslateCap('notification_title'), nil)

                        xLib.callback('esx_society:setJob', false, function()
                            OpenEmployeeList(society, options, cursor, history)
                        end, employee.identifier, 'unemployed', 0, 'fire')
                    elseif element2.value == 'return' then
                        OpenEmployeeList(society, options, cursor, history)
                    end
                end)
            end
        end)
    end, society, cursor)
end

function OpenRecruitMenu(society, options)
    xLib.callback('esx_society:getOnlinePlayers', false, function(players)
        local elements = {
            { unselectable = true, icon = 'fas fa-user', title = TranslateCap('recruiting') },
        }

        for i = 1, #players, 1 do
            if players[i].job.name ~= society then
                elements[#elements + 1] = {
                    icon = 'fas fa-user',
                    title = players[i].name,
                    value = players[i].source,
                    name = players[i].name,
                    identifier = players[i].identifier,
                }
            end
        end

        elements[#elements + 1] = { icon = 'fas fa-arrow-left', title = TranslateCap('return'), value = 'return' }

        ESX.OpenContext('right', elements, function(menu, element)
            if element.value == 'return' then
                OpenManageEmployeesMenu(society, options)
            else
                local elements2 = {
                    { unselectable = true, icon = 'fas fa-user', title = TranslateCap('confirm') },
                    { icon = 'fas fa-times', title = TranslateCap('no'), value = 'no' },
                    { icon = 'fas fa-check', title = TranslateCap('yes'), value = 'yes' },
                }
                ESX.OpenContext('right', elements2, function(menu2, element2)
                    if element2.value == 'yes' then
                        ESX.ShowNotification(TranslateCap('you_have_hired', element.name), 'info', nil, TranslateCap('notification_title'), nil)

                        xLib.callback('esx_society:setJob', false, function()
                            OpenRecruitMenu(society, options)
                        end, element.identifier, society, 0, 'hire')
                    end
                end)
            end
        end)
    end, society)
end

function OpenPromoteMenu(society, employee, options)
    xLib.callback('esx_society:getJob', false, function(job)
        if not job then
            return
        end

        local elements = {
            {
                unselectable = true,
                icon = 'fas fa-user',
                title = TranslateCap('promote_employee', employee.name),
            },
        }

        for i = 1, #job.grades, 1 do
            local gradeLabel = (job.grades[i].label == '' and job.label or job.grades[i].label)

            elements[#elements + 1] = {
                icon = 'fas fa-user',
                title = gradeLabel,
                value = job.grades[i].grade,
                selected = (employee.job.grade == job.grades[i].grade),
            }
        end

        elements[#elements + 1] = { icon = 'fas fa-arrow-left', title = 'Return', value = 'return' }

        ESX.OpenContext('right', elements, function(menu, element)
            if element.value == 'return' then
                OpenEmployeeList(society, options)
            else
                ESX.ShowNotification(TranslateCap('you_have_promoted', employee.name, element.title), 'info', nil, TranslateCap('notification_title'), nil)

                xLib.callback('esx_society:setJob', false, function()
                    OpenEmployeeList(society, options)
                end, employee.identifier, society, element.value, 'promote')
            end
        end, function(menu)
            OpenEmployeeList(society, options)
        end)
    end, society)
end

function OpenManageSalaryMenu(society, options)
    xLib.callback('esx_society:getJob', false, function(job)
        if not job then
            return
        end

        local elements = {
            {
                unselectable = true,
                icon = 'fas fa-wallet',
                title = TranslateCap('salary_management'),
            },
        }

        for i = 1, #job.grades, 1 do
            local gradeLabel = (job.grades[i].label == '' and job.label or job.grades[i].label)

            elements[#elements + 1] = {
                icon = 'fas fa-wallet',
                title = ('%s - <span style="color:green;">%s</span>'):format(gradeLabel, TranslateCap('money_generic', ESX.Math.GroupDigits(job.grades[i].salary))),
                value = job.grades[i].grade,
            }
        end

        elements[#elements + 1] = { icon = 'fas fa-arrow-left', title = TranslateCap('return'), value = 'return' }

        ESX.OpenContext('right', elements, function(menu, element)
            local elements = {
                {
                    unselectable = true,
                    icon = 'fas fa-wallet',
                    title = element.title,
                    description = TranslateCap('change_salary_description'),
                    value = element.value,
                },
                {
                    icon = 'fas fa-wallet',
                    title = TranslateCap('amount_title'),
                    input = true,
                    inputType = 'number',
                    inputPlaceholder = TranslateCap('change_salary_placeholder'),
                    inputMin = 0,
                    inputMax = Config.MaxSalary,
                    name = 'gradesalary',
                },
                { icon = 'fas fa-check', title = TranslateCap('confirm'), value = 'confirm' },
                { icon = 'fas fa-arrow-left', title = TranslateCap('return'), value = 'return' },
            }

            ESX.RefreshContext(elements)

            if element.value == 'confirm' then
                local amount = tonumber(menu.eles[2].inputValue)

                if amount == nil then
                    ESX.ShowNotification(TranslateCap('invalid_value_nochanges'), 'error', nil, TranslateCap('notification_title'), nil)
                    OpenManageSalaryMenu(society, options)
                elseif amount > Config.MaxSalary then
                    ESX.ShowNotification(TranslateCap('invalid_amount_max'), 'error', nil, TranslateCap('notification_title'), nil)
                    OpenManageSalaryMenu(society, options)
                else
                    ESX.CloseContext()
                    xLib.callback('esx_society:setJobSalary', false, function()
                        OpenManageSalaryMenu(society, options)
                    end, society, menu.eles[1].value, amount)
                end
            elseif element.value == 'return' then
                OpenBossMenu(society, nil, options)
            end
        end)
    end, society)
end

function OpenManageGradesMenu(society, options)
    xLib.callback('esx_society:getJob', false, function(job)
        if not job then
            return
        end

        local elements = {
            {
                unselectable = true,
                icon = 'fas fa-wallet',
                title = TranslateCap('grade_management'),
            },
        }

        for i = 1, #job.grades, 1 do
            local gradeLabel = (job.grades[i].label == '' and job.label or job.grades[i].label)

            elements[#elements + 1] = {
                icon = 'fas fa-wallet',
                title = ('%s'):format(gradeLabel),
                value = job.grades[i].grade,
            }
        end

        elements[#elements + 1] = { icon = 'fas fa-arrow-left', title = TranslateCap('return'), value = 'return' }

        ESX.OpenContext('right', elements, function(menu, element)
            local elements = {
                {
                    unselectable = true,
                    icon = 'fas fa-wallet',
                    title = element.title,
                    description = TranslateCap('change_label_description'),
                    value = element.value,
                },
                {
                    icon = 'fas fa-wallet',
                    title = TranslateCap('change_label_title'),
                    input = true,
                    inputType = 'text',
                    inputPlaceholder = TranslateCap('change_label_placeholder'),
                    name = 'gradelabel',
                },
                { icon = 'fas fa-check', title = TranslateCap('confirm'), value = 'confirm' },
                { icon = 'fas fa-arrow-left', title = TranslateCap('return'), value = 'return' },
            }

            ESX.RefreshContext(elements)

            if element.value == 'confirm' then
                if menu.eles[2].inputValue then
                    local label = tostring(menu.eles[2].inputValue)

                    xLib.callback('esx_society:setJobLabel', false, function()
                        OpenManageGradesMenu(society, options)
                    end, society, menu.eles[1].value, label)
                else
                    ESX.ShowNotification(TranslateCap('invalid_value_nochanges'), 'error', nil, TranslateCap('notification_title'), nil)
                    OpenManageGradesMenu(society, options)
                end
            elseif element.value == 'return' then
                OpenBossMenu(society, nil, options)
            end
        end)
    end, society)
end

local function getWornUniform(skin)
    if type(skin) ~= 'table' or (skin.sex ~= 0 and skin.sex ~= 1) then
        return nil
    end

    local uniform = { sex = skin.sex }

    for i = 1, #Config.UniformComponents do
        local component = Config.UniformComponents[i]

        uniform[component] = skin[component]
    end

    return uniform
end

function OpenManageUniformsMenu(society, options)
    xLib.callback('esx_society:getJob', false, function(job)
        if not job then
            return
        end

        local elements = {
            {
                unselectable = true,
                icon = 'fas fa-shirt',
                title = TranslateCap('uniform_management'),
            },
            { icon = 'fas fa-shirt', title = TranslateCap('uniform_all_grades'), value = -1 },
        }

        for i = 1, #job.grades, 1 do
            local gradeLabel = (job.grades[i].label == '' and job.label or job.grades[i].label)

            elements[#elements + 1] = { icon = 'fas fa-shirt', title = gradeLabel, value = job.grades[i].grade }
        end

        elements[#elements + 1] = { icon = 'fas fa-arrow-left', title = TranslateCap('return'), value = 'return' }

        ESX.OpenContext('right', elements, function(menu, element)
            if element.value == 'return' then
                OpenBossMenu(society, nil, options)
            elseif element.value == 'confirm' then
                ESX.CloseContext()
                xLib.callback('esx_society:setJobUniform', false, function()
                    OpenManageUniformsMenu(society, options)
                end, society, menu.eles[1].value, menu.eles[1].uniform)
            else
                TriggerEvent('skinchanger:getSkin', function(skin)
                    local uniform = getWornUniform(skin)

                    if not uniform then
                        ESX.ShowNotification(TranslateCap('uniform_failed'), 'error', nil, TranslateCap('notification_title'), nil)
                        return
                    end

                    local sexLabel = uniform.sex == 0 and TranslateCap('uniform_male') or TranslateCap('uniform_female')

                    ESX.RefreshContext({
                        {
                            unselectable = true,
                            icon = 'fas fa-shirt',
                            title = element.title,
                            description = TranslateCap('uniform_confirm_description', sexLabel, element.title),
                            value = element.value,
                            uniform = uniform,
                        },
                        {
                            icon = 'fas fa-check',
                            title = TranslateCap('confirm'),
                            value = 'confirm',
                        },
                        {
                            icon = 'fas fa-arrow-left',
                            title = TranslateCap('return'),
                            value = 'return',
                        },
                    })
                end)
            end
        end)
    end, society)
end

AddEventHandler('esx_society:openBossMenu', function(society, close, options)
    OpenBossMenu(society, close, options)
end)
