# Cloth Care Recommendation System

An expert system written in **SWI-Prolog** that tells you how to safely clean a garment. You choose the **type of clothing** (klase sa sinina) and its **cloth quality** (kalidad sa tela), then describe the fabric, colour, how dirty it is, and any stains. The system answers the main question: **can it go in the washing machine, or is it kusot ra (hand wash only)?** It also decides how to kusot it, how to dry, iron and bleach it, and how to remove each stain. **Every decision comes with the reason behind it.**

> IT 405 – Logic Programming · Final Group Project · Southern Leyte State University – San Juan Campus


Demo video: https://youtu.be/JtB1ezqLNzA
---

## Features

| Feature | What Prolog decides |
|---|---|
| **Washing machine or kusot?** | A clear verdict for each garment: washing machine OK, kusot ra (hand wash only), or dry clean. Covers 24 clothing types, from T-shirts and maong to barong, Filipiniana, bras and towels. |
| **How to kusot** | Normal kusot, gentle kusot (no twisting), or soak and squeeze only, depending on the fibre, the features and the quality. |
| **Cloth quality** | New, good, worn, fragile or low-grade. The quality changes the wash method, temperature, dryer, bleach, iron and stain treatments. New or low-grade coloured items are sent to their own load because the dye may bleed. |
| **Wash method** | Machine normal, machine gentle, hand wash, or dry clean. Fabric blends are handled by finding the most delicate fibre. |
| **Water temperature** | The lowest of the fabric, colour, soil-level and stain limits (protein stains force a cold wash). |
| **Detergent and bleach** | Enzyme-free detergent for wool/silk, enzyme detergent for protein stains, and chlorine, oxygen or no bleach. |
| **Drying and ironing** | Tumble setting or air-dry method (flat, shade, line), plus a safe iron setting. |
| **Stain removal plan** | Ordered treatment steps for 14 stains. Steps that would damage the fabric are skipped, with the reason. |
| **Laundry load sorting** | Groups several garments into compatible loads by wash method and colour group. Invalid garments are rejected. |
| **Input validation** | Reports every problem with an input: unknown fabric, percentages that don't total 100%, unknown colour or stain, and so on. |
| **Two interfaces** | A console menu (pure Prolog) and a web page served by the SWI-Prolog HTTP server. |

**Knowledge base:** 24 clothing types, 5 cloth qualities, 15 fabrics (including piña, jusi and denim/maong), 4 colour groups, 3 soil levels, 14 stains in 5 stain types, 8 garment features, and 10 sample garments.

## Technology stack

* **SWI-Prolog 9.x**: all of the reasoning (`src/prolog/`)
* **SWI-Prolog HTTP library**: JSON API and static file server (`server.pl`)
* **HTML, CSS and vanilla JavaScript**: a single-page frontend that only collects input and displays results (`src/frontend/index.html`)
* **plunit**: automated tests

There is no database and nothing else to install: SWI-Prolog is the only requirement.

## Repository structure

```
cloth-care-recommendation-system/
├── README.md
├── src/
│   ├── prolog/
│   │   ├── knowledge_base.pl   # FACTS: fabrics, limits, stains, treatments
│   │   ├── rules.pl            # RULES: all reasoning and decision-making
│   │   ├── main.pl             # console interface
│   │   └── server.pl           # HTTP/JSON server for the web UI
│   └── frontend/
│       └── index.html          # web interface
├── tests/
│   ├── test_cloth_care.pl      # 25 automated plunit tests
│   ├── TEST_CASES.md           # test table with expected vs actual results
│   └── test_output.txt         # captured test run
├── docs/
│   └── Project_Documentation_Draft.md   # content for the 4-section report
└── assets/screenshots/         # web UI screenshots + console transcript
```

## Installation and launch

1. Install SWI-Prolog 9 or later from https://www.swi-prolog.org/download/stable. On Ubuntu you can instead run `sudo apt install swi-prolog`. On macOS you can run `brew install swi-prolog`.
2. Clone the repository:
   ```bash
   git clone https://github.com/<your-group>/cloth-care-recommendation-system.git
   cd cloth-care-recommendation-system
   ```
