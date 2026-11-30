@tool
extends EditorScript

const INPUT_DIR = "res://data/json_pokemons/"
const OUTPUT_DIR = "res://data/pokemon/"
const EVOLVE_MAP_PATH = "res://data/json/evolve.json"

# Chaves de velocidade dos JSONs (comparadas em minúsculas, então "Fsp", "FSp" e
# "fsp" valem igual) -> tipo de movimento. Valores no JSON estão em pés.
const MOVEMENT_KEYS := {
	"wsp": Constants.Movement.WALKING, "walking speed": Constants.Movement.WALKING,
	"fsp": Constants.Movement.FLYING, "flying speed": Constants.Movement.FLYING,
	"swsp": Constants.Movement.SWIMMING, "ssp": Constants.Movement.SWIMMING,
	"swimming speed": Constants.Movement.SWIMMING,
	"clsp": Constants.Movement.CLIMBING, "csp": Constants.Movement.CLIMBING,
	"climbing speed": Constants.Movement.CLIMBING,
	"dsp": Constants.Movement.DIGGING, "digsp": Constants.Movement.DIGGING,
	"digging speed": Constants.Movement.DIGGING,
	"burrowing speed": Constants.Movement.DIGGING, # grafia real dos JSONs (32 espécies)
}
const FEET_TO_METERS := 0.3
const MOVES_DIR := "res://data/moves/"

# Erros de digitação conhecidos nos JSONs (Minccino traz "Persuaion").
const SKILL_ALIASES := {"Persuaion": "Persuasion"}

# Categorias de tamanho escritas em inglês em 18 JSONs -> nome em português.
const SIZE_CATEGORY_ALIASES := {
	"tiny": "miúdo", "small": "pequeno", "medium": "médio",
	"large": "grande", "huge": "enorme", "gargantuan": "imenso",
}

const TYPE_MAP := {
	"normal": Constants.PokemonType.NORMAL,
	"fogo": Constants.PokemonType.FIRE, "fire": Constants.PokemonType.FIRE,
	"agua": Constants.PokemonType.WATER, "water": Constants.PokemonType.WATER,
	"eletrico": Constants.PokemonType.ELECTRIC, "electric": Constants.PokemonType.ELECTRIC,
	"grama": Constants.PokemonType.GRASS, "planta": Constants.PokemonType.GRASS,
	"grass": Constants.PokemonType.GRASS,
	"gelo": Constants.PokemonType.ICE, "ice": Constants.PokemonType.ICE,
	"lutador": Constants.PokemonType.FIGHTING, "luta": Constants.PokemonType.FIGHTING,
	"fighting": Constants.PokemonType.FIGHTING,
	"venenoso": Constants.PokemonType.POISON, "veneno": Constants.PokemonType.POISON,
	"poison": Constants.PokemonType.POISON,
	"terra": Constants.PokemonType.GROUND, "terrestre": Constants.PokemonType.GROUND,
	"ground": Constants.PokemonType.GROUND,
	"voador": Constants.PokemonType.FLYING, "flying": Constants.PokemonType.FLYING,
	"psiquico": Constants.PokemonType.PSYCHIC, "psychic": Constants.PokemonType.PSYCHIC,
	"inseto": Constants.PokemonType.BUG, "bug": Constants.PokemonType.BUG,
	"pedra": Constants.PokemonType.ROCK, "rock": Constants.PokemonType.ROCK,
	"fantasma": Constants.PokemonType.GHOST, "ghost": Constants.PokemonType.GHOST,
	"dragao": Constants.PokemonType.DRAGON, "dragon": Constants.PokemonType.DRAGON,
	"sombrio": Constants.PokemonType.DARK, "noturno": Constants.PokemonType.DARK,
	"dark": Constants.PokemonType.DARK,
	"aco": Constants.PokemonType.STEEL, "steel": Constants.PokemonType.STEEL,
	"fada": Constants.PokemonType.FAIRY, "fairy": Constants.PokemonType.FAIRY,
}

const ACCENTS := {
	"á": "a", "à": "a", "â": "a", "ã": "a", "ä": "a", "é": "e", "è": "e", "ê": "e", "ë": "e",
	"í": "i", "ì": "i", "î": "i", "ï": "i", "ó": "o", "ò": "o", "ô": "o", "õ": "o", "ö": "o",
	"ú": "u", "ù": "u", "û": "u", "ü": "u", "ç": "c", "ñ": "n",
}

