@tool
extends EditorScript
## Gera res://data/sprite_manifest.json a partir das imagens da nova fonte
## (ZORUA.png, ZORUA_1.png, ...) e das espécies já importadas (rode o importador antes).
##
## Como os sprites são ligados:
##   - NOME.png                -> sprite base da espécie.
##   - NOME_female.png         -> sprite feminino (guardado em "female").
##   - NOME_N.png (N = índice de forma do jogo: mega, regional, cosmética...):
##       * a espécie tem formas no JSON e a quantidade BATE com a de imagens numeradas
##         -> mapeia na ordem (forma -> imagem), em "forms".
##       * senão (megas, Alcremie, Unown... que o JSON não lista como forma, ou quantidades
##         diferentes) -> vão para "skins" com o número como nome; NADA é chutado.
##   - Correções manuais ficam em res://data/sprite_overrides.json (nunca é sobrescrito):
##       { "alcremie": {"skins": {"Creme de Baunilha / Morango": "ALCREMIE_1.png"}},
##         "slowbro":  {"forms": {"Slowbro de Galar": "SLOWBRO_2.png"}} }
##     "forms" é mesclado por chave; "skins" SUBSTITUI as aparências geradas da espécie.
##
## Saídas: sprite_manifest.json e sprite_manifest_report.txt (o que revisar), em res://data/.

const SPECIES_DIR := "res://data/pokemon/"
const SPRITE_DIR := "res://assets/pc_sprites/"  # mantenha igual a PokemonDB.SPRITE_DIR
const MANIFEST_PATH := "res://data/sprite_manifest.json"
const OVERRIDES_PATH := "res://data/sprite_overrides.json"
const REPORT_PATH := "res://data/sprite_manifest_report.txt"

## Imagens cujo nome difere do da espécie (nome normalizado da imagem -> da espécie).
const IMAGE_ALIASES := {"nidoranfe": "nidoranfemea", "nidoranma": "nidoranmacho"}
## Arquivos que não são de espécie (placeholder).
const IGNORED := ["000"]

