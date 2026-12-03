class_name PokemonInstance
extends Resource

@export var species_id: String = ""
@export var form_name: String = ""
@export var nickname: String = ""

## FICHA: sexo do indivíduo. NONE = sem sexo / não definido (a ficha deixa alternar conforme a espécie).
enum Gender { NONE, MALE, FEMALE }
@export var gender: Gender = Gender.NONE
@export var level: int = 1

@export var max_hp: int = 1
@export var current_hp: int = 1
@export var temp_hp: int = 0

@export var nature: int = -1
@export var ability: String = ""
@export var known_moves: Array[String] = []
@export var learned_moves: Array[String] = []
@export var current_pp: Dictionary = {}
@export var held_item: String = ""

@export var stab: int = 1

@export var evs: Dictionary = {
	Constants.Attribute.STR: 0, Constants.Attribute.DEX: 0,
	Constants.Attribute.CON: 0, Constants.Attribute.INT: 0,
	Constants.Attribute.WIS: 0, Constants.Attribute.CHA: 0
}

@export var capture_level: int = 1

## XP total acumulado do Pokémon (a ficha mostra o progresso até o próximo nível).
@export var xp: int = 0

## Lealdade, de LOYALTY_MIN a LOYALTY_MAX. Por enquanto só é registrada: não altera nenhuma regra.
const LOYALTY_MIN := -3
const LOYALTY_MAX := 3
@export var loyalty: int = 0

## Dados para o PV com evolução (vazios = usa a forma atual, como num Pokémon que nunca evoluiu).
@export var origin_hit_points: int = 0
@export var origin_hit_dice: String = ""
@export var origin_min_level: int = 0
@export var origin_base_con: int = 0  # CON base da espécie de origem (0 = usa a forma atual)
## Uma entrada por evolução: {"level": nível em que evoluiu, "dice": dado de vida da nova forma}.
@export var evolution_log: Array = []
## Perícia proficiente ganha com lealdade +2 ou mais (-1 = ainda não escolhida).
## É guardada mesmo se a lealdade cair, para voltar a mesma perícia quando subir de novo.
@export var loyalty_skill: int = -1
## Perícia em que é especialista com lealdade +3 (precisa ser uma perícia treinada).
@export var loyalty_expertise: int = -1

const LOYALTY_NAMES := {
	-3: "Desleal", -2: "Indiferente", -1: "Chateado", 0: "Neutro",
	1: "Contente", 2: "Satisfeito", 3: "Leal",
}
## Resumo dos efeitos (a rolagem de d20 para obedecer NÃO está implementada).
const LOYALTY_EFFECTS := {
	-3: "Desleal: -1 em testes de resistência. (Falha de Move: rolagem não implementada.)",
	-2: "Indiferente: -1 em testes de resistência. (Falha de Move: rolagem não implementada.)",
	-1: "Chateado: -1 em testes de resistência.",
	0: "Neutro: sem modificadores.",
	1: "Contente: +1 em testes de resistência.",
	2: "Satisfeito: +1 em resistência, PV máx. +metade do nível (arred. p/ cima) e 1 perícia proficiente à escolha.",
	3: "Leal: +1 em resistência, PV máx. +nível, 1 perícia proficiente à escolha e especialista em 1 perícia proficiente.",
}

## Perícias treinadas além das que a espécie já tem (escolhidas na edição da ficha).
@export var extra_skills: Array[Constants.Skill] = []

@export var ivs: Dictionary = {
	Constants.Attribute.STR: 0, Constants.Attribute.DEX: 0,
	Constants.Attribute.CON: 0, Constants.Attribute.INT: 0,
	Constants.Attribute.WIS: 0, Constants.Attribute.CHA: 0
}

@export var bonus_points: Dictionary = {
	Constants.Attribute.STR: 0, Constants.Attribute.DEX: 0,
	Constants.Attribute.CON: 0, Constants.Attribute.INT: 0,
	Constants.Attribute.WIS: 0, Constants.Attribute.CHA: 0
}

@export var talents: Array[String] = []

## Armazena as escolhas feitas em talentos que exigem seleção.
## Ex: {"atleta": Constants.Attribute.DEX}
@export var talent_choices: Dictionary = {}

