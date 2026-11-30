class_name IdUtil
extends RefCounted

## Fonte única de normalização de ids (usada por moves, TM e importers).
##
## Regras: minúsculas; apóstrofo (reto ou curvo ’) e ponto removidos;
## espaço e hífen viram "_". Exemplos:
##   "Will-O-Wisp"      -> "will_o_wisp"
##   "King's Shield"    -> "kings_shield"
##   "Nature’s Madness" -> "natures_madness"   (os JSONs de espécies usam ’)
##   "Double-Edge"      -> "double_edge"
static func make_id(raw: String) -> String:
	var s := raw.strip_edges().to_lower()
	s = s.replace("’", "").replace("'", "").replace(".", "")
	s = s.replace(" ", "_").replace("-", "_")
	while "__" in s:
		s = s.replace("__", "_")
	return s


const _ACCENTS := {
	"á": "a", "à": "a", "â": "a", "ã": "a", "ä": "a", "é": "e", "è": "e", "ê": "e", "ë": "e",
	"í": "i", "ì": "i", "î": "i", "ï": "i", "ó": "o", "ò": "o", "ô": "o", "õ": "o", "ö": "o",
	"ú": "u", "ù": "u", "û": "u", "ü": "u", "ç": "c", "ñ": "n",
}

## Só [a-z0-9], sem acento: "Flabébé" -> "flabebe", "Sirfetch'd" -> "sirfetchd", "MR_MIME" -> "mrmime".
## Serve para casar o MESMO nome escrito de formas diferentes (imagens x espécies x evolve.json).
## Diferente de make_id(), não preserva separadores.
static func norm_name(raw: String) -> String:
	var out := ""
	for ch in raw.to_lower():
		out += _ACCENTS.get(ch, ch)
	var re := RegEx.new()
	re.compile("[^a-z0-9]")
	return re.sub(out, "", true)
