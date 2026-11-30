class_name PokemonSpecies
extends Resource

@export var dex_number: int = 0
@export var display_name: String = ""
@export var id: String = ""

@export var types: Array[Constants.PokemonType] = []
@export var sr: String = ""
@export var size_category: String = ""
@export var size_meters: float = 0.0
@export var min_level: int = 1
@export var egg_groups: Array[String] = []
@export var gender_male_pct: int = 50
@export var gender_female_pct: int = 50
@export var evolution_stage: int = 0
@export var armor_class: int = 10
@export var hit_points: int = 1
@export var hit_dice: String = "d6"
@export var movement: Dictionary = {}
@export var attributes: Dictionary = {}
@export var skills: Array[Constants.Skill] = []
@export var senses: Array[Dictionary] = []
@export var abilities: Array[String] = []
@export var hidden_ability: String = ""

@export var evolves_to: Array[String] = []
@export var evolution_level: int = -1
@export var evolution_points: int = 0

@export var level_moves: Dictionary = {}
@export var starting_moves: Array[String] = []
@export var tms: Array[String] = []
@export var egg_moves: Array[String] = []

@export var is_variant: bool = false
@export var variant_data: Dictionary = {}
## Metadados do variant_data (antes descartados pelo importer):
## "choose" = o jogador escolhe a forma ao criar; "default" = usa a forma padrão.
@export var variant_create_mode: String = "choose"
## false = formas temporárias (Aegislash, Castform, Meloetta, Deoxys...).
@export var variant_permanent: bool = true
## Sufixo do sprite (Silvally, Arceus).
@export var variant_sprite_suffix: String = ""

const _ATTR_KEYS := {
	"STR": Constants.Attribute.STR, "DEX": Constants.Attribute.DEX,
	"CON": Constants.Attribute.CON, "INT": Constants.Attribute.INT,
	"WIS": Constants.Attribute.WIS, "CHA": Constants.Attribute.CHA,
	"FOR": Constants.Attribute.STR, "DES": Constants.Attribute.DEX,
	"SAB": Constants.Attribute.WIS, "CAR": Constants.Attribute.CHA,
}

## Converte "STR" / "str" / 0 em Constants.Attribute (int). Retorna -1 se inválido.
static func normalize_attr_key(key: Variant) -> int:
	if key is int:
		return key
	if key is String or key is StringName:
		return _ATTR_KEYS.get(String(key).to_upper(), -1)
	return -1

func get_form_data(form_name: String = "") -> Dictionary:
	var base_data = {
		"display_name": display_name,
		"types": types.duplicate(),
		"attributes": attributes.duplicate(true),
		"movement": movement.duplicate(true),
		"level_moves": level_moves.duplicate(true),
		"starting_moves": starting_moves.duplicate(),
		"size_meters": size_meters,
		"size_category": size_category,
		"armor_class": armor_class,
		"hit_points": hit_points,
		"hit_dice": hit_dice,
		"tms": tms.duplicate(),
		"egg_moves": egg_moves.duplicate(),
		"senses": senses.duplicate(true),
		"abilities": abilities.duplicate(),
		"hidden_ability": hidden_ability,
		"min_level": min_level,
		"skills": skills.duplicate(),
		"sr": sr,
	}

	# Sem forma informada, usa a forma padrão. Necessário para espécies cuja velocidade
	# existe só no diff da forma padrão (Zapdos, Kyurem, Calyrex, Darmanitan...).
	var effective_form := form_name
	if effective_form.is_empty() and is_variant:
		effective_form = get_default_form_name()

	if is_variant and variant_data.has(effective_form):
		var diff: Dictionary = variant_data[effective_form].get("diff", {})
		_apply_diff(base_data, diff)
		base_data["display_name"] = variant_data[effective_form].get("display_name", display_name)

	return base_data

## Nome da variante marcada como padrão ("" se não houver).
func get_default_form_name() -> String:
	for key in variant_data:
		if variant_data[key].get("is_default", false):
			return String(key)
	return ""

func _apply_diff(base: Dictionary, diff: Dictionary) -> void:
	for key in diff:
		match key:
			"types":
				base["types"] = diff["types"].duplicate()
			"abilities":
				base["abilities"] = diff["abilities"].duplicate()
			"hidden_ability":
				base["hidden_ability"] = String(diff["hidden_ability"])
			"attributes":
				# O diff vem do JSON com chaves em texto ("STR"), mas o base usa o enum
				# Constants.Attribute (int). Normaliza para não criar chaves duplicadas.
				for attr_key in diff["attributes"]:
					var norm_key := normalize_attr_key(attr_key)
					if norm_key == -1:
						push_warning("Atributo desconhecido no diff: %s" % str(attr_key))
						continue
					base["attributes"][norm_key] = int(diff["attributes"][attr_key])
			"movement":
				for mov_key in diff["movement"]:
					base["movement"][mov_key] = diff["movement"][mov_key]
			"senses":
				base["senses"] = diff["senses"].duplicate(true)
			"skills":
				base["skills"] = diff["skills"].duplicate()
			"min_level":
				base["min_level"] = int(diff["min_level"])
			"armor_class":
				base["armor_class"] = int(diff["armor_class"])
			"hit_points":
				base["hit_points"] = int(diff["hit_points"])
			"hit_dice":
				base["hit_dice"] = String(diff["hit_dice"])
			"size_meters":
				base["size_meters"] = float(diff["size_meters"])
			"sr":
				base["sr"] = String(diff["sr"])
			"moves_diff":
				_apply_moves_diff(base, diff["moves_diff"])
			"level_moves":
				# Compatibilidade com um diff já normalizado por fora
				for lvl in diff["level_moves"]:
					base["level_moves"][int(lvl)] = diff["level_moves"][lvl]
			"starting_moves":
				base["starting_moves"] = diff["starting_moves"].duplicate()
			"tms":
				base["tms"] = diff["tms"].duplicate()
			"egg_moves":
				base["egg_moves"] = diff["egg_moves"].duplicate()
			_:
				# Fallback: chave desconhecida → copia cru
				base[key] = diff[key]

func _apply_moves_diff(base: Dictionary, moves_diff: Dictionary) -> void:
	# Level: mescla (níveis novos sobrepõem, níveis ausentes herdam do base)
	if moves_diff.has("level_moves"):
		for lvl in moves_diff["level_moves"]:
			base["level_moves"][int(lvl)] = moves_diff["level_moves"][lvl].duplicate()

	# Starting Moves: substituição total (a variante redefine a lista inteira)
	if moves_diff.has("starting_moves"):
		base["starting_moves"] = moves_diff["starting_moves"].duplicate()

	# TM / egg: substituição total (a variante redefine a lista inteira)
	if moves_diff.has("tms"):
		base["tms"] = moves_diff["tms"].duplicate()
	if moves_diff.has("egg_moves"):
		base["egg_moves"] = moves_diff["egg_moves"].duplicate()