3. Pick one of the ways to run it:

| Goal | Command |
|---|---|
| Console app | `swipl src/prolog/main.pl` |
| Web app | `swipl src/prolog/server.pl`, then open **http://localhost:8080**. To use another port, run `PORT=9000 swipl src/prolog/server.pl`. |
| Query the rules directly | `swipl src/prolog/rules.pl` |
| Run the tests | `swipl -g run_tests -t halt tests/test_cloth_care.pl` |

On Windows, use the same commands in a terminal where `swipl` is on the PATH. Alternatively, double-click a `.pl` file to open it in `swipl-win`.

## How a garment is represented

```prolog
% Easiest: by clothing type and cloth quality (default = the type's typical fabric)
clothing_plan(Type, Quality, Fabrics, Color, Soil, Stains, ExtraFeatures, Plan)
?- clothing_plan(maong, new, default, dark, heavy, [mud], [], Plan).

% Core term used by every rule (the quality is written inside Features)
garment(Fabrics, Color, Soil, Stains, Features)
garment([wool-80, nylon-20], dark, normal, [blood], [knit, worn])
```

| Argument | Allowed values |
|---|---|
| Clothing type | tshirt, polo_shirt, uniform, pe_uniform, maong, shorts, blouse, dress, gown, barong, filipiniana, sweater, jacket, rain_jacket, blazer, bra, underwear, socks, swimsuit, baby_clothes, towel, bedsheet, blanket, leather_jacket |
| Quality | `new` (bag-o pa), `good` (maayo pa), `worn` (daan na), `fragile` (nipis o marupok na), `low_grade` (barato nga tela) |
| Fabrics | `default`, or a list of `fabric-percent` pairs that add up to 100. Fabrics: cotton, linen, denim, wool, cashmere, silk, polyester, nylon, acrylic, spandex, rayon, acetate, leather, pina, jusi |
| Color | `white`, `light`, `bright`, `dark` |
| Soil | `light`, `normal`, `heavy` |
| Stains | A list of: blood, egg, milk, sweat, coffee, tea, wine, juice, grass, grease, makeup, lipstick, ink, mud |
| Features | A list of: `knit`, `lined`, `embellished`, `waterproof`, `underwire`, `delicate_weave`, `swimwear`, `bulky` |

## Sample Prolog queries (with actual output)

Start with `swipl src/prolog/rules.pl`, then run these queries:

```prolog
% A. Can a bra go in the washing machine?
?- quick_check(bra, V, Why).
V = kusot,
Why = 'Feature "underwire": the wire bends and can puncture the drum; moulded cups lose shape'.

% B. Which clothing types are kusot ra (hand wash only)?
?- kusot_only_types(K).
K = [barong, filipiniana, bra, swimsuit].

% C. Cloth quality changes the verdict: a fragile T-shirt becomes kusot only
?- quick_check(tshirt, fragile, V, Why).
V = kusot,
Why = 'Cloth quality "fragile": thin or damaged fabric tears in a washing machine'.

% D. A worn shirt moves to the gentle cycle
?- wash_method(garment([cotton-100], light, normal, [], [worn]), M, R).
M = machine_gentle,
R = 'Cloth quality "worn": worn fibres are weaker and pill/fade further with rough washing'.

% E. A new dark shirt may bleed, so it goes to its own load
?- load_group(garment([cotton-100], dark, normal, [], [new]), G).
G = darks_wash_alone.

% 1. A blend is washed according to its most delicate fibre
?- wash_method(garment([cotton-60, wool-40], light, normal, [], []), M, Why).
M = hand_wash,
Why = 'wool is the most delicate fibre in the blend and needs hand care'.

% 2. A protein stain forces a cold wash, even on heavily soiled white cotton
?- wash_temperature(garment([cotton-100], white, heavy, [blood], []), T, Why).
T = 30,
Why = 'Limited by: protein stain (hot water would set it)'.

% 3. Backtracking: press ; to see every safe treatment (oxygen bleach is excluded for silk)
?- safe_treatment(garment([silk-100], light, light, [wine], []), wine, A).
A = cold_water ;
A = white_vinegar ;
false.

% 4. Spandex blocks chlorine bleach even on a white garment
?- bleach(garment([cotton-98, spandex-2], white, normal, [], []), B, R).
B = oxygen_only,
R = 'Only colour-safe oxygen bleach: chlorine would damage the fibre or colour'.

% 5. A knitted wool sweater must be dried flat
?- drying(garment([wool-80, nylon-20], dark, normal, [], [knit]), D, R).
D = dry_flat,
R = 'wool allows dryer setting: none; dry flat so it keeps its shape'.

% 6. INVALID input: every error is reported
?- validate(garment([velvetine-100], purple, normal, [ketchup], []), E).
E = ['Unknown fabric: velvetine',
     'Unknown colour: purple (use white, light, bright or dark)',
     'Unknown stain: ketchup'].

% 7. UNSUCCESSFUL query: an unknown stain has no plan
?- stain_plan(garment([cotton-100], white, normal, [], []), ketchup, P).
false.

% 8. Full recommendation for a sample garment, and sorting all samples into loads
?- sample(wool_sweater, _, G), care_plan(G, Plan).
?- findall(N-G, sample(N, _, G), L), sort_loads(L, Loads, Rejected).
```