const SKILL_MAP := {
	"Acrobatics": Constants.Skill.ACROBACIA, "Athletics": Constants.Skill.ATLETISMO,
	"Nature": Constants.Skill.NATUREZA, "Deception": Constants.Skill.ENGANACAO,
	"Insight": Constants.Skill.INTUICAO, "Perception": Constants.Skill.PERCEPCAO,
	"Persuasion": Constants.Skill.PERSUASAO, "Stealth": Constants.Skill.FURTIVIDADE,
	"Animal Handling": Constants.Skill.ADESTRAR_ANIMAIS, "Arcana": Constants.Skill.ARCANISMO,
	"History": Constants.Skill.HISTORIA, "Investigation": Constants.Skill.INVESTIGACAO,
	"Medicine": Constants.Skill.MEDICINA, "Religion": Constants.Skill.RELIGIAO,
	"Survival": Constants.Skill.SOBREVIVENCIA, "Intimidation": Constants.Skill.INTIMIDACAO,
	"Performance": Constants.Skill.ATUACAO, "Sleight of Hand": Constants.Skill.PRESTIDIGITACAO
}

const SR_FRACTIONS := {0.125: "1/8", 0.25: "1/4", 0.5: "1/2"}

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUTPUT_DIR)

	if not FileAccess.file_exists(EVOLVE_MAP_PATH):
		push_error("evolve.json não encontrado em: " + EVOLVE_MAP_PATH)
		return

	if not DirAccess.dir_exists_absolute(INPUT_DIR):
		push_error("Pasta de entrada não encontrada: " + INPUT_DIR)
		return

	var evolve_by_name := {}
	var evolve_raw := _load_json(EVOLVE_MAP_PATH)
	for evo_key in evolve_raw:
		evolve_by_name[_norm(evo_key)] = evolve_raw[evo_key]

	var dir = DirAccess.open(INPUT_DIR)
	if not dir:
		push_error("Não foi possível abrir a pasta: " + INPUT_DIR)
		return

	var json_files: Array = Array(dir.get_files()).filter(func(f: String) -> bool:
		return f.ends_with(".json"))
	var name_to_id := {}
	for file in json_files:
		var norm_name := _norm(file.get_basename())
		if name_to_id.has(norm_name):
			push_warning("Dois arquivos com o mesmo nome normalizado (um sobrescreve o outro): \"%s\" e \"%s\"" % [name_to_id[norm_name], file.get_basename()])
		name_to_id[norm_name] = IdUtil.make_id(file.get_basename())

	var imported := 0
	var index_to_files := {}
	var all_species: Array[PokemonSpecies] = []
	var without_types: Array[String] = []
	for file in json_files:
		var json_path = INPUT_DIR + file
		var data = _load_json(json_path)
		if data.is_empty():
			continue

		var species_id = IdUtil.make_id(file.get_basename())

		var species = PokemonSpecies.new()

		species.id = species_id
		species.dex_number = int(data.get("index", 0))
		if not index_to_files.has(species.dex_number):
			index_to_files[species.dex_number] = []
		index_to_files[species.dex_number].append(file)
		species.display_name = file.get_basename()

		species.types.clear()
		for t in _parse_types(data.get("Type", data.get("Types", [])), file):
			species.types.append(t)
		if species.types.is_empty():
			without_types.append(file)

		var sr_val := float(data.get("SR", 0))
		species.sr = SR_FRACTIONS.get(sr_val, str(int(sr_val)))

		species.armor_class = int(data.get("AC", 10))
		species.hit_points = int(data.get("HP", 1))
		species.hit_dice = "d" + str(int(data.get("Hit Dice", 6)))
		if int(data.get("Hit Dice", 6)) <= 0:
			push_warning("[%s] Hit Dice = %s (dado inválido: \"%s\")" % [file, str(data.get("Hit Dice")), species.hit_dice])
		species.min_level = int(data.get("MIN LVL FD", 1))

		var size_info := _parse_size(String(data.get("size", "")))
		species.size_category = size_info["category"]
		species.size_meters = size_info["meters"]
		if species.size_meters <= 0.0:
			push_warning("[%s] tamanho sem medida em metros: \"%s\"" % [file, str(data.get("size", ""))])

		var attrs: Dictionary = data.get("attributes", {})
		for k in attrs:
			match k:
				"STR": species.attributes[Constants.Attribute.STR] = int(attrs[k])
				"DEX": species.attributes[Constants.Attribute.DEX] = int(attrs[k])
				"CON": species.attributes[Constants.Attribute.CON] = int(attrs[k])
				"INT": species.attributes[Constants.Attribute.INT] = int(attrs[k])
				"WIS": species.attributes[Constants.Attribute.WIS] = int(attrs[k])
				"CHA": species.attributes[Constants.Attribute.CHA] = int(attrs[k])
				_:
					push_warning("[%s] atributo desconhecido ignorado: \"%s\"" % [file, str(k)])

		species.skills.clear()
		for s in data.get("Skill", []):
			var skill_key := String(s).strip_edges()
			skill_key = SKILL_ALIASES.get(skill_key, skill_key)
			if SKILL_MAP.has(skill_key):
				species.skills.append(SKILL_MAP[skill_key])
			else:
				push_warning("[%s] perícia desconhecida ignorada: \"%s\"" % [file, str(s)])

		species.movement.clear()
		_apply_movement(species.movement, data)
		_warn_unknown_speed_keys(data, file)
		if species.movement.is_empty():
			push_warning("[%s] nenhuma velocidade importada (WSp/Fsp/...)" % file)

		species.senses.clear()
		for s in data.get("Senses", []):
			var sense_dict := _parse_sense(s)
			if sense_dict.get("type", -1) != -1:
				species.senses.append(sense_dict)
			else:
				push_warning("[%s] sentido desconhecido ignorado: \"%s\"" % [file, str(s)])

		species.abilities.clear()
		for a in data.get("Abilities", []):
			species.abilities.append(String(a))
		species.hidden_ability = String(data.get("Hidden Ability", ""))

		species.level_moves.clear()
		var moves_data: Dictionary = data.get("Moves", {})
		_apply_moves(species, moves_data)

		_apply_evolution(species, data, evolve_by_name.get(_norm(species.display_name), {}),
				name_to_id, file)

		# ---------- Variantes ----------
		species.is_variant = false
		species.variant_data.clear()
		if data.has("variant_data"):
			species.is_variant = true
			_import_variants(species, data, file)

		var out_path = OUTPUT_DIR + species_id + ".tres"
		var err = ResourceSaver.save(species, out_path)
		if err == OK:
			imported += 1
			all_species.append(species)
		else:
			push_error("Falha ao salvar %s: %s" % [out_path, error_string(err)])

	print("Importação concluída: %d espécies salvas." % imported)
	for idx in index_to_files:
		if index_to_files[idx].size() > 1:
			push_warning("Índice da Pokédex %d repetido em: %s" % [idx, index_to_files[idx]])
	_validate_move_refs(all_species)
	if not without_types.is_empty():
		push_warning("%d espécies ficaram SEM tipo: %s" % [without_types.size(), without_types])


