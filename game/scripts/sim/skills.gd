class_name Skills
extends RefCounted
## Skill, aptitude and XP maths (design §3, B3-B7). Static helpers, no state.

const MAX_LEVEL := 50


static func xp_to_next(level: int) -> float:
	## XP needed to go from level L to L+1: 25 + 8L + 0.8L^2.
	return 25.0 + 8.0 * level + 0.8 * level * level


static func work_speed(level: int) -> float:
	## 100% at level 1, 247% at level 50.
	return 1.0 + (level - 1) * 0.03


static func make(arch: Dictionary, kind: String, jitter: int = 0) -> Dictionary:
	## Starting skills for an archetype: {skill: {level, xp, apt}}. jitter varies levels by +-jitter.
	var out := {}
	var profile: Array = arch.archetypes[kind].profile
	for i in arch.skills.size():
		var lvl := int(profile[i][0])
		if jitter > 0:
			lvl = clampi(lvl + randi_range(-jitter, jitter), 1, 10)
		out[arch.skills[i]] = {"level": lvl, "xp": 0.0, "apt": String(profile[i][1])}
	return out


static func add_xp(skills: Dictionary, skill: String, base_xp: float, arch: Dictionary) -> int:
	## Adds XP scaled by aptitude (aptitude affects XP only, not speed). Returns levels gained.
	if not skills.has(skill):
		return 0
	var s: Dictionary = skills[skill]
	s.xp += base_xp * float(arch.aptitudes[s.apt].xp)
	var gained := 0
	while s.level < MAX_LEVEL and s.xp >= xp_to_next(s.level):
		s.xp -= xp_to_next(s.level)
		s.level += 1
		gained += 1
	return gained


static func best_skill(skills: Dictionary) -> String:
	var best := ""
	var lvl := -1
	for k in skills:
		if skills[k].level > lvl:
			lvl = skills[k].level
			best = k
	return best