## Logic programming concepts demonstrated

| Concept | Where |
|---|---|
| Knowledge representation | `knowledge_base.pl`: facts for fabric limits, stains, treatments and rankings |
| Unification / pattern matching | Every rule head matches parts of the `garment(...)` term, e.g. `bleach(garment(Fs, white, _, _, _), ...)` |
| Recursion | `most_restrictive/4` (walks the fabric blend), `strictest_raise/4` (combines quality and feature effects), `percent_total/2`, `add_to_load/4` |
| Backtracking | `safe_treatment/3`, `quick_check/3` (enumerates every clothing type), plus `findall/3` over `invalid/2`, `tip/2` and `warning/2` to collect every match |
| Negation as failure | `\+ agent_unsafe(...)`, `\+ fabric(F,_,_)`, `\+ bleach_ok(F, oxygen)` |
| Cut | Ordered decision rules in `garment_level/3`, `detergent/3`, `bleach/3` and `drying/3` |
| List processing | Fabric blends, stain lists, `forall/2`, `maplist/3`, `partition/4`, and grouping loads |

## Web API (served by Prolog)

| Endpoint | Purpose |
|---|---|
| `GET /api/options` | Lists of fabrics, colours, soil levels, stains, features, clothing types (with their quick verdict) and qualities |
| `GET /api/samples` | The sample garments |
| `POST /api/recommend` | Body: `{"clothing":"maong","quality":"new","fabrics":[{"fabric":"wool","percent":100}],"color":"dark","soil":"normal","stains":["blood"],"features":["knit"]}`. Returns the full plan and the equivalent Prolog query. |
| `POST /api/loads` | Body: `{"garments":[{"name":"shirt", ...same fields...}]}`. Returns the loads and any rejected items. |

## Group members

| Member | Role / responsibilities |
|---|---|
| _Name 1_ | Project lead: wash method, washing-machine/kusot verdict, temperature and blend rules (`rules.pl` §3–4, §10b) |
| _Name 2_ | Knowledge base: fabrics, clothing types, cloth quality, stains and treatments (`knowledge_base.pl`) |
| _Name 3_ | Stain plans, tips, warnings and validation (`rules.pl` §2, §9–10) |
| _Name 4_ | Web server and frontend (`server.pl`, `index.html`) |
| _Name 5_ | Console UI, clothing-type layer, load sorting, tests and documentation (`main.pl`, `rules.pl` §11b–12, `tests/`, `docs/`) |

## Disclaimer

The recommendations are general guidance based on common fibre-care practice. Always check the garment's own care label first. Test any stain treatment on a hidden area before using it.