# ---------- Variantes ----------

## Importa variant_data do JSON para o formato que PokemonSpecies._apply_diff()
## entende. Cada variante é armazenada como {"display_name", "diff"} e o
## `diff` é normalizado: as chaves crus do JSON ("Abilities", "Type", "Moves",
## "Senses", etc.) são convertidas para as chaves normalizadas usadas no
## form_data ("abilities", "types", "level_moves", "senses", etc.).
##
## Regras:
##   - `variants[default]` normalmente não tem `diff` → é a forma base, sem overrides.
##   - Se o `diff` de uma variante tiver "Moves", ele pode conter "Level",
##     "Starting Moves", "TM", "egg" — todos mesclados/substituídos conforme a regra
##     de PokemonSpecies._apply_diff().
##   - Se o `diff` NÃO tiver uma chave, o campo herda do base (comportamento do _apply_diff).
func _import_variants(species: PokemonSpecies, data: Dictionary, source: String) -> void:
	var vd: Dictionary = data["variant_data"]
	var variants: Dictionary = vd.get("variants", {})
	var default_key: String = String(vd.get("default", ""))

	# Metadados que o JSON traz e que antes eram descartados.
	# create_mode: "choose" (escolhe ao criar) ou "default" (usa a forma padrão);
	# permanent: false = forma temporária (Aegislash, Castform, Meloetta...).
	species.variant_create_mode = String(vd.get("create_mode", "choose"))
	species.variant_permanent = bool(vd.get("permanent", true))
	species.variant_sprite_suffix = String(vd.get("sprite_suffix", ""))

	for var_key in variants:
		var raw: Dictionary = variants[var_key]
		var display_name := String(raw.get("display", var_key))

		# A variante "default" (Greninja, Raticate) é a própria forma base.
		# Só guardamos ela se tiver um `diff` de fato (raro, mas possível).
		var raw_diff: Dictionary = raw.get("diff", {})
		var normalized := {}
		if not raw_diff.is_empty():
			normalized = _normalize_variant_diff(raw_diff, "%s / %s" % [source, var_key])

		species.variant_data[var_key] = {
			"display_name": display_name,
			"original_species": String(raw.get("original_species", var_key)),
			"diff": normalized,
			"is_default": var_key == default_key,
		}


