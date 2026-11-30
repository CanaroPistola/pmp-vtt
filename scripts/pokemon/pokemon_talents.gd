class_name PokemonTalents
extends RefCounted

## Catálogo de Talentos que um Pokémon pode aprender nos níveis 4, 8, 12, 16 e 20.
const DATA := {
	"acrobata": {
		"display_name": "Acrobata",
		"description": "Aumente seu valor de Destreza em 1. Você ganha proficiência na perícia Acrobacia. Se já for proficiente, passa a ser especialista, podendo aplicar o dobro do seu bônus de proficiência nos testes realizados com ela. Como uma ação bônus, você pode fazer um teste de Destreza (Acrobacia) CD 15. Se você for bem-sucedido, o terreno difícil não lhe custará movimento extra até o final do turno atual.",
		"attr_bonus": {Constants.Attribute.DEX: 1},
		"prerequisite": ""
	},
	"adepto_de_terreno": {
		"display_name": "Adepto de Terreno",
		"description": "Seu Pokémon é especialmente habilidoso ao lutar em um terreno específico. Escolha um dos seguintes terrenos ao selecionar este talento: Costeiro, Pântano, Floresta, Ártico, Deserto, Pastagem, Colina, Montanha, Subaquático. Seu Pokémon ganha +2 nas jogadas de ataque quando estiver neste terreno.",
		"attr_bonus": {},
		"prerequisite": ""
	},
	"alerta": {
		"display_name": "Alerta",
		"description": "Você recebe +5 de bônus em iniciativa. Você não pode ser surpreso enquanto estiver consciente. Outras criaturas não ganham vantagem nas jogadas de ataque contra você por estarem escondidas de você.",
		"attr_bonus": {},
		"prerequisite": ""
	},
	"atacante_bestial": {
		"display_name": "Atacante Bestial",
		"description": "Uma vez por turno, quando você rolar o dano para um ataque corpo a corpo, você pode jogar novamente os dados de dano e usar qualquer dos valores. Esta habilidade é cumulativa com outras fontes que permitam rolar os dados de dano mais de uma vez e escolher o valor.",
		"attr_bonus": {},
		"prerequisite": ""
	},
	"atleta": {
		"display_name": "Atleta",
		"description": "Aumente seu valor de Força ou Destreza em 1. Quando você estiver caído, se levantar requer apenas 1,5 metro do seu deslocamento. Escalar não custa movimento adicional a você. Você pode realizar um salto em distância correndo ou um salto em altura correndo se movendo apenas um passo de ajuste de 1,5 metro, ao invés de 3 metros.",
		"attr_bonus": {"choice": [Constants.Attribute.STR, Constants.Attribute.DEX]},
		"prerequisite": ""
	},
	"ator": {
		"display_name": "Ator",
		"description": "Aumente seu valor de Carisma em 1. Você tem vantagem em testes de Carisma (Atuação) e Carisma (Enganação) quando você estiver tentando se passar por uma pessoa diferente. Você pode imitar a articulação de outra pessoa ou os sons feitos por outras criaturas.",
		"attr_bonus": {Constants.Attribute.CHA: 1},
		"prerequisite": ""
	},
	"controlador_de_area": {
		"display_name": "Controlador de Área",
		"description": "Os Moves em área (como linhas, cones e círculos) usados por este Pokémon têm o alcance dobrado. Além disso, você pode ajustar livremente o tamanho da área de efeito, reduzindo-a até o valor desejado.",
		"attr_bonus": {},
		"prerequisite": ""
	},
	"corpo_apto": {
		"display_name": "Corpo Apto",
		"description": "O corpo deste Pokémon é treinado para aprender e lutar contra doenças por longos períodos de tempo. O status \"Período de Carência\" para este Pokémon é estendido por três rodadas após ser curado da condição.",
		"attr_bonus": {},
		"prerequisite": ""
	},
	"dedos_rapidos": {
		"display_name": "Dedos Rápidos",
		"description": "Aumente seu valor de Destreza em 1. Você ganha proficiência na perícia Prestidigitação. Se já for proficiente, passa a ser especialista, podendo aplicar o dobro do seu bônus de proficiência nos testes realizados com ela. Como uma ação bônus, você pode fazer um teste de Destreza (Prestidigitação) para plantar algo em outra pessoa, esconder um objeto em uma criatura, levantar uma bolsa ou tirar algo do bolso.",
		"attr_bonus": {Constants.Attribute.DEX: 1},
		"prerequisite": ""
	},
	"disputador": {
		"display_name": "Disputador",
		"description": "Você desenvolveu um conjunto único de habilidades que lhe dá a capacidade de agarrar e segurar um oponente com mãos firmes e fortes. Você tem vantagem nas jogadas de ataque contra uma criatura que você está agarrando. Você pode usar sua ação para tentar imobilizar uma criatura já agarrada por você. Quando uma criatura tenta usar seu movimento para deixar seu alcance sem desengajar, você pode usar sua reação para tentar agarrar o alvo.",
		"attr_bonus": {},
		"prerequisite": ""
	},
	"escultor_de_poder": {
		"display_name": "Escultor de Poder",
		"description": "Este Pokémon é capaz de esculpir o poder de seus Moves em torno de seus aliados. Para Moves de área de efeito que este Pokémon ativa, escolha 1 + MOVE aliados no alcance para não receberem os danos ou efeitos deste Move.",
		"attr_bonus": {},
		"prerequisite": ""
	},
	"esquivo": {
		"display_name": "Esquivo",
		"description": "Você é especialista em espreitar através das sombras, ganhando os seguintes benefícios: Você pode tentar se esconder quando estiver levemente obscurecido para a criatura de quem você está tentando se esconder. Quando você estiver escondido de uma criatura e errar um ataque à distância contra ela, realizar esse ataque não revelará sua posição. Penumbra não impõem desvantagem nos seus testes de Sabedoria (Percepção) relacionados a visão.",
		"attr_bonus": {},
		"prerequisite": "Destreza 13 ou maior."
	},
	"aumento_ca": {
		"display_name": "Aumento de CA",
		"description": "A sua CA aumenta em 1. Esse bônus é incluído nas evoluções de um Pokémon.",
		"attr_bonus": {},
		"prerequisite": ""
	},
	"explorador_dos_ceus": {
		"display_name": "Explorador dos Céus",
		"description": "O Pokémon aprende o Move Fly e o mantém sempre memorizado além de seus outros Moves. Além disso: Ignora os efeitos de neblina espessa, ventos fortes ou tempestades que não sejam causados por Moves. Se for de tamanho médio ou maior, pode carregar seu Treinador nas costas com segurança enquanto voa, garantindo que ele não seja atingido por ataques. Enquanto estiver ao ar livre, não pode perder o senso de direção. Ao voar, pode viajar em velocidade rápida por até 8 horas sem sofrer níveis de exaustão.",
		"attr_bonus": {},
		"prerequisite": "Pokémon de nível 8, com velocidade de voo, e que seja capaz de aprender o Move Fly, mesmo que por TM ou Tutor."
	},
	"explorador_dos_mares": {
		"display_name": "Explorador dos Mares",
		"description": "O Pokémon aprende um Move à sua escolha entre Waterfall e Dive e o mantém sempre memorizado além de seus outros Moves. Além disso: Ignora os efeitos de redemoinhos, tempestades e correntes marítimas que não sejam causados por Moves. Pode mover-se em velocidade normal enquanto se esconde debaixo d'água. Se for de tamanho médio ou maior, pode carregar seu Treinador nas costas. Enquanto estiver na água, não pode perder o senso de direção. Ao nadar, pode viajar em velocidade de caminhada rápida por até 8 horas sem sofrer níveis de exaustão.",
		"attr_bonus": {},
		"prerequisite": "Pokémon de nível 8, com velocidade de natação, e que seja capaz de aprender o Move Waterfall ou Dive, mesmo que por TM ou Tutor."
	},
	"explorador_das_profundezas": {
		"display_name": "Explorador das Profundezas",
		"description": "O Pokémon aprende um Move à sua escolha entre Dig e Strength e o mantém sempre memorizado além de seus outros Moves. Além disso: Pode escavar através de qualquer terreno, inclusive terreno sólido. Pode mover-se em velocidade normal enquanto se esconde no subsolo. Se for de tamanho médio ou maior, pode carregar seu Treinador nas costas. Enquanto estiver subterrâneo, não pode perder o senso de direção. Ao cavar, pode viajar em alta velocidade por até 8 horas sem sofrer níveis de exaustão.",
		"attr_bonus": {},
		"prerequisite": "Pokémon de nível 8, com velocidade de escavação, e que seja capaz de aprender o Move Dig ou Strength, mesmo que por TM ou Tutor."
	},
	"explorador_de_cavernas": {
		"display_name": "Explorador de Cavernas",
		"description": "Acostumado a explorar túneis, cavernas e ruínas antigas, você aprendeu a reconhecer os perigos naturais e os segredos ocultos desses ambientes. Você tem vantagem em testes de Sabedoria (Percepção) e Inteligência (Investigação) feitos para detectar passagens ocultas, estruturas instáveis ou entradas escondidas. Você tem vantagem em testes de resistência feitos para evitar desmoronamentos, gases tóxicos, terrenos escorregadios. Você possui resistência a danos causados por quedas de rochas e desabamentos.",
		"attr_bonus": {},
		"prerequisite": ""
	},
	"incansavel": {
		"display_name": "Incansável",
		"description": "Seu Pokémon passa por horas de treinamento rigoroso que o mantém em batalha por mais tempo do que um Pokémon médio. Ganhe +1 PP para cada Move.",
		"attr_bonus": {},
		"prerequisite": ""
	},
	"investida_poderosa": {
		"display_name": "Investida Poderosa",
		"description": "Quando você usa a ação de Disparada, você pode usar sua ação bônus para realizar um ataque corpo a corpo ou para empurrar uma criatura. Se você se mover, pelo menos, 3 metros em linha reta, imediatamente antes de realizar essa ação bônus, você pode tanto ganhar +5 de bônus na jogada de dano do ataque, ou empurrar o alvo até 3 metros de você.",
		"attr_bonus": {},
		"prerequisite": ""
	},
	"mente_afiada": {
		"display_name": "Mente Afiada",
		"description": "Aumente seu valor de Inteligência em 1. Você sempre sabe qual a direção do norte. Você sempre sabe o número de horas restantes para o próximo nascer ou pôr do sol. Você pode relembrar, com precisão, qualquer coisa que você tenha visto ou ouvido no último mês.",
		"attr_bonus": {Constants.Attribute.INT: 1},
		"prerequisite": ""
	},
	"mestre_de_combate_a_distancia": {
		"display_name": "Mestre de Combate à Distância",
		"description": "Seu Pokémon é um atirador de elite. Seus ataques à distância ignoram metade e três quartos da cobertura. Antes de fazer um ataque à distância, você pode escolher receber uma penalidade de -5 na jogada de ataque ou na CD de Move. Fazendo isso, você adiciona +10 ao dano do ataque (uma vez por Move). Com uma ação de movimento, você pode mirar em um alvo que possa ver dentro do alcance de seu ataque. Isso anula a desvantagem em seus ataques à distância contra um alvo naquele turno, caso algum inimigo esteja engajado em combate corpo a corpo contra você.",
		"attr_bonus": {},
		"prerequisite": ""
	},
	"mestre_de_combate_corpo_a_corpo": {
		"display_name": "Mestre de Combate Corpo a Corpo",
		"description": "Seu Pokémon é um mestre do combate corpo a corpo. Ganhe vantagem em todos os ataques de oportunidade. Antes de fazer um ataque corpo a corpo, você pode escolher sofrer uma penalidade de -5 na jogada de ataque. Se o ataque acertar, você adiciona +10 ao dano do ataque (uma vez por Move).",
		"attr_bonus": {},
		"prerequisite": ""
	},
	"mobilidade": {
		"display_name": "Mobilidade",
		"description": "Você é excepcionalmente rápido e ágil. Seu deslocamento aumenta em 3 metros. Quando você usa a ação de Disparada, mover-se através de terreno difícil não lhe custa qualquer movimento adicional neste turno. Quando você realiza um ataque corpo a corpo contra uma criatura, você não provoca ataques de oportunidade para essa criatura pelo resto do turno.",
		"attr_bonus": {},
		"prerequisite": ""
	},
	"move_extra": {
		"display_name": "Move Extra",
		"description": "Seu Pokémon pode conhecer até cinco Moves em vez de quatro. Outros talentos que concedem Moves, como Explorador dos Céus, não se acumulam com este talento.",
		"attr_bonus": {},
		"prerequisite": ""
	},
	"musculoso": {
		"display_name": "Musculoso",
		"description": "Você se torna mais forte, ganhando os seguintes benefícios: Aumente seu valor de Força em 1. Você ganha proficiência na perícia Atletismo. Se já for proficiente, passa a ser especialista. Você conta como se fosse um tamanho maior para determinar sua capacidade de carga.",
		"attr_bonus": {Constants.Attribute.STR: 1},
		"prerequisite": ""
	},
	"observador": {
		"display_name": "Observador",
		"description": "Rápido em perceber os detalhes do ambiente, você ganha os seguintes benefícios: Aumente seu valor de Inteligência ou Sabedoria em 1. Se você puder ver a boca de uma criatura enquanto ela fala um idioma que você compreende, você pode interpretar o que ela está dizendo ao ler os seus lábios. Você tem +5 de bônus nos seus valores passivos de Sabedoria (Percepção) e Inteligência (Investigação).",
		"attr_bonus": {"choice": [Constants.Attribute.INT, Constants.Attribute.WIS]},
		"prerequisite": ""
	},
	"perceptivo": {
		"display_name": "Perceptivo",
		"description": "Você aprimora seus sentidos até que eles se tornem afiados. Aumente seu valor de Sabedoria em 1. Você ganha proficiência na perícia Percepção. Se já for proficiente, passa a ser especialista. Estar em uma área levemente obscurecida não impõe desvantagem em seus testes de Sabedoria (Percepção) se você puder ver e ouvir.",
		"attr_bonus": {Constants.Attribute.WIS: 1},
		"prerequisite": ""
	},
	"perito": {
		"display_name": "Perito",
		"description": "Você ganha proficiência em qualquer combinação de três perícias à sua escolha.",
		"attr_bonus": {},
		"prerequisite": ""
	},
	"resiliente": {
		"display_name": "Resiliente",
		"description": "Escolha um atributo. Aumente o valor do atributo escolhido em 1. Você ganha proficiência em testes de resistência usando o atributo escolhido. Caso já seja proficiente, este bônus não se acumula.",
		"attr_bonus": {"choice": [Constants.Attribute.STR, Constants.Attribute.DEX, Constants.Attribute.CON, Constants.Attribute.INT, Constants.Attribute.WIS, Constants.Attribute.CHA]},
		"prerequisite": ""
	},
	"resistente": {
		"display_name": "Resistente",
		"description": "Duro e resistente, você ganha os seguintes benefícios: Aumente seu valor de Constituição em 1. Quando você rolar um Dado de Vida para recuperar pontos de vida, o valor mínimo de pontos de vida que você recupera dessa rolagem será igual a duas vezes seu modificador de Constituição (mínimo de 2).",
		"attr_bonus": {Constants.Attribute.CON: 1},
		"prerequisite": ""
	},
	"robusto": {
		"display_name": "Robusto",
		"description": "Seu máximo de pontos de vida aumenta em um valor igual a duas vezes seu nível quando você adquire esse talento. Toda vez que você ganhar um nível, após isso, seu máximo de pontos de vida aumenta em 2 pontos de vida adicionais.",
		"attr_bonus": {},
		"prerequisite": ""
	},
	"sentinela": {
		"display_name": "Sentinela",
		"description": "Você domina técnicas para obter vantagem a cada vez que qualquer inimigo baixar a guarda. Quando você atinge uma criatura com um ataque de oportunidade, o deslocamento da criatura se torna 0 pelo resto do turno. As criaturas provocam ataques de oportunidade de você mesmo se realizarem a ação de Desengajar antes de saírem do seu alcance. Quando uma criatura a até 1,5 metro de você realizar um ataque contra um alvo diferente de você, você pode usar sua reação para realizar um ataque corpo a corpo contra a criatura atacante.",
		"attr_bonus": {},
		"prerequisite": ""
	},
	"sorrateiro": {
		"display_name": "Sorrateiro",
		"description": "Você sabe como se esconder melhor. Aumente seu valor de Destreza em 1. Você ganha proficiência na perícia Furtividade. Se já for proficiente, passa a ser especialista. Se estiver escondido, você pode se mover até 3 metros ao ar livre sem se revelar se terminar o movimento em uma posição onde não esteja claramente visível.",
		"attr_bonus": {Constants.Attribute.DEX: 1},
		"prerequisite": ""
	}
}

static func has_data(id: String) -> bool:
	return DATA.has(id)

static func get_display_name(id: String) -> String:
	return DATA.get(id, {}).get("display_name", id)

static func get_description(id: String) -> String:
	return DATA.get(id, {}).get("description", "")

static func get_prerequisite(id: String) -> String:
	return DATA.get(id, {}).get("prerequisite", "")

static func get_attribute_bonus(id: String) -> Dictionary:
	return DATA.get(id, {}).get("attr_bonus", {})
