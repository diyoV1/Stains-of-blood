--!strict
-- Runs only the QA regression tests (QaFindings.spec.luau). They pass since the QA-03 / QA-04 fixes and
-- are also part of the main suite (run.luau). From the repo root:
--   lune run benchmarks/npc/tests/run_qa.luau

local process = require("@lune/process")
local T = require("../../../tests/TestHarness")

require("./QaFindings.spec")(T)

local failed = T.run()
process.exit(if failed == 0 then 0 else 1)