## Converte um `diff` cru (formato JSON) para o formato do `form_data`
## que PokemonSpecies._apply_diff() sabe aplicar.
func _normalize_variant_diff(raw: Dictionary, source: String) -> Dictionary:
	var out := {}

	# Grupos de chaves que são tratados juntas
	_warn_unknown_speed_keys(raw, source)

	for key in raw:
		if _movement_type_for_key(String(key)) != -1:
			if not out.has("movement"):
				out["movement"] = {}
			_apply_movement(out["movement"], {key: raw[key]})
			continue

		match key:
			"Type", "Types":
				out["types"] = _parse_types(raw[key], source)
			"Abilities":
				var abs_arr: Array = []
				for a in raw[key]:
					abs_arr.append(String(a))
				out["abilities"] = abs_arr
			"Hidden Ability":
				out["hidden_ability"] = String(raw[key])
			"MIN LVL FD":
				out["min_level"] = int(raw[key])
			"AC":
				out["armor_class"] = int(raw[key])
			"HP":
				out["hit_points"] = int(raw[key])
			"Hit Dice":
				out["hit_dice"] = "d" + str(int(raw[key]))
			"SR":
				out["sr"] = SR_FRACTIONS.get(float(raw[key]), str(int(raw[key])))
			"attributes":
				var attrs := {}
				for k in raw[key]:
					attrs[k] = int(raw[key][k])
				out["attributes"] = attrs
			"Skill":
				var skills: Array = []
				for s in raw[key]:
					if SKILL_MAP.has(s):
						skills.append(SKILL_MAP[s])
				out["skills"] = skills
			"Senses":
				var senses: Array = []
				for s in raw[key]:
					var sense_dict := _parse_sense(s)
					if sense_dict.get("type", -1) != -1:
						senses.append(sense_dict)
				out["senses"] = senses
			"Moves":
				out["moves_diff"] = _normalize_variant_moves(raw[key])
			"size":
				var size_info := _parse_size(String(raw[key]))
				if size_info["meters"] > 0.0:
					out["size_meters"] = size_info["meters"]
				if not String(size_info["category"]).is_empty():
					out["size_category"] = size_info["category"]
			_:
				# Chave já normalizada (ex.: de um JSON antigo) → repassa como está.
				out[key] = raw[key]

	return out

## Normaliza o bloco "Moves" de uma variante. Diferente do Pokémon base,
## o `Moves` da variante pode trazer "Level", "Starting Moves", "TM" e "egg"
## diretamente no nível de `Moves` (sem o wrapper `Moves.Starting Moves`).
## Retornamos sempre no formato {"level_moves", "starting_moves", "tms", "egg_moves"},
## e só as chaves PRESENTES — o que não está presente herda do base via _apply_diff.
func _normalize_variant_moves(raw_moves: Dictionary) -> Dictionary:
	var out := {}

	if raw_moves.has("Level"):
		var lv: Dictionary = raw_moves["Level"]
		var lv_out := {}
		for lvl in lv:
			var arr: Array = []
			for m in lv[lvl]:
				arr.append(String(m))
			lv_out[int(lvl)] = arr
		out["level_moves"] = lv_out

	# Aceita tanto "Starting Moves" direto quanto dentro de "Moves.Starting Moves"
	if raw_moves.has("Starting Moves"):
		var sm: Array = []
		for m in raw_moves["Starting Moves"]:
			sm.append(String(m))
		out["starting_moves"] = sm

	if raw_moves.has("TM"):
		var tms: Array = []
		for tm in raw_moves["TM"]:
			tms.append("tm_" + str(int(tm)))
		out["tms"] = tms

	if raw_moves.has("egg"):
		var eggs: Array = []
		for em in raw_moves["egg"]:
			eggs.append(String(em))
		out["egg_moves"] = eggs

	return out


# ---------- Helpers reutilizáveis ----------

