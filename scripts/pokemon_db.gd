extends Node
## Autoload global: carrega e mantém em cache todas as PokemonSpecies e MoveData.

const SPECIES_DIR := "res://data/pokemon/"
const MOVES_DIR := "res://data/moves/"
const SPRITE_DIR := "res://assets/pc_sprites/"

var _species: Dictionary = {}
var _moves: Dictionary = {} # { "tackle": MoveData, ... }
## Manifesto gerado por tools/build_sprite_manifest.gd:
## { id: {"base": "ZORUA.png", "forms": {forma: arquivo}, "skins": {aparência: arquivo}, "female": arquivo} }
const MANIFEST_PATH := "res://data/sprite_manifest.json"
## Retratos de frente (ficha do Pokémon). Mesmos nomes de arquivo do manifesto, em outra pasta.
const PORTRAIT_DIR := "res://assets/front/"

var _manifest: Dictionary = {}
var _portrait_cache: Dictionary = {}    # arquivo -> Texture2D (ou null)
var _sprite_cache: Dictionary = {}      # arquivo -> Texture2D (ou null se não existir)
var _sprite_requested: Dictionary = {}  # arquivo -> caminho, com carregamento em thread em andamento
var _loaded: bool = false

func _ready() -> void:
	_load_all_data()
	# Sprites carregam em threads enquanto o jogo inicia; quando o popup de Pokémon
	# abrir, já estão prontos e a main thread não decodifica nenhum PNG.
	request_all_sprites.call_deferred()
	_start_sprite_timer()

# ---------- Carregamento ----------

func _load_all_data() -> void:
	if _loaded: return
	_load_manifest()
	_load_all_species()
	_load_all_moves()
	_loaded = true

func _load_all_species() -> void:
	var dir = DirAccess.open(SPECIES_DIR)
	if not dir:
		push_error("PokemonDB: pasta de espécies não encontrada: " + SPECIES_DIR)
		return
	
	var count := 0
	for file in dir.get_files():
		if not file.ends_with(".tres"): continue
		var path = SPECIES_DIR + file
		var species = load(path)
		if species is PokemonSpecies:
			_species[species.id] = species
			count += 1
	print("[PokemonDB] Carregadas %d espécies." % count)

func _load_all_moves() -> void:
	var dir = DirAccess.open(MOVES_DIR)
	if not dir:
		push_warning("PokemonDB: pasta de moves não encontrada: " + MOVES_DIR)
		return

	var count := 0
	for file in dir.get_files():
		if not file.ends_with(".tres"): continue
		var path = MOVES_DIR + file
		var move = load(path)
		if move is MoveData:
			_moves[move.id] = move
			count += 1
	print("[PokemonDB] Carregados %d Moves." % count)

# ---------- Consultas (Espécies) ----------

func get_species(id: String) -> PokemonSpecies:
	if not _loaded: _load_all_data()
	return _species.get(id, null)

func get_all_species() -> Array:
	if not _loaded: _load_all_data()
	return _species.values()

func has_species(id: String) -> bool:
	if not _loaded: _load_all_data()
	return _species.has(id)

# ---------- Consultas (Moves) ----------

func get_move(id: String) -> MoveData:
	var normalized_id = IdUtil.make_id(id)
	if not _loaded: _load_all_data()
	return _moves.get(normalized_id, null)

func get_all_moves() -> Array:
	if not _loaded: _load_all_data()
	return _moves.values()

func has_move(id: String) -> bool:
	if not _loaded: _load_all_data()
	return _moves.has(IdUtil.make_id(id))

## Atalho para buscar o Move real a partir do número da TM
func get_move_from_tm(tm_number: int) -> MoveData:
	var move_id = TmData.get_move_id(tm_number)
	if move_id == "": return null
	return get_move(move_id)

# ---------- Sprites ----------
# Cada sprite é identificado pelo NOME DO ARQUIVO. A escolha do arquivo segue:
#   aparência (skin) -> forma (form) -> sprite base da espécie -> "<id>.png" (sem manifesto).
# Formas/aparências sem imagem caem no sprite base, então nunca falta imagem.

func _load_manifest() -> void:
	if not FileAccess.file_exists(MANIFEST_PATH):
		return  # sem manifesto: vale o nome "<id>.png"
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if parsed is Dictionary:
		_manifest = parsed
	else:
		push_warning("PokemonDB: manifesto de sprites inválido: " + MANIFEST_PATH)

## Nome do arquivo de sprite para (espécie, forma, aparência).
func get_sprite_file(id: String, form: String = "", skin: String = "", female: bool = false) -> String:
	var entry: Dictionary = _manifest.get(id, {})
	if not skin.is_empty() and entry.get("skins", {}).has(skin):
		return entry["skins"][skin]
	if not form.is_empty() and entry.get("forms", {}).has(form):
		return entry["forms"][form]
	if female and entry.has("female"):
		return entry["female"]
	return entry.get("base", id + ".png")

## Aparências (só visuais, sem efeito nas regras) disponíveis para a espécie.
func get_skins(id: String) -> Array:
	return _manifest.get(id, {}).get("skins", {}).keys()

## Versão síncrona: usa o cache e, se o carregamento em thread já foi pedido, espera
## só o que falta. Prefira get_sprite_if_ready() em telas com muitos sprites.
func get_sprite(id: String, form: String = "", skin: String = "", female: bool = false) -> Texture2D:
	var file := get_sprite_file(id, form, skin, female)
	if _sprite_cache.has(file):
		return _sprite_cache[file]
	var path := SPRITE_DIR + file
	if _sprite_requested.has(file):
		var threaded = ResourceLoader.load_threaded_get(path)  # só bloqueia se ainda não terminou
		_sprite_requested.erase(file)
		_sprite_cache[file] = threaded
		return threaded
	var tex = load(path) if ResourceLoader.exists(path) else null
	_sprite_cache[file] = tex
	return tex

