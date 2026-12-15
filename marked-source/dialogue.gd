extends RefCounted
## MARKED: every line of the game lives here. Edit freely, no other file needs to change.
## A line is ["SPEAKER", "text", "mood", "event"]  (mood and event are optional; SPEAKER "" = narration).
## Moods: HANNAH smirk bored angry guilt cold | MOM warm dismiss tired | DAD absent uneasy kind
##        MARK neutral hopeful awkward hurt angry tears relief | WREN friendly tease smug bored hurt guilty
## Events: flick | bully_0..5 | comfort_0..2   (bully_/comfort_ show the matching art strip while the line is up)

# ---------------------------------------------------------------- KITCHEN

const KITCHEN_INTRO := [
	["MARK", "Okay. Breakfast. Just walk in. Act normal.", "awkward"],
]

const BREAKFAST := [
	["HANNAH", "Mom? It's finished. Friday's the art show. Can you come?", "bored"],
	["MOM", "Mm-hm. Lovely, Han.", "warm"],
	["MARK", "Mom, can you check my setup tonight?", "hopeful"],
	["MOM", "Two hundred and twelve people, Mark! So many!", "warm"],
	["HANNAH", "Two hundred people watching you pick your nose.", "smirk", "flick"],
	["MARK", "Ow!", "hurt"],
	["MOM", "Hannah! Stop it. Not this morning.", "dismiss"],
	["HANNAH", "Nobody's watching you. They're watching a number.", "smirk"],
]

const REACT := {
	"prompt": "What does Mark say?",
	"options": [
		{"text": "She flicked me!", "open": 1, "reply": [
			["MARK", "She flicked me! Under the table!", "angry"],
			["MOM", "Mark, please. I can't referee this every morning.", "tired"],
		]},
		{"text": "...Nothing.", "open": 0, "reply": [
			["MARK", "...Nothing.", "hurt"],
		]},
		{"text": "Ha. Good one, Han.", "open": 0, "reply": [
			["MARK", "Ha. Good one, Han.", "awkward"],
			["", "Hannah is already gone. Nobody laughs.", ""],
		]},
	],
}

const DRAWING := [
	["MARK", "She left her drawing. It's really good. Really, really good.", "hopeful"],
]

# Free talk: three options each. "exit": true ends the scene.
const TALK := {
	"mom": {"prompt": "Mom", "options": [
		{"text": "Hannah flicked me.", "reply": [
			["MOM", "She's going through something. Just ignore her.", "dismiss"]]},
		{"text": "Can you help me tonight?", "reply": [
			["MOM", "Honey, not now. I'm so tired.", "tired"]]},
		{"text": "Never mind.", "exit": true, "reply": [
			["MOM", "Thank you, love. Go play. You've got your stream.", "warm"]]},
	]},
	"dad": {"prompt": "Dad", "options": [
		{"text": "Are you going Friday?", "reply": [
			["DAD", "I said I'll try, mate. Work's... you know.", "uneasy"]]},
		{"text": "Why does she do that?", "reply": [
			["DAD", "She's just in a mood. It's not about you.", "absent"]]},
		{"text": "Can I sit?", "reply": [
			["DAD", "Course, mate. Pull up a chair.", "kind"]]},
	]},
	"hannah": {"prompt": "Hannah", "options": [
		{"text": "Why did you do that?", "reply": [
			["HANNAH", "Do what? It was a joke.", "smirk"]]},
		{"text": "Your drawing's really good.", "open": 1, "reply": [
			["HANNAH", "...Mom looked at it for two seconds.", "guilt"]]},
		{"text": "Leave me alone.", "reply": [
			["HANNAH", "Gladly.", "cold"]]},
	]},
}

# ---------------------------------------------------------------- STREAM WORLD

const ISO_INTRO := [
	["MARK", "Okay. We're live. Hi, everyone. Welcome to my world.", "hopeful"],
	["MARK", "Wren, come on. Let's see what's out here.", "hopeful"],
]

# Mark guides aloud when the player drifts.
const ISO_HINTS := [
	"Is that lamp still on?",
	"Wren, stay close.",
	"I think there's a door up there somewhere.",
	"Chat, look, a gift box!",
]

const ISO_STORY := [
	["WREN", "Two hundred little dots watching you.", "tease", "bully_0"],
	["MARK", "Cut it out, Wren.", "angry"],
	["WREN", "Oops.", "smug", "bully_2"],
	["WREN", "I made this. You never look.", "hurt"],
	["MARK", "Lovely, Wren.", "awkward"],
	["", "She switches off the lamp and holds the gift out of reach.", "", "bully_4"],
	["MARK", "...That's what Mom did.", "tears"],
]

const ISO_REACT := {
	"prompt": "What does Mark say to Wren?",
	"options": [
		{"text": "I'm sorry. Show me.", "open": 1, "reply": [
			["WREN", "...Fine. Here.", "hurt", "comfort_0"],
			["MARK", "It's really good, Wren.", "relief", "comfort_1"],
			["WREN", "Thanks.", "friendly", "comfort_2"],
		]},
		{"text": "That wasn't fair.", "open": 0, "reply": [
			["WREN", "Neither was yours.", "bored"],
			["", "The thread stays tight between them.", ""],
		]},
		{"text": "(Say nothing.)", "open": 0, "reply": [
			["", "Wren turns her back and drifts away. The thread pulls Mark after her.", "", "bully_1"],
		]},
	],
}

const ISO_AFTER := [
	["MARK", "Okay, chat. Let's keep going.", "hopeful"],
]

const ISO_OBJECTS := {
	"lamp": [["MARK", "A lamp. It's warm. Someone left it on for me.", "hopeful"]],
	"gift": [["MARK", "A gift box. I'll open it later.", "neutral"]],
	"heart_open": [["MARK", "It's warm. Somebody's on my side.", "relief"]],
	"heart_shut": [["MARK", "It's cold. I can't open it yet.", "awkward"]],
	"door_shut": [["MARK", "It won't open yet.", "awkward"]],
	"door_open": [["MARK", "Come on, Wren. Let's go.", "hopeful"]],
}

const END_TITLE := "MARKED"
const END_TEXT := "End of the demo.\nThanks for walking with Mark."