func _run() -> void:
	var species_by_norm := {}  # nome normalizado -> PokemonSpecies
	var species_by_id := {}
	var dir := DirAccess.open(SPECIES_DIR)
	if not dir:
		push_error("Pasta de espécies não encontrada: " + SPECIES_DIR)
		return
	for file in dir.get_files():
		if not file.ends_with(".tres"):
			continue
		var sp = load(SPECIES_DIR + file)
		if sp is PokemonSpecies:
			species_by_id[sp.id] = sp
			species_by_norm[IdUtil.norm_name(sp.display_name)] = sp
			if not species_by_norm.has(IdUtil.norm_name(sp.id)):
				species_by_norm[IdUtil.norm_name(sp.id)] = sp

	# ---------- 1) Escanear imagens ----------
	var entries := {}  # id -> {"base": String, "female": String, "numbered": {int: String}}
	var unknown: Array[String] = []
	var ignored: Array[String] = []
	var number_re := RegEx.new()
	number_re.compile("^(.+)_(\\d+)$")

	var img_dir := DirAccess.open(SPRITE_DIR)
	if not img_dir:
		push_error("Pasta de imagens não encontrada: " + SPRITE_DIR)
		return
	for file in img_dir.get_files():
		if not file.ends_with(".png"):
			continue  # ignora os .import
		var stem := file.get_basename()
		if stem in IGNORED:
			ignored.append(file)
			continue

		var kind := "base"
		var name_part := stem
		var number := -1
		var m := number_re.search(stem)
		if m:
			kind = "numbered"
			name_part = m.get_string(1)
			number = int(m.get_string(2))
		elif stem.ends_with("_female"):
			kind = "female"
			name_part = stem.trim_suffix("_female")

		var key := IdUtil.norm_name(name_part)
		key = IMAGE_ALIASES.get(key, key)
		if not species_by_norm.has(key):
			unknown.append(file)
			continue
		var sid: String = species_by_norm[key].id
		if not entries.has(sid):
			entries[sid] = {"base": "", "female": "", "numbered": {}}
		match kind:
			"base": entries[sid]["base"] = file
			"female": entries[sid]["female"] = file
			"numbered": entries[sid]["numbered"][number] = file

	# ---------- 2) Montar o manifesto ----------
	var manifest := {}
	var auto_lines: Array[String] = []   # 1 forma x 1 imagem: sem ambiguidade de ordem
	var order_lines: Array[String] = []  # 2+ formas: mapeadas pela ordem do JSON, que pode não ser a do jogo
	var review_lines: Array[String] = []
	var no_image_forms: Array[String] = []
	var skins_only := 0
	for sid in entries:
		var e: Dictionary = entries[sid]
		var sp: PokemonSpecies = species_by_id[sid]
		var out := {}
		if e["base"] != "":
			out["base"] = e["base"]
		if e["female"] != "":
			out["female"] = e["female"]

		var numbers: Array = e["numbered"].keys()
		numbers.sort()
		var form_keys: Array[String] = []
		for form_key in sp.variant_data:
			if not sp.variant_data[form_key].get("is_default", false):
				form_keys.append(form_key)

		var forms := {}
		var skins := {}
		if numbers.is_empty():
			if not form_keys.is_empty():
				no_image_forms.append("%s: formas %s sem imagem numerada" % [sid, form_keys])
		elif form_keys.is_empty():
			for n in numbers:
				skins[str(n)] = e["numbered"][n]
			skins_only += 1
		elif form_keys.size() == numbers.size():
			for i in form_keys.size():
				forms[form_keys[i]] = e["numbered"][numbers[i]]
				var line := "%s: '%s' -> %s" % [sid, form_keys[i], e["numbered"][numbers[i]]]
				if form_keys.size() == 1:
					auto_lines.append(line)
				else:
					order_lines.append(line)
		else:
			for n in numbers:
				skins[str(n)] = e["numbered"][n]
			review_lines.append("%s: %d imagens numeradas %s x %d formas %s" % [
				sid, numbers.size(), numbers, form_keys.size(), form_keys])
		if not forms.is_empty():
			out["forms"] = forms
		if not skins.is_empty():
			out["skins"] = skins
		manifest[sid] = out

	# ---------- 3) Correções manuais ----------
	var overrides := _load_overrides()
	for sid in overrides:
		var o: Dictionary = overrides[sid]
		var entry: Dictionary = manifest.get(sid, {})
		for k in ["base", "female"]:
			if o.has(k):
				entry[k] = o[k]
		if o.has("forms"):
			var merged: Dictionary = entry.get("forms", {})
			merged.merge(o["forms"], true)
			entry["forms"] = merged
		if o.has("skins"):
			entry["skins"] = o["skins"].duplicate()
		manifest[sid] = entry

	# ---------- 4) Validar e gravar ----------
	var missing_files: Array[String] = []
	for sid in manifest:
		var files: Array = []
		for k in ["base", "female"]:
			if manifest[sid].has(k):
				files.append(manifest[sid][k])
		for group in ["forms", "skins"]:
			files.append_array(manifest[sid].get(group, {}).values())
		for img in files:
			if not FileAccess.file_exists(SPRITE_DIR + img):
				missing_files.append("%s -> %s" % [sid, img])

	var without_base: Array[String] = []
	for sid in species_by_id:
		if not manifest.has(sid) or not manifest[sid].has("base"):
			without_base.append(sid)

	var mf := FileAccess.open(MANIFEST_PATH, FileAccess.WRITE)
	mf.store_string(JSON.stringify(manifest, "  ", true))
	mf.close()
	if not FileAccess.file_exists(OVERRIDES_PATH):
		var of := FileAccess.open(OVERRIDES_PATH, FileAccess.WRITE)
		of.store_string("{}\n")
		of.close()

	var report := PackedStringArray()
	report.append("RESUMO: %d espécies com imagem | %d formas seguras | %d formas pela ordem do JSON (CONFIRA) | %d espécies só com aparências | %d a revisar"
			% [manifest.size(), auto_lines.size(), order_lines.size(), skins_only, review_lines.size()])
	_section(report, "ORDEM NÃO GARANTIDA: 2+ formas mapeadas pela ordem do JSON (o índice _N segue a ordem do JOGO; confira cada uma e corrija em sprite_overrides.json)", order_lines)
	_section(report, "FORMAS SEGURAS (1 forma, 1 imagem)", auto_lines)
	_section(report, "A REVISAR (quantidade de imagens x formas não bate; ficaram como aparências)", review_lines)
	_section(report, "FORMAS NO JSON SEM IMAGEM NUMERADA (usam o sprite base)", no_image_forms)
	_section(report, "ESPÉCIES SEM IMAGEM BASE", without_base)
	_section(report, "IMAGENS SEM ESPÉCIE CORRESPONDENTE", unknown)
	_section(report, "ARQUIVOS CITADOS NO MANIFESTO QUE NÃO EXISTEM", missing_files)
	_section(report, "IGNORADOS", ignored)
	var rf := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	rf.store_string("\n".join(report))
	rf.close()

	print("\n".join(report).substr(0, 1500))
	print("Manifesto salvo em ", MANIFEST_PATH, " | relatório completo em ", REPORT_PATH)
	EditorInterface.get_resource_filesystem().scan()

func _load_overrides() -> Dictionary:
	if not FileAccess.file_exists(OVERRIDES_PATH):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(OVERRIDES_PATH))
	if parsed is Dictionary:
		return parsed
	push_warning("sprite_overrides.json inválido; ignorado.")
	return {}

func _section(report: PackedStringArray, title: String, lines: Array) -> void:
	if lines.is_empty():
		return
	report.append("\n== %s (%d) ==" % [title, lines.size()])
	for l in lines:
		report.append("  " + str(l))