const EV_MAX_TOTAL := 10
const EV_MAX_PER_ATTR := 4
const EV_MAX_LEVEL := 20

const STAB_BONUS := {
	1: 0,  2: 0,  3: 1,  4: 1,
	5: 1,  6: 1,  7: 2,  8: 2,  9: 2,
	10: 2, 11: 3, 12: 3, 13: 3, 14: 3,
	15: 4, 16: 4, 17: 4, 18: 4, 19: 5,
	20: 5
}

## XP TOTAL necessário para ATINGIR cada nível (nível -> XP).
const XP_THRESHOLDS := {
	1: 0, 2: 200, 3: 800, 4: 2000, 5: 6000, 6: 12000, 7: 20000, 8: 30000,
	9: 44000, 10: 62000, 11: 82000, 12: 104000, 13: 128000, 14: 158000,
	15: 194000, 16: 234000, 17: 278000, 18: 326000, 19: 382000, 20: 450000
}

var _species: PokemonSpecies

func setup(p_species_id: String, p_form: String = "", p_level: int = 1,
		p_nature: int = -1, p_ability: String = "") -> void:
	species_id = p_species_id
	form_name = p_form
	level = p_level
	nature = p_nature
	ability = p_ability
	_load_species()
	refresh_learnable_moves()
	recalculate()

func _load_species() -> void:
	_species = PokemonDB.get_species(species_id)
	if not _species:
		push_error("Espécie não encontrada: " + species_id)

func get_species() -> PokemonSpecies:
	if _species == null and not species_id.is_empty():
		_load_species()
	return _species

func get_form_data() -> Dictionary:
	var sp := get_species()
	if not sp: return {}
	return sp.get_form_data(form_name)

func get_ability() -> String:
	if not ability.is_empty():
		return ability
	var abilities: Array = get_form_data().get("abilities", [])
	if abilities.is_empty():
		return ""
	return String(abilities[0])

func get_effective_attribute(attr: Constants.Attribute) -> int:
	if not get_species(): return 8
	
	var base_val: int = int(get_form_data().get("attributes", {}).get(attr, 8))
	
	if nature != -1:
		if Natures.get_plus(nature) == attr: base_val += 2
		if Natures.get_minus(nature) == attr: base_val -= 2
		
	base_val += int(ivs.get(attr, 0))
	base_val += int(evs.get(attr, 0))
	base_val += int(bonus_points.get(attr, 0))
	
	# Bônus fixos de talento
	for t_id in talents:
		if PokemonTalents.has_data(t_id):
			var t_bonus = PokemonTalents.get_attribute_bonus(t_id)
			if t_bonus.has(attr):
				base_val += int(t_bonus[attr])
			
			# Bônus de escolha (ex: Atleta que dá +1 FOR ou +1 DES)
			if t_bonus.has("choice") and talent_choices.get(t_id, -1) == attr:
				base_val += 1
	
	# Sem limite superior, apenas garante que não desça abaixo de 1
	return maxi(base_val, 1)

func get_attribute_modifier(attr: Constants.Attribute) -> int:
	return Constants.get_attribute_modifier(get_effective_attribute(attr))

func get_total_evs_spent() -> int:
	var total = 0
	for val in evs.values():
		total += int(val)
	return total

static func calc_ev_progression(p_capture_level: int) -> Dictionary:
	var lost := 0
	var remaining: Array[int] = []
	for lvl in range(2, EV_MAX_LEVEL + 1, 2):
		if lvl <= p_capture_level:
			lost += 1
		else:
			remaining.append(lvl)

	var result := {}
	if remaining.is_empty():
		return result

	var base_extra := lost / remaining.size()
	var leftover := lost % remaining.size()
	for lvl in remaining:
		result[lvl] = 1 + base_extra
	for i in range(leftover):
		result[remaining[remaining.size() - 1 - i]] += 1
	return result

func get_max_evs_allowed() -> int:
	if capture_level >= EV_MAX_LEVEL:
		return EV_MAX_TOTAL
	var total := 0
	var progression := calc_ev_progression(capture_level)
	for lvl in progression:
		if lvl <= level:
			total += int(progression[lvl])
	return mini(total, EV_MAX_TOTAL)

