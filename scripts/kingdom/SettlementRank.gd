class_name SettlementRank
extends RefCounted
## A growing settlement earns a title: Hamlet, Village, Town, City. Reaching a
## new title is announced once and pays a gold grant. The best rank reached is
## kept even if the population later shrinks.

const TITLES: Array[String] = ["Hamlet", "Village", "Town", "City"]
const POPULATION_FOR_RANK: Array[int] = [0, 15, 40, 80]
const GRANT_GOLD: Array[int] = [0, 30, 80, 200]

var best_rank: int = 0


static func rank_for_population(population: int) -> int:
	var rank: int = 0
	for i: int in range(POPULATION_FOR_RANK.size()):
		if population >= POPULATION_FOR_RANK[i]:
			rank = i
	return rank


func title(rank: int = -1) -> String:
	return TITLES[clampi(best_rank if rank < 0 else rank, 0, TITLES.size() - 1)]


## Returns {"rank": int, "title": String, "gold": int} when a new rank is
## reached, otherwise an empty dictionary.
func update(population: int) -> Dictionary:
	var rank: int = rank_for_population(population)
	if rank <= best_rank:
		return {}
	best_rank = rank
	return {"rank": rank, "title": TITLES[rank], "gold": GRANT_GOLD[rank]}


func serialize() -> Dictionary:
	return {"best_rank": best_rank}


func restore(state: Dictionary) -> void:
	best_rank = clampi(int(state.get("best_rank", 0)), 0, TITLES.size() - 1)
