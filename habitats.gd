extends RefCounted

enum Kind { STARTER, BIRCH, PINE, OLDWOOD, WILLOW, ALPINE, PRAIRIE, SCRUB }

const WILDLIFE_DENSITY := 0.55

# Scale the whole encounter cycle, preserving the time spent hunting.
static func next_visit(duration: float, pause: float) -> float:
	return (duration + pause) / WILDLIFE_DENSITY - duration

static func name_for(kind: Kind) -> String:
	return ["Sparrow Valley", "Birch Glens", "Pine Ridges", "Oldwood Groves", "Willow Banks", "Granite Spires", "Amber Meadows", "Thorn Groves"][kind]

static func species_for(kind: Kind, bank: bool) -> String:
	match kind:
		Kind.BIRCH: return "thrush"
		Kind.OLDWOOD: return "woodpecker"
		Kind.WILLOW: return "kingfisher" if bank else "sparrow"
		Kind.ALPINE: return "raven"
		Kind.PRAIRIE: return "finch"
		Kind.SCRUB: return "dove"
		_: return "sparrow"

static func tree_tint(kind: Kind) -> Color:
	return [Color("54734c"), Color("879b48"), Color("3d6452"), Color("547849"), Color("6c8749"), Color("395566"), Color("bb9847"), Color("9f973b")][kind]

static func bark_tint(kind: Kind) -> Color:
	return Color("c8baa0") if kind == Kind.BIRCH else Color("6d5641")