## Tipo de movimento (Constants.Movement) de uma chave de velocidade, ou -1.
## Ignora maiúsculas/minúsculas: o JSON do Pidgeot usa "Fsp", não "FSp".
func _movement_type_for_key(key: String) -> int:
	return MOVEMENT_KEYS.get(key.strip_edges().to_lower(), -1)

## Aplica as velocidades de um dicionário cru (JSON) num `movement` de PokemonSpecies.
## Aceita chaves abreviadas ("WSp", "Fsp", "SwSp", "ClSp"...) e por extenso
## ("Flying Speed"...). Converte pés -> metros. Valores 0 são ignorados.
func _apply_movement(movement: Dictionary, src: Dictionary) -> void:
	for key in src:
		var move_type := _movement_type_for_key(String(key))
		if move_type == -1:
			continue
		var feet := float(src[key])
		if feet <= 0.0:
			continue
		movement[move_type] = snappedf(feet * FEET_TO_METERS, 0.01)

## Avisa sobre chaves que parecem velocidade ("...sp" / "... speed") mas não estão
## em MOVEMENT_KEYS, para você descobrir grafias novas nos JSONs.
func _warn_unknown_speed_keys(raw: Dictionary, source: String) -> void:
	for key in raw:
		var k := String(key).strip_edges().to_lower()
		if _movement_type_for_key(k) != -1:
			continue
		if k.ends_with("sp") or k.ends_with(" speed"):
			push_warning("[%s] chave de velocidade desconhecida ignorada: \"%s\"" % [source, key])


## Interpreta "Médio (1,5 m)". Trata espaço não separável (U+00A0, usado em 1005 JSONs),
## "M" maiúsculo ("0,6M"), "1.2 m" e categorias em inglês ("Tiny" sem medida).
func _parse_size(text: String) -> Dictionary:
	var result := {"category": "", "meters": 0.0}
	var t := text.replace("\u00a0", " ").replace("\u202f", " ").strip_edges().to_lower()
	if t.is_empty():
		return result

	var re_cat := RegEx.new()
	re_cat.compile("^[a-zà-ÿ]+")
	var m_cat := re_cat.search(t)
	if m_cat:
		var cat := m_cat.get_string()
		result["category"] = SIZE_CATEGORY_ALIASES.get(cat, cat)

	var re_m := RegEx.new()
	re_m.compile("([0-9]+(?:[.,][0-9]+)?)\\s*m")
	var m_m := re_m.search(t)
	if m_m:
		result["meters"] = m_m.get_string(1).replace(",", ".").to_float()
	return result


## Confere se todos os nomes de moves das espécies existem em res://data/moves/
## (usando a mesma normalização do PokemonDB: IdUtil.make_id). Rode o
## import_moves.gd ANTES deste importer.
func _validate_move_refs(all_species: Array[PokemonSpecies]) -> void:
	var known := {}
	var dir := DirAccess.open(MOVES_DIR)
	if dir == null:
		push_warning("Pasta de moves não encontrada (%s); validação de moves ignorada." % MOVES_DIR)
		return
	for f in dir.get_files():
		if f.ends_with(".tres"):
			known[f.get_basename()] = true

	var unresolved := {} # nome -> [ids de espécies]
	for sp in all_species:
		for move_name in _collect_move_names(sp):
			if not known.has(IdUtil.make_id(move_name)):
				if not unresolved.has(move_name):
					unresolved[move_name] = []
				if sp.id not in unresolved[move_name]:
					unresolved[move_name].append(sp.id)

	if unresolved.is_empty():
		print("Validação de moves: todos os nomes existem em %s." % MOVES_DIR)
		return
	push_warning("%d nomes de moves das espécies não existem em %s:" % [unresolved.size(), MOVES_DIR])
	for move_name in unresolved:
		push_warning("  \"%s\" (id \"%s\") em %s" % [move_name, IdUtil.make_id(move_name), unresolved[move_name]])


func _collect_move_names(sp: PokemonSpecies) -> Array[String]:
	var names: Array[String] = []
	for lvl in sp.level_moves:
		for m in sp.level_moves[lvl]:
			names.append(String(m))
	for m in sp.starting_moves:
		names.append(String(m))
	for m in sp.egg_moves:
		names.append(String(m))
	for var_key in sp.variant_data:
		var md: Dictionary = sp.variant_data[var_key].get("diff", {}).get("moves_diff", {})
		for lvl in md.get("level_moves", {}):
			for m in md["level_moves"][lvl]:
				names.append(String(m))
		for m in md.get("starting_moves", []):
			names.append(String(m))
		for m in md.get("egg_moves", []):
			names.append(String(m))
	return names


