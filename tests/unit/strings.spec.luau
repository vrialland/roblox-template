--!nonstrict
-- Unit tests for src/shared/Config/Strings.luau

describe("Strings", function()
	local env = harness.createTestEnv()
	local Strings = env.require(env.Shared.Config.Strings)

	local function extractPlaceholders(template)
		local stripped = string.gsub(template, "%%%%", "")
		local out = {}
		for spec in string.gmatch(stripped, "%%[sd]") do
			table.insert(out, spec)
		end
		return out
	end

	it("defaults to English locale", function()
		expect(Strings.getLocale()).toBe("en")
		expect(Strings.t("ui.close")).toBe("Close")
	end)

	it("keeps exact 1:1 key and format placeholder parity between en and fr tables", function()
		local enKeys = Strings.getKeys("en")
		local frKeys = Strings.getKeys("fr")
		expect(#enKeys).toBe(#frKeys)
		for i, key in ipairs(enKeys) do
			expect(frKeys[i]).toBe(key)
			Strings.setLocale("en")
			local enText = Strings.t(key)
			Strings.setLocale("fr")
			local frText = Strings.t(key)
			expect(extractPlaceholders(frText)).toEqual(extractPlaceholders(enText))
		end
		Strings.setLocale("en")
	end)

	it("detects and initializes locale from Roblox LocaleId values", function()
		expect(Strings.detectLocale("fr-fr")).toBe("fr")
		expect(Strings.detectLocale("fr-ca")).toBe("fr")
		expect(Strings.detectLocale("en-us")).toBe("en")
		expect(Strings.detectLocale("es-es")).toBe("en")
		expect(Strings.detectLocale(nil)).toBe("en")

		expect(Strings.initFromLocaleId("fr-ca")).toBe("fr")
		expect(Strings.getLocale()).toBe("fr")
		expect(Strings.t("ui.close")).toBe("Fermer")
		expect(Strings.initFromLocaleId("es-es")).toBe("en")
		expect(Strings.getLocale()).toBe("en")
	end)

	it("creates structured error results and re-translates them in the active locale", function()
		Strings.setLocale("en")
		local err = Strings.errorResult("err.network")
		expect(err.ok).toBe(false)
		expect(err.errKey).toBe("err.network")
		expect(err.err).toBe("Network error")

		Strings.setLocale("fr")
		expect(Strings.resolveError(err)).toBe("Erreur réseau")
		expect(Strings.resolveError({ ok = false, err = "Raw message" })).toBe("Raw message")
		expect(Strings.resolveError(nil)).toBe("Erreur")
		Strings.setLocale("en")
	end)

	it("returns key verbatim for unknown entries and ignores unknown locales", function()
		Strings.setLocale("xx")
		expect(Strings.getLocale()).toBe("en")
		expect(Strings.t("missing.key.xyz")).toBe("missing.key.xyz")
	end)
end)
