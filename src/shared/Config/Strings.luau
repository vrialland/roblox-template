--!strict
-- Centralized localization table (English default, French ready) with structured server error re-translation

export type ActionResult = {
	ok: boolean,
	err: string?,
	errKey: string?,
	errArgs: { any }?,
}

local Strings = {}

local currentLocale = "en"

local TABLES: { [string]: { [string]: string } } = {
	en = {
		["ui.close"] = "Close",
		["toast.error"] = "Error",
		["err.profile_missing"] = "Profile not loaded",
		["err.network"] = "Network error",
		["err.invalid_action"] = "Invalid action",
		["err.forbidden"] = "Forbidden",
	},
	fr = {
		["ui.close"] = "Fermer",
		["toast.error"] = "Erreur",
		["err.profile_missing"] = "Profil non chargé",
		["err.network"] = "Erreur réseau",
		["err.invalid_action"] = "Action invalide",
		["err.forbidden"] = "Accès refusé",
	},
}

function Strings.getLocale(): string
	return currentLocale
end

function Strings.setLocale(locale: string)
	if TABLES[locale] then
		currentLocale = locale
	end
end

function Strings.detectLocale(localeId: string?): string
	if type(localeId) == "string" then
		local lang = string.match(string.lower(localeId), "^([a-z]+)")
		if lang and TABLES[lang] then
			return lang
		end
	end
	return "en"
end

function Strings.initFromLocaleId(localeId: string?): string
	Strings.setLocale(Strings.detectLocale(localeId))
	return currentLocale
end

function Strings.getKeys(locale: string?): { string }
	local tbl = TABLES[locale or "en"] or TABLES.en
	local out: { string } = {}
	for k in pairs(tbl) do
		table.insert(out, k)
	end
	table.sort(out)
	return out
end

function Strings.t(key: string, ...: any): string
	local activeTable = TABLES[currentLocale]
	local template = (activeTable and activeTable[key]) or TABLES.en[key]
	if not template then
		return key
	end
	if select("#", ...) > 0 then
		local ok, formatted = pcall(string.format, template, ...)
		if ok then
			return formatted
		end
	end
	return template
end

function Strings.errorResult(key: string, ...: any): ActionResult
	local argc = select("#", ...)
	if argc > 0 then
		local args: { any } = { ... }
		return {
			ok = false,
			err = Strings.t(key, ...),
			errKey = key,
			errArgs = args,
		}
	end
	return {
		ok = false,
		err = Strings.t(key),
		errKey = key,
	}
end

function Strings.resolveError(result: ActionResult?, fallbackKey: string?): string
	if result then
		local errKey = result.errKey
		if type(errKey) == "string" and errKey ~= "" then
			local errArgs = result.errArgs
			if type(errArgs) == "table" and #errArgs > 0 then
				return Strings.t(errKey, table.unpack(errArgs))
			end
			return Strings.t(errKey)
		end
		if type(result.err) == "string" and result.err ~= "" then
			return result.err
		end
	end
	return Strings.t(fallbackKey or "toast.error")
end

return Strings