func get_unspent_evs() -> int:
	return maxi(get_max_evs_allowed() - get_total_evs_spent(), 0)

func get_loyalty_name() -> String:
	return String(LOYALTY_NAMES.get(loyalty, "Neutro"))

## Bônus (ou penalidade) em testes de resistência: +1 com lealdade positiva, -1 com negativa.
func get_loyalty_save_bonus() -> int:
	return signi(loyalty)

## +3: PV máximo + nível; +2: PV máximo + metade do nível (arredondado para cima).
func get_loyalty_hp_bonus() -> int:
	if loyalty >= 3:
		return level
	if loyalty >= 2:
		return ceili(level / 2.0)
	return 0

## Perícia especialista ativa (-1 se a lealdade não chega a +3 ou a perícia não é treinada).
func get_expert_skill() -> int:
	if loyalty >= 3 and loyalty_expertise != -1 and loyalty_expertise in get_trained_skills():
		return loyalty_expertise
	return -1

## XP em que o nível atual começa.
func get_xp_floor() -> int:
	return int(XP_THRESHOLDS.get(level, 0))

## XP necessário para o próximo nível (no nível máximo, devolve o piso do próprio nível).
func get_xp_ceiling() -> int:
	return int(XP_THRESHOLDS.get(mini(level + 1, EV_MAX_LEVEL), get_xp_floor()))

## Perícias que a espécie/forma já traz de fábrica.
func get_species_skills() -> Array:
	return get_form_data().get("skills", [])

## Perícias da espécie + as treinadas depois (sem repetir).
func get_trained_skills() -> Array:
	var out: Array = get_species_skills().duplicate()
	for s in extra_skills:
		if s not in out:
			out.append(s)
	if loyalty >= 2 and loyalty_skill != -1 and loyalty_skill not in out:
		out.append(loyalty_skill)
	return out

func is_skill_trained(skill: int) -> bool:
	return skill in get_trained_skills()

## Cópia só do que a edição da ficha mexe (e do que é preciso pra calcular em cima).
func duplicate_build() -> PokemonInstance:
	var c := PokemonInstance.new()
	c.species_id = species_id
	c.form_name = form_name
	c.nature = nature
	c.gender = gender
	c.capture_level = capture_level
	c.loyalty = loyalty
	c.origin_hit_points = origin_hit_points
	c.origin_hit_dice = origin_hit_dice
	c.origin_min_level = origin_min_level
	c.origin_base_con = origin_base_con
	c.evolution_log = evolution_log.duplicate(true)
	c.loyalty_skill = loyalty_skill
	c.loyalty_expertise = loyalty_expertise
	c.held_item = held_item
	c.level = level
	c.ability = ability
	c.ivs = ivs.duplicate()
	c.evs = evs.duplicate()
	c.bonus_points = bonus_points.duplicate()
	c.talent_choices = talent_choices.duplicate()
	for m in known_moves:
		c.known_moves.append(m)
	for t in talents:
		c.talents.append(t)
	for s in extra_skills:
		c.extra_skills.append(s)
	return c

## Evolui para outra espécie, mantendo nível, golpes, EVs, talentos, natureza e item.
## A habilidade só é mantida se a nova espécie também a tiver; o sexo é ajustado se preciso.
## new_form: forma da nova espécie ("" = a forma padrão dela).
func evolve_to(new_species_id: String, new_form: String = "") -> bool:
	var sp := PokemonDB.get_species(new_species_id)
	if sp == null:
		return false
	if not can_evolve_now():
		return false
	var old_ability := get_ability()
	if origin_hit_dice.is_empty():  # primeira evolução: guarda o PV/dado de vida da forma de origem
		var old_form := get_form_data()
		origin_hit_points = int(old_form.get("hit_points", 1))
		origin_hit_dice = String(old_form.get("hit_dice", "d6"))
		origin_min_level = maxi(1, int(old_form.get("min_level", 1)))
		origin_base_con = int(old_form.get("attributes", {}).get(Constants.Attribute.CON, 10))
	species_id = new_species_id
	form_name = new_form
	_load_species()
	var form := get_form_data()
	evolution_log.append({"level": level, "dice": String(form.get("hit_dice", "d6"))})
	var allowed: Array = form.get("abilities", []).duplicate()
	if String(form.get("hidden_ability", "")) != "":
		allowed.append(form["hidden_ability"])
	ability = old_ability if old_ability in allowed else ""
	var male_ok := sp.gender_male_pct > 0
	var female_ok := sp.gender_female_pct > 0
	if not male_ok and not female_ok:
		gender = Gender.NONE
	elif gender == Gender.MALE and not male_ok:
		gender = Gender.FEMALE
	elif gender == Gender.FEMALE and not female_ok:
		gender = Gender.MALE
	elif gender == Gender.NONE:
		gender = Gender.MALE if male_ok else Gender.FEMALE
	if loyalty_skill in get_species_skills():
		loyalty_skill = -1  # a nova espécie já tem essa perícia: escolher outra
	recalculate()
	return true

