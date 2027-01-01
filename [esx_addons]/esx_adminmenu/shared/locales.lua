-- SPDX-License-Identifier: GPL-3.0-only
-- Copyright (C) 2022-2026 ESX Framework

if Locales.es and Locales.en then
    for key, value in pairs(Locales.en) do
        if Locales.es[key] == nil then
            Locales.es[key] = value
        end
    end
end
