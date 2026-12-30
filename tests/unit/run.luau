--!strict
-- Entry point for running all Lune unit test specs under tests/unit/*.spec.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local harness = require("./harness")

local SPEC_DIR = "tests/unit"
local entries = fs.readDir(SPEC_DIR)
table.sort(entries)

local specFiles: { string } = {}
for _, name in ipairs(entries) do
	if string.sub(name, -10) == ".spec.luau" then
		table.insert(specFiles, SPEC_DIR .. "/" .. name)
	end
end

if #specFiles == 0 then
	print("[Lune] No *.spec.luau files found in " .. SPEC_DIR)
	process.exit(0)
end

harness.reset()
for _, path in ipairs(specFiles) do
	local source = fs.readFile(path)
	local fn = luau.load(source, {
		debugName = path,
		environment = {
			harness = harness,
			describe = harness.describe,
			it = harness.it,
			expect = harness.expect,
		},
		injectGlobals = true,
	})
	fn()
end

local passed, failed = harness.runAll()
print(string.format("\n[Lune] Summary: %d passed, %d failed (%d spec file(s))", passed, failed, #specFiles))

if failed > 0 then
	process.exit(1)
end
process.exit(0)