## Aplica neste Pokémon o resultado de uma edição (feita numa cópia de duplicate_build()).
## O PV atual é preservado (quem estava com 0 PV continua com 0).
func apply_build(src: PokemonInstance) -> void:
	var hp := current_hp
	if src.species_id != species_id or src.form_name != form_name:  # evoluiu
		species_id = src.species_id
		form_name = src.form_name
		_load_species()
	gender = src.gender
	nature = src.nature
	if src.level > level:  # subiu de nível: o XP sobe para o mínimo do novo nível (descer não mexe)
		xp = maxi(xp, int(XP_THRESHOLDS.get(src.level, xp)))
	loyalty = clampi(src.loyalty, LOYALTY_MIN, LOYALTY_MAX)
	loyalty_skill = src.loyalty_skill
	origin_hit_points = src.origin_hit_points
	origin_hit_dice = src.origin_hit_dice
	origin_min_level = src.origin_min_level
	origin_base_con = src.origin_base_con
	evolution_log = src.evolution_log.duplicate(true)
	loyalty_expertise = src.loyalty_expertise
	level = src.level
	ability = src.ability
	evs = src.evs.duplicate()
	bonus_points = src.bonus_points.duplicate()
	talent_choices = src.talent_choices.duplicate()
	known_moves.clear()
	for m in src.known_moves:
		known_moves.append(m)
	talents.clear()
	for t in src.talents:
		talents.append(t)
	extra_skills.clear()
	for s in src.extra_skills:
		extra_skills.append(s)
	refresh_learnable_moves()  # também ajusta os PP dos golpes novos/removidos
	recalculate()
	current_hp = maxi(hp, 0)

func get_armor_class() -> int:
	if not get_species(): return 10
	var base_ac: int = int(get_form_data().get("armor_class", 10))
	var nature_bonus: int = Natures.get_ac_bonus(nature) if nature != -1 else 0
	var ac_total = base_ac + nature_bonus
	
	# Bônus de talento: Aumento de CA (+1)
	if "aumento_ca" in talents:
		ac_total += 1
		
	return ac_total

## Ganho de PV por nível: metade do dado de vida + 1 + mod. de CON.
static func _hp_gain(dice: String, con_mod: int) -> int:
	return (int(dice.replace("d", "").to_int()) / 2) + 1 + con_mod

## PV base, nível a nível, respeitando a evolução:
##  - o HitPoints da espécie é o PV no nível MÍNIMO dela (min_level, como no Livro dos Pokémon:
##    "um Raichu selvagem no nível mínimo..."); cada nível seguinte ganha o dado de vida da forma que
##    o Pokémon tinha NAQUELE nível (o mod. de CON atual vale para todos, retroativo);
##  - ao evoluir (no nível L) ele ainda ganha o PV da forma antiga naquele nível, soma 2 x L de bônus,
##    e só a partir do nível L+1 passa a usar o dado de vida da nova forma.
func _compute_base_hp(con_mod: int, form_data: Dictionary) -> int:
	var hp := origin_hit_points if origin_hit_points > 0 else int(form_data.get("hit_points", 1))
	# O HitPoints da espécie já embute o mod. de CON BASE dela; o mod. de CON atual (EVs, natureza,
	# talentos...) vale retroativamente em TODOS os níveis, inclusive o inicial: troca um pelo outro.
	var base_con := origin_base_con if origin_base_con > 0 \
			else int(form_data.get("attributes", {}).get(Constants.Attribute.CON, 10))
	hp += con_mod - Constants.get_attribute_modifier(base_con)
	var dice := origin_hit_dice if not origin_hit_dice.is_empty() else String(form_data.get("hit_dice", "d6"))
	var start := origin_min_level if origin_min_level > 0 else maxi(1, int(form_data.get("min_level", 1)))
	var evo_at := {}  # nível -> dado de vida da forma evoluída
	for e in evolution_log:
		evo_at[int(e["level"])] = String(e["dice"])
	for lvl in range(start, level + 1):
		if lvl > start:
			hp += _hp_gain(dice, con_mod)
		if evo_at.has(lvl):
			hp += 2 * lvl
			dice = evo_at[lvl]
	return hp

