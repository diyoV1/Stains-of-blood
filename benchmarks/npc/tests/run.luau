--!strict
-- Runs every NPC-benchmark unit test with the project harness (D-007).
-- From the repo root:  lune run benchmarks/npc/tests/run.luau
-- Exit code 0 = all passed, 1 = at least one failure.

local process = require("@lune/process")
local T = require("../../../tests/TestHarness")

local specs: { (typeof(T)) -> () } = {
	require("./BenchStats.spec"),
	require("./RepathScheduler.spec"),
	require("./BenchTunables.spec"),
	require("./ReportValidation.spec"),
	require("./ArenaLayout.spec"),
	require("./ChaseLogic.spec"),
	-- QA regression tests (qa-engineer); pass since the QA-03 / QA-04 fixes, also runnable via run_qa.luau
	require("./QaFindings.spec"),
}

for _, register in specs do
	register(T)
end

local failed = T.run()
process.exit(if failed == 0 then 0 else 1)
