extends RefCounted

enum Kind { STARTER, BIRCH, PINE, OLDWOOD, WILLOW }

static func name_for(kind: Kind) -> String:
	return ["Sparrow Valley", "Birch Glens", "Pine Ridges", "Oldwood Groves", "Willow Banks"][kind]

static func species_for(kind: Kind, bank: bool) -> String:
	match kind:
		Kind.BIRCH: return "thrush"
		Kind.OLDWOOD: return "woodpecker"
		Kind.WILLOW: return "kingfisher" if bank else "sparrow"
		_: return "sparrow"

static func tree_tint(kind: Kind) -> Color:
	return [Color("54734c"), Color("879b48"), Color("3d6452"), Color("547849"), Color("6c8749")][kind]

static func bark_tint(kind: Kind) -> Color:
	return Color("c8baa0") if kind == Kind.BIRCH else Color("6d5641")