## Evolução só no momento do nível, e no máximo uma vez por nível.
func can_evolve_now() -> bool:
	for e in evolution_log:
		if int(e["level"]) >= level:
			return false
	return true

func recalculate() -> void:
	if not get_species(): return
	var form_data := get_form_data()
	var con_mod := get_attribute_modifier(Constants.Attribute.CON)
	max_hp = _compute_base_hp(con_mod, form_data) + get_loyalty_hp_bonus()
	
	# Bônus de talento: Robusto (+2 PV por nível)
	if "robusto" in talents:
		max_hp += 2 * level
		
	current_hp = current_hp if current_hp > 0 else max_hp  # sem teto: pode passar do máximo
	stab = STAB_BONUS.get(level, 1)

func refresh_learnable_moves() -> void:
	var form_data := get_form_data()
	if form_data.is_empty(): return

	learned_moves.clear()

	for m in form_data.get("starting_moves", []):
		_add_normalized_move(m)

	for lvl in form_data.get("level_moves", {}):
		if int(lvl) <= level:
			for m in form_data["level_moves"][lvl]:
				_add_normalized_move(m)

	for m in form_data.get("tms", []):
		_add_normalized_move(m)

	for m in form_data.get("egg_moves", []):
		_add_normalized_move(m)

	if known_moves.is_empty():
		var max_known = get_max_known_moves()
		for i in range(mini(max_known, learned_moves.size())):
			known_moves.append(learned_moves[i])

	refresh_pp_from_moves()

func get_available_moves() -> Dictionary:
	var form_data := get_form_data()
	var available := {
		"level": [],
		"egg": [],
		"tm": []
	}
	
	for lvl in form_data.get("level_moves", {}):
		if int(lvl) <= level:
			for m in form_data["level_moves"][lvl]:
				var id := normalize_move_id(m)
				if id not in available["level"]:
					available["level"].append(id)
					
	for m in form_data.get("egg_moves", []):
		var id := normalize_move_id(m)
		if id not in available["egg"]:
			available["egg"].append(id)
			
	for m in form_data.get("tms", []):
		available["tm"].append(m) 
		
	return available

func get_max_known_moves() -> int:
	return 5 if "move_extra" in talents else 4

func learn_tm(tm_number: int, slot_index: int = -1) -> bool:
	var form_data = get_form_data()
	var tm_string = "tm_" + str(tm_number)
	
	var can_learn = false
	for tm in form_data.get("tms", []):
		if String(tm) == tm_string or String(tm) == "tm_0" + str(tm_number):
			can_learn = true
			break
			
	if not can_learn:
		return false
		
	var move_id = TmData.get_move_id(tm_number)
	if move_id == "": return false
	
	if slot_index == -1:
		if known_moves.size() < get_max_known_moves():
			known_moves.append(move_id)
		else:
			return false
	else:
		if slot_index >= 0 and slot_index < known_moves.size():
			known_moves[slot_index] = move_id
		else:
			return false
			
	refresh_pp_from_moves()
	return true

func _add_normalized_move(raw_name: String) -> void:
	var id := normalize_move_id(raw_name)
	if not id.is_empty() and id not in learned_moves:
		learned_moves.append(id)

static func normalize_move_id(raw: String) -> String:
	return IdUtil.make_id(raw)

func refresh_pp_from_moves() -> void:
	for id in current_pp.keys():
		if id not in known_moves:
			current_pp.erase(id)

	for id in known_moves:
		if not current_pp.has(id):
			var max_pp := get_move_max_pp(id)
			current_pp[id] = max_pp

