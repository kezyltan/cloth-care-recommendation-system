# Test Cases

To run all tests, use this command:

```bash
swipl -g run_tests -t halt tests/test_cloth_care.pl
```

Captured result (`tests/test_output.txt`):

```
% PL-Unit: cloth_care ......................... passed 0.012 sec
% All 25 tests passed
```

| # | Test | Input | Expected result | Actual | Status |
|---|---|---|---|---|---|
| TC1 | Basic recommendation | `garment([cotton-100], white, heavy, [], [])` | Machine normal, 60 °C, chlorine or oxygen bleach, tumble normal, iron high | Same as expected | ✅ Pass |
| TC2 | Blend → most delicate fibre (recursion) | `garment([cotton-60, wool-40], light, normal, [], [])` | Hand wash because of wool, 30 °C | `hand_wash`, reason names wool, 30 | ✅ Pass |
| TC3 | Protein stain lowers temperature | `garment([cotton-100], white, heavy, [blood], [])` | 30 °C (not 60), enzyme detergent | 30, `'Biological (enzyme) detergent'` | ✅ Pass |
| TC4 | Unsafe agents skipped (negation) | Blood stain on `[wool-100]` | Enzyme detergent and peroxide skipped; 2 safe steps remain | 2 steps, 2 skipped | ✅ Pass |
| TC5 | Backtracking over treatments | Wine stain on white `[linen-100]` | `cold_water ; white_vinegar ; oxygen_bleach` | All three, in order | ✅ Pass |
| TC6 | Leather → professional | `garment([leather-100], dark, light, [grease], [])` | Dry clean, no water wash, no safe home stain steps, warning shown | Same as expected | ✅ Pass |
| TC7 | Garment features change the decision | Lined wool; embellished polyester | Dry clean; gentle cycle with no tumble drying | Same as expected | ✅ Pass |
| TC8 | Waterproof coating | `garment([cotton-100], dark, normal, [], [waterproof])` | Do not iron; tumble low (not normal) | Same as expected | ✅ Pass |
| TC9 | Laundry load sorting | White shirt, white towel, dark jeans, invalid item | 2 loads (whites = shirt + towel); invalid item rejected | Same as expected | ✅ Pass |
| TC10 | **Invalid:** percentages ≠ 100 | `[cotton-60, polyester-30]` | `valid:false`, error "add up to 90%" | Same as expected | ✅ Pass |
| TC11 | **Invalid:** several errors at once | `[velvetine-100]`, `purple`, `[ketchup]` | 3 errors reported | 3 errors | ✅ Pass |
| TC12 | **Unsuccessful query** | `stain_plan(..., ketchup, P)` | Query fails (`false`) | `false` | ✅ Pass |
| TC13 | Washing machine OK types | `quick_check/3` for tshirt, maong, towel, uniform | `washing_machine` for all four | Same as expected | ✅ Pass |
| TC14 | Bra → kusot | `clothing_plan(bra, P)` | Kusot ra, gentle kusot, dry flat | Same as expected | ✅ Pass |
| TC15 | Barong (piña) → kusot | `clothing_plan(barong, P)` | Kusot ra, soak and squeeze, no bleach | Same as expected | ✅ Pass |
| TC16 | Fabric changes the verdict | Sweater in acrylic vs in wool | Acrylic → washing machine; wool → kusot | Same as expected | ✅ Pass |
| TC17 | Kusot / dry-clean lists | `kusot_only_types/1`, `dry_clean_types/1` | [barong, bra, filipiniana, swimsuit]; [blazer, leather_jacket] | Same as expected | ✅ Pass |
| TC18 | **Invalid:** unknown clothing type | `clothing_plan(spaceship, P)` | `valid:false`, "Unknown clothing type" | Same as expected | ✅ Pass |
| TC19 | **Unsuccessful:** swimsuit in a machine | `can_machine_wash(G)` for a swimsuit | Query fails | `false` | ✅ Pass |
| TC20 | Quality: fragile T-shirt | T-shirt `good` vs `fragile` | Good → washing machine; fragile → kusot, soak and squeeze, no bleach | Same as expected | ✅ Pass |
| TC21 | Quality: worn | `[cotton-100]`, light, `worn` | Gentle cycle, tumble low | Same as expected | ✅ Pass |
| TC22 | Quality: new dark shirt | `[cotton-100]`, dark, `new` | 30 °C, load `darks_wash_alone`, "Dye may bleed" warning | Same as expected | ✅ Pass |
| TC23 | New items washed alone | Two new dark cotton shirts | 2 separate loads | 2 loads | ✅ Pass |
| TC24 | Quality: fragile stain treatment | Blood stain on fragile cotton | Hydrogen peroxide not allowed | Not allowed | ✅ Pass |
| TC25 | **Invalid:** cloth quality | Quality `bago`; and `[new, worn]` together | `valid:false`; "Give only one cloth quality" | Same as expected | ✅ Pass |

## Manual checks (for the defense demo)

| Check | How | Evidence |
|---|---|---|
| Console | `swipl src/prolog/main.pl`: option 5 (washing machine or kusot list), option 6 (`tshirt.` across all qualities), option 1 for bra, fragile T-shirt, new maong, and an invalid type/quality | `assets/screenshots/console_demo.txt` |
| Kusot verdict (clothing type) | Choose **Bra** → **Get recommendation** | `assets/screenshots/web_kusot_bra.png` |
| Kusot verdict (cloth quality) | Choose **T-shirt**, quality **Fragile** → **Get recommendation** | `assets/screenshots/web_fragile_tshirt_kusot.png` |
| Washing machine verdict + new item | Choose **Maong**, quality **New**, colour dark | `assets/screenshots/web_machine_maong_new.png` |
| Invalid input and load sorting | Add 6 items to the basket → **Sort into loads** (new dark items get their own load); then set the uniform to 50% + 35% → error shown | `assets/screenshots/web_invalid_and_loads.png` |
