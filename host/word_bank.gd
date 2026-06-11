## WordBank — supplies the secret word pairs (ports WordBank.cs). Each group is a set of related
## words; a round picks one unused group, then two DISTINCT words from it (one for Agents, one for
## Insiders). Groups are embedded as a const so they're guaranteed present in a web export's .pck
## (no FileAccess/export-filter pitfalls). Source: KnockBox/host/.../Data/WordPairs.csv.
class_name WordBank
extends RefCounted

const GROUPS := [
	["Toaster", "Microwave", "Blender", "Coffee Maker"],
	["Hurricane", "Tornado", "Blizzard", "Earthquake"],
	["Boots", "Sandals", "Sneakers", "High Heels"],
	["Hammer", "Screwdriver", "Wrench", "Saw"],
	["Cake", "Pie", "Ice Cream", "Cookie"],
	["Castle", "Tent", "Igloo", "Treehouse"],
	["Diamond", "Ruby", "Emerald", "Sapphire"],
	["Basketball", "Soccer", "Baseball", "Volleyball"],
	["Dragon", "Unicorn", "Mermaid", "Vampire"],
	["Bed", "Hammock", "Sleeping Bag", "Crib"],
	["Coffee", "Tea", "Hot Chocolate", "Apple Cider"],
	["Pencil", "Pen", "Marker", "Chalk"],
	["Desert", "Swamp", "Tundra", "Grassland"],
	["Bicycle", "Motorcycle", "Skateboard", "Roller Skates"],
	["Dog", "Cat", "Hamster", "Goldfish"],
	["Helmet", "Crown", "Top Hat", "Beanie"],
	["Tractor", "Bulldozer", "Crane", "Forklift"],
	["Trumpet", "Tuba", "Trombone", "French Horn"],
	["Flute", "Clarinet", "Saxophone", "Oboe"],
	["Drum Set", "Bongos", "Tambourine", "Xylophone"],
	["Ant", "Spider", "Beetle", "Butterfly"],
	["Eagle", "Penguin", "Ostrich", "Owl"],
	["Shark", "Dolphin", "Whale", "Octopus"],
	["Lion", "Elephant", "Giraffe", "Zebra"],
	["Frog", "Iguana", "Snake", "Turtle"],
	["Apple", "Banana", "Orange", "Grapes"],
	["Carrot", "Broccoli", "Potato", "Onion"],
	["Rose", "Tulip", "Sunflower", "Daisy"],
	["Oak", "Pine", "Palm", "Weeping Willow"],
	["Backpack", "Purse", "Suitcase", "Briefcase"],
]


## Pick a [agent_word, insider_word] pair from a group not yet used this session.
## `used_groups` is an Array of consumed group indices (it is reset by the caller when full).
func select_word_pair(rng: RandomNumberGenerator, used_groups: Array) -> Array:
	if used_groups.size() >= GROUPS.size():
		used_groups.clear()
	var available: Array = []
	for i in GROUPS.size():
		if not used_groups.has(i):
			available.append(i)
	var group_index: int = available[rng.randi() % available.size()]
	used_groups.append(group_index)

	var words: Array = GROUPS[group_index].duplicate()
	# Two distinct words, randomized which is the Agent vs Insider word.
	var a := rng.randi() % words.size()
	var b := rng.randi() % words.size()
	while b == a:
		b = rng.randi() % words.size()
	return [words[a], words[b]]
