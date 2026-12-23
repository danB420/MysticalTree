--!strict
-- Minimal test runner (no dependency). DEV only: lives in ServerStorage.Tests.
-- Without Studio: tools/harness/run.sh runs the same specs, plus the whole-server ones in server/ and client/
-- (those need the harness and are skipped here).
-- Run from the Studio command bar during Run mode:
--   require(game.ServerStorage.Tests.TestRunner).runAll()

local TestRunner = {}

export type Expect = {
	equal: (any, any, string?) -> (),
	near: (number, number, number, string?) -> (), -- actual, expected, tolerance
	truthy: (any, string?) -> (),
}

local function makeExpect(): Expect
	return {
		equal = function(actual, expected, msg)
			if actual ~= expected then
				error(`{msg or "expected equal"}: got {actual}, expected {expected}`, 2)
			end
		end,
		near = function(actual, expected, tolerance, msg)
			if not (math.abs(actual - expected) <= tolerance) then
				error(`{msg or "expected near"}: got {actual}, expected {expected} +- {tolerance}`, 2)
			end
		end,
		truthy = function(value, msg)
			if not value then
				error(msg or "expected truthy", 2)
			end
		end,
	}
end

function TestRunner.runAll(): (number, number)
	local passed, failed = 0, 0
	for _, module in script.Parent:GetChildren() do
		if module:IsA("ModuleScript") and module.Name:match("%.spec$") then
			local cases = (require :: any)(module) :: { [string]: (Expect) -> () }
			for name, fn in cases do
				local ok, err = pcall(fn, makeExpect())
				if ok then
					passed += 1
				else
					failed += 1
					warn(`[FAIL] {module.Name} > {name}: {err}`)
				end
			end
		end
	end
	print(`[Tests] {passed} passed, {failed} failed`)
	return passed, failed
end

return TestRunner
