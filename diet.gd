extends RefCounted

const SMALL := ["sparrow","finch","swift","swallow","thrush","oriole","dove","kingfisher"]
const MEDIUM := ["woodpecker","jay","magpie"]
const DIETS := {
	"eagle": SMALL + MEDIUM + ["raven","hare","fish","viper","marten","kestrel","harrier"],
	"goshawk": SMALL + MEDIUM + ["hare","raven"],
	"hawk": SMALL + MEDIUM + ["hare"],
	"owl": SMALL + MEDIUM + ["hare","viper"],
	"harrier": SMALL + ["hare","viper"],
	"falcon": SMALL + MEDIUM,
	"kestrel": SMALL + ["viper"],
	"fox": SMALL + MEDIUM + ["hare","raven","viper"],
	"marten": SMALL + MEDIUM + ["hare"],
	"viper": SMALL + ["jay"]
}

static func kind(animal: Node3D) -> String:
	return animal.get_meta("kind", animal.get_meta("species", "sparrow"))

static func can_hunt(hunter: String, prey: Node3D) -> bool:
	return kind(prey) in DIETS.get(hunter, [])
