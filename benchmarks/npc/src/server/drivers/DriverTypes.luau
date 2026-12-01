--!strict
-- Rig-agnostic driver interface (architecture/npc-benchmark.md §1, D-009).
-- The AI only calls these functions, so AI cost is identical across rigs.
-- Closure style (no `self`) keeps strict typing simple.

export type Driver = {
	-- Move towards `goal` (world position) at `speed` studs/s. Called every AI tick while chasing.
	setGoal: (goal: Vector3, speed: number) -> (),
	-- Stop moving (melee range / no target).
	stop: () -> (),
	-- Turn to face `point` without moving (melee stop).
	face: (point: Vector3) -> (),
	-- Current root position.
	getPosition: () -> Vector3,
	-- Release constraints/connections owned by the driver (the model is destroyed by the caller).
	destroy: () -> (),
}

return {}