## Retrato de frente (pasta PORTRAIT_DIR), para uma única ficha aberta por vez (carrega na hora).
## Devolve null se não houver arquivo; quem chama pode cair no sprite de PC.
func get_portrait(id: String, form: String = "", skin: String = "", female: bool = false) -> Texture2D:
	var file := get_sprite_file(id, form, skin, female)
	if _portrait_cache.has(file):
		return _portrait_cache[file]
	var path := PORTRAIT_DIR + file
	var tex = load(path) if ResourceLoader.exists(path) else null
	_portrait_cache[file] = tex
	return tex

## Enfileira o carregamento do sprite em segundo plano (não bloqueia).
func request_sprite(id: String, form: String = "", skin: String = "") -> void:
	_request_file(get_sprite_file(id, form, skin))

func _request_file(file: String) -> void:
	if _sprite_cache.has(file) or _sprite_requested.has(file):
		return
	var path := SPRITE_DIR + file
	if not ResourceLoader.exists(path):
		_sprite_cache[file] = null
		return
	_sprite_requested[file] = path
	ResourceLoader.load_threaded_request(path)

## Pede o sprite base e os das formas de todas as espécies (as aparências carregam sob demanda).
func request_all_sprites() -> void:
	for id in _species:
		_request_file(get_sprite_file(id))
		for file in _manifest.get(id, {}).get("forms", {}).values():
			_request_file(file)

## Devolve o sprite se já estiver pronto; senão null. Nunca bloqueia.
## Use is_sprite_pending() para distinguir "ainda carregando" de "sem sprite".
func get_sprite_if_ready(id: String, form: String = "", skin: String = "") -> Texture2D:
	var file := get_sprite_file(id, form, skin)
	if not _sprite_cache.has(file) and not _sprite_requested.has(file):
		_request_file(file)
	if _sprite_cache.has(file):
		return _sprite_cache[file]
	var path: String = _sprite_requested.get(file, "")
	if path.is_empty():
		return null
	match ResourceLoader.load_threaded_get_status(path):
		ResourceLoader.THREAD_LOAD_LOADED:
			var tex = ResourceLoader.load_threaded_get(path)
			_sprite_requested.erase(file)
			_sprite_cache[file] = tex
			return tex
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_sprite_requested.erase(file)
			_sprite_cache[file] = null
	return null

func is_sprite_pending(id: String, form: String = "", skin: String = "") -> bool:
	return _sprite_requested.has(get_sprite_file(id, form, skin))

# ---------- Animação dos sprites ----------
# Os arquivos são spritesheets com quadros QUADRADOS lado a lado (128×64 = 2 quadros de 64×64).
# Um único Timer troca o quadro de todos os TextureRect registrados, em sincronia: não há
# um timer nem um nó extra por sprite, então 1000+ sprites no popup não pesam.

const SPRITE_FRAME_TIME := 0.5  # segundos por quadro

var sprite_frame := 0
var _frames_cache := {}  # sheet.get_instance_id() -> Array[Texture2D]
var _animated := {}      # rect.get_instance_id() -> Array[Texture2D] que ele alterna

func _start_sprite_timer() -> void:
	var timer := Timer.new()
	timer.wait_time = SPRITE_FRAME_TIME
	timer.autostart = true
	timer.timeout.connect(_on_sprite_tick)
	add_child(timer)

## Fatia a spritesheet em quadros (largura do quadro = altura da imagem).
## Imagem quadrada = 1 quadro (devolve a própria textura).
func get_frames(sheet: Texture2D) -> Array[Texture2D]:
	var frames: Array[Texture2D] = []
	if sheet == null:
		return frames
	var key := sheet.get_instance_id()
	if _frames_cache.has(key):
		return _frames_cache[key]
	var frame_size := sheet.get_height()
	var count := maxi(1, floori(sheet.get_width() / float(frame_size))) if frame_size > 0 else 1
	if count == 1:
		frames.append(sheet)
	else:
		for i in count:
			var frame := AtlasTexture.new()
			frame.atlas = sheet
			frame.region = Rect2(i * frame_size, 0, frame_size, frame_size)
			frame.filter_clip = true  # sem "vazamento" do quadro vizinho
			frames.append(frame)
	_frames_cache[key] = frames
	return frames

## Mostra a spritesheet no TextureRect e a anima. Chame de novo para trocar de sprite;
## com `sheet` nulo limpa. Se a textura do rect for trocada por fora (ex.: `rect.texture = null`),
## a animação é abandonada sozinha.
## pixelated: filtro "nearest" (pixel art nítida em qualquer escala).
func show_sprite(rect: TextureRect, sheet: Texture2D, pixelated: bool = true) -> void:
	_animated.erase(rect.get_instance_id())
	if sheet == null:
		rect.texture = null
		return
	if pixelated:
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var frames := get_frames(sheet)
	rect.texture = frames[sprite_frame % frames.size()]
	if frames.size() > 1:
		_animated[rect.get_instance_id()] = frames

func _on_sprite_tick() -> void:
	sprite_frame += 1
	for id in _animated.keys():
		var rect = instance_from_id(id)
		var frames: Array = _animated[id]
		if not is_instance_valid(rect) or not frames.has(rect.texture):
			_animated.erase(id)  # liberado, ou a textura foi trocada por fora
		elif rect.is_visible_in_tree():  # oculto (ex.: popup fechado) não gasta nada
			rect.texture = frames[sprite_frame % frames.size()]

func get_all_ids() -> Array:
	if not _loaded: _load_all_data()
	return _species.keys()
