--!strict
-- Runs the QA regression tests (QaFindings.spec.luau). Expected to FAIL until the defects in
-- tests/reports/npc-benchmark-qa.md are fixed. From the repo root:
--   lune run benchmarks/npc/tests/run_qa.luau

local process = require("@lune/process")
local T = require("../../../tests/TestHarness")

require("./QaFindings.spec")(T)

local failed = T.run()
process.exit(if failed == 0 then 0 else 1)
