class_name GameEnums
extends RefCounted

## Shared, stable gameplay enumerations. Runtime state uses these integer values.

enum Terrain {
	GRASS = 0,
	FOREST = 1,
	STONE = 2,
	WATER = 3,
	FERTILE = 4,
	HILLS = 5,
	MARSH = 6,
	MOUNTAIN = 7,
}

enum Tool {
	SELECT = 0,
	MOVE = 1,
	GATHER = 2,
	BUILD = 3,
	DEMOLISH = 4,
	PATROL = 5,
	ATTACK_MOVE = 6,
	AREA = 7,
	BANNER = 8,
}

enum Activity {
	IDLE = 0,
	MOVING = 1,
	GATHERING = 2,
	BUILDING = 3,
	GARRISONED = 4,
}

enum TaskType {
	NONE = 0,
	MOVE = 1,
	GATHER = 2,
	BUILD = 3,
	DELIVER = 4,
}

enum BuildingState {
	PLANNED = 0,
	UNDER_CONSTRUCTION = 1,
	COMPLETE = 2,
}

enum LifeStage {
	CHILD = 0,
	ADULT = 1,
	ELDER = 2,
}

enum NotificationKind {
	INFO = 0,
	SUCCESS = 1,
	WARNING = 2,
	ERROR = 3,
}