func get_move_max_pp(move_id: String) -> int:
	var move := PokemonDB.get_move(move_id)
	if move == null: return 0
	var max_pp = move.pp
	
	if "incansavel" in talents:
		max_pp += 1
		
	return max_pp

func get_move_current_pp(move_id: String) -> int:
	return int(current_pp.get(move_id, 0))

func get_known_moves_data() -> Array[MoveData]:
	var out: Array[MoveData] = []
	for id in known_moves:
		var move := PokemonDB.get_move(id)
		if move != null:
			out.append(move)
	return out

func spend_pp(move_id: String, amount: int = 1) -> bool:
	if amount <= 0: return true
	var current := get_move_current_pp(move_id)
	if current < amount: return false
	current_pp[move_id] = current - amount
	return true

func restore_pp(move_id: String, amount: int) -> void:
	if amount <= 0: return
	var max_pp := get_move_max_pp(move_id)
	var current := get_move_current_pp(move_id)
	current_pp[move_id] = mini(current + amount, max_pp)

func restore_all_pp_of_move(move_id: String) -> void:
	current_pp[move_id] = get_move_max_pp(move_id)

func restore_all_pp() -> void:
	for id in known_moves:
		current_pp[id] = get_move_max_pp(id)

func is_out_of_pp() -> bool:
	for id in known_moves:
		if get_move_current_pp(id) > 0: return false
	return true

func get_display_name() -> String:
	if not nickname.is_empty(): return nickname
	var sp := get_species()
	return get_species_display_name()

## Nome da espécie com a forma, sem repetir:
## "Greninja" (forma igual à espécie), "Rapidash de Galar" (forma já contém o nome),
## "Aegislash (Blade)" (forma com nome próprio).
func get_species_display_name() -> String:
	var sp := get_species()
	var nm := sp.display_name if sp else species_id
	if form_name.is_empty() or form_name.to_lower() == nm.to_lower():
		return nm
	if form_name.to_lower().begins_with(nm.to_lower()):
		return form_name
	return "%s (%s)" % [nm, form_name]

func get_sprite() -> Texture2D:
	return PokemonDB.get_sprite(species_id, form_name, "", gender == Gender.FEMALE)

func get_full_info() -> Dictionary:
	var form_data := get_form_data()
	return {
		"name": get_display_name(), "species": species_id, "form": form_name,
		"level": level, "nature": Natures.get_display_name(nature) if nature != -1 else "—",
		"ability": get_ability(), "ac": get_armor_class(),
		"hp": [current_hp, max_hp], "pp_out": is_out_of_pp()
	}

# --- Métodos de Talentos ---

func get_max_talents_allowed() -> int:
	var count = 0
	if level >= 4: count += 1
	if level >= 8: count += 1
	if level >= 12: count += 1
	if level >= 16: count += 1
	if level >= 20: count += 1
	return count

func can_learn_talent(talent_id: String) -> bool:
	if not PokemonTalents.has_data(talent_id): return false
	if talent_id in talents: return false
	
	var prereq = PokemonTalents.get_prerequisite(talent_id)
	if prereq != "":
		if "nível 8" in prereq.to_lower() and level < 8:
			return false
		if "voo" in prereq.to_lower():
			if not get_form_data().get("movement", {}).has(Constants.Movement.FLYING):
				return false
		if "natação" in prereq.to_lower():
			if not get_form_data().get("movement", {}).has(Constants.Movement.SWIMMING):
				return false
		if "escavação" in prereq.to_lower():
			if not get_form_data().get("movement", {}).has(Constants.Movement.DIGGING):
				return false
				
	return true

func add_talent(talent_id: String) -> bool:
	if not can_learn_talent(talent_id): return false
	if talents.size() >= get_max_talents_allowed(): return false
	talents.append(talent_id)
	recalculate()
	return true

func replace_talent(slot_index: int, new_talent_id: String) -> bool:
	if not PokemonTalents.has_data(new_talent_id): return false
	
	if slot_index >= 0 and slot_index < talents.size():
		var old_talent = talents[slot_index]
		if old_talent == new_talent_id: return true
		talents[slot_index] = new_talent_id
	else:
		talents.append(new_talent_id)
		
	recalculate()
	return true