func _apply_moves(species: PokemonSpecies, moves_data: Dictionary) -> void:
	for lvl in moves_data.get("Level", {}):
		var level_int: int = int(lvl)
		var moves_arr: Array = []
		for m in moves_data["Level"][lvl]:
			moves_arr.append(String(m))
		species.level_moves[level_int] = moves_arr

	species.starting_moves.clear()
	for m in moves_data.get("Starting Moves", []):
		species.starting_moves.append(String(m))

	species.tms.clear()
	for tm in moves_data.get("TM", []):
		species.tms.append("tm_" + str(int(tm)))

	species.egg_moves.clear()
	for em in moves_data.get("egg", []):
		species.egg_moves.append(String(em))


func _parse_sense(s: String) -> Dictionary:
	var sense_dict := {"type": -1, "range_m": 0.0}
	var range_val := 0
	if "Darkvision" in s:
		sense_dict["type"] = Constants.Senses.DARK
		range_val = _extract_ft(s)
	elif "Blindsight" in s:
		sense_dict["type"] = Constants.Senses.SONAR
		range_val = _extract_ft(s)
	elif "Tremorsense" in s:
		sense_dict["type"] = Constants.Senses.SEISMIC
		range_val = _extract_ft(s)
	elif "Truesight" in s:
		sense_dict["type"] = Constants.Senses.TRUE
		range_val = _extract_ft(s)
	if sense_dict["type"] != -1:
		sense_dict["range_m"] = range_val * 0.3
	return sense_dict


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Arquivo JSON não encontrado: " + path)
		return {}
	var file = FileAccess.open(path, FileAccess.READ)
	if not file:
		return {}
	var content = file.get_as_text()
	file.close()
	# Quebras de linha/tabs literais dentro de strings tornam o JSON inválido;
	# trocar por espaço é seguro (fora de strings já era espaço em branco).
	content = content.replace("\r", " ").replace("\n", " ").replace("\t", " ")
	var json = JSON.new()
	var err = json.parse(content)
	if err != OK:
		push_error("Erro ao fazer parse do JSON %s: %s" % [path, json.get_error_message()])
		return {}
	if not (json.data is Dictionary):
		push_error("JSON %s não é um objeto {...}" % path)
		return {}
	return json.data


func _extract_ft(s: String) -> int:
	var regex := RegEx.new()
	regex.compile("(\\d+)\\s*ft")
	var m = regex.search(s)
	if m:
		return int(m.get_string(1))
	return 0


func _norm(text: String) -> String:
	var out := ""
	for ch in text.to_lower():
		out += ACCENTS.get(ch, ch)
	var re := RegEx.new()
	re.compile("[^a-z0-9]")
	return re.sub(out, "", true)


func _parse_types(value, source: String) -> Array:
	var out: Array = []
	var word_re := RegEx.new()
	word_re.compile("[A-Za-zÀ-ÿ]+")
	for part in (value if value is Array else [value]):
		for m in word_re.search_all(str(part)):
			var word := m.get_string()
			var key := _norm(word)
			if not TYPE_MAP.has(key):
				push_warning("Tipo desconhecido '%s' em %s" % [word, source])
			elif TYPE_MAP[key] not in out:
				out.append(TYPE_MAP[key])
	return out


func _apply_evolution(species: PokemonSpecies, data: Dictionary, evo: Dictionary,
		name_to_id: Dictionary, source: String) -> void:
	if evo.is_empty():
		push_warning("%s: nome não encontrado no evolve.json (usando só o campo Evolve)." % source)
	species.evolves_to.clear()
	species.evolution_level = -1
	species.evolution_stage = int(evo.get("current_stage", 0))
	species.evolution_points = int(evo.get("points", 0))

	var targets: Array = evo.get("into", [])
	if targets.is_empty():
		var raw = data.get("Evolve", "")
		targets = raw if raw is Array else ([raw] if str(raw) != "" else [])

	for target in targets:
		var target_id: String = name_to_id.get(_norm(str(target)), "")
		if target_id.is_empty():
			push_warning("%s evolui para '%s', que não tem JSON na pasta de entrada." % [source, target])
			target_id = IdUtil.make_id(str(target))
		if target_id not in species.evolves_to:
			species.evolves_to.append(target_id)

	if not species.evolves_to.is_empty() and evo.has("level"):
		species.evolution_level = int(evo["level"])
