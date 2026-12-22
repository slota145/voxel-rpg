# voxel-rpg

Voxelowe RPG akcji w nieskończonym, proceduralnym świecie fantasy (Godot 4.7, PC i Android).

- Wizja: [docs/GDD.md](docs/GDD.md)
- Plan prac: [docs/ROADMAP.md](docs/ROADMAP.md)
- Co nowego: [docs/CHANGELOG.md](docs/CHANGELOG.md) (gra pokazuje ten plik w oknie „Co nowego”)

## Zagraj

Najnowsza wersja testowa jest w wydaniu [nightly](https://github.com/slota145/voxel-rpg/releases/tag/nightly)
(CI publikuje je po każdej zmianie w `main`).

- **Android:** otwórz na telefonie https://github.com/slota145/voxel-rpg/releases/download/nightly/VoxelRPG.apk,
  otwórz pobrany plik i zgódź się na instalację z nieznanego źródła. Kolejne wersje gra pobiera sama
  (pasek „Jest nowa wersja” w menu → „Aktualizuj”, potem zamknij i otwórz grę).
- **Windows / Linux:** pobierz `VoxelRPG-windows.zip` albo `VoxelRPG-linux.zip` z tej samej strony i rozpakuj.

## Dla twórców

Otwórz folder w Godocie 4.7.2 (*Import* → `project.godot`). Po pobraniu zmian z GitHuba Godot sam
zaimportuje nowe pliki przy otwarciu projektu.

| Co | Jak |
|---|---|
| Testy (bez okna) | `tests/run_tests.sh` (Linux) albo `powershell -File tests/run_tests.ps1 -Godot <Godot_..._console.exe>` |
| Zrzuty ekranów menu | `tools/screenshot.sh [folder] [pl\|en] [fight\|loot\|gather\|dev\|enchanter\|enchants\|armor\|dungeon\|farm\|necropolis\|sea]` (Linux, także w chmurze; `fight` – tylko walka, `loot` – tylko łup, `gather` – zbieranie, `dev` – menu deweloperskie, `enchanter` – zaklinacz, `enchants` – efekty enchantów, `armor` – efekty enchantów zbroi, `dungeon`, `farm`, `necropolis` – lochy, `sea` – okręt i morze) |
| Pozy ataków (siatka: zamach, zawieszenie, w połowie, uderzenie, po uderzeniu – dla każdej broni i wariantu; `back` – widok zza pleców; `stance` – postawy z bronią w spoczynku i w marszu) | `godot --path . -s res://tools/pose_shots.gd -- build/poses [broń\|all] [back\|stance]` (pod `xvfb-run`, jak zrzuty) |
| Dźwięki | `python3 tools/make_sounds.py` → `assets/sounds/` |
| Ikony przycisków dotykowych | `python3 tools/make_touch_icons.py` (Pillow) |
| Wszystkie buildy | `tools/build.sh` → `build/` (APK, Windows, Linux, paczki `.pck`, `version.json`) |

### Aktualizacje w grze

Gra pobiera z wydania `nightly` tylko paczkę z grą (`game-android.pck` albo `game-desktop.pck`, kilka MB)
zamiast całej aplikacji. Paczka nie przenosi zmian w `project.godot`, `export_presets.cfg`,
`scripts/core/updater.gd` ani nowej wersji Godota. Wtedy trzeba podbić `BASE_LEVEL` w `scripts/core/updater.gd`,
a gra poprosi o pobranie całości. CI nie opublikuje wersji, jeśli o tym zapomnisz.
Numer wersji gry też leży w `project.godot`, więc zmiana wersji (np. na koniec etapu) zawsze oznacza pełne pobranie.

Na PC sterowanie dotykiem można sprawdzić myszą: uruchom grę z argumentem `-- --touch`.

### Struktura

- `scripts/core/` – logika bez widoku (zapisy `SaveStore`, `Updater`, `MarkdownDoc`, autoload `Game`), `Sfx` (dźwięki)
- `shaders/` – teren (kolory z wierzchołków, kołysanie liści i trawy, świecące latarnie) i woda
- `assets/sounds/*.wav` – proste dźwięki, robione przez `python3 tools/make_sounds.py` (numpy)
- `scripts/world/` – teren: `TerrainGenerator` (wysokość i kolor kolumny z ziarna), `ChunkMesher` (siatka kawałka),
  `LodTree` (które kawałki i jak szczegółowe), `TerrainStreamer` (budowanie w tle), scena świata;
  regiony i biomy: `WorldRegions` (podział świata, poziomy, nazwy), `TreePlanter` (drzewa);
  miejsca: `RegionPlaces` (stolice, ulice, ogródki i kapliczki), `RoadNet` (ulice, drogi i ścieżki),
  `HouseMesher` (domki i drobiazgi: studnie, latarnie, beczki), `ShrineView` (kapliczka w świecie), `EnchanterView` (zaklinacz na rynku),
  przyroda: `Flora` (kępki trawy i kwiaty), `Critters` (motyle i świetliki przy graczu),
  `WorldProgress` (odkryta mapa i kapliczki postaci w świecie), `DevTools` (skróty trybu deweloperskiego);
  mapy: `ExplorationMap` (co postać odkryła), `MapPainter` (obrazki minimapy), `MapMesher` (makieta mapy 3D)
- `scripts/player/` – postać (ruch, kamera z drżeniem, animacja dłoni i stóp, ciosy różne dla każdej broni), `scenes/player.tscn` – jej model z klocków
- `scripts/combat/` – walka: `CombatConfig` (liczby: zdrowie, obrażenia, doświadczenie), `CharacterLevel` (poziom postaci),
  `Vitals` (zdrowie i wytrzymałość), `PlayerCombat` (ciosy, przewrót, blok gracza), `Enemy` i `EnemyType` (wrogowie),
  `EnemyCamps` (gdzie żyją wrogowie i zwierzęta), `Projectile` (rzucony oszczep), `EnemySpawner` (ożywia obozy przy graczu), `Telegraph` (zapowiedź ataku na ziemi),
  `EnemyStatus` (stany wroga: podpalenie, naelektryzowanie, krwawienie, chłód i zamrożenie), `FloatingText` (liczby obrażeń), `FxBits` (iskry, kurz, rozpad w klocki), `WeaponTrail` (smuga broni),
  `EnemyKinds` (który skrypt dostaje wróg), `Burrower` (czerw ryjący pod ziemią), `GreatWorm` (boss farmy),
  `BugModels` (modele żuka i larwy), `ShieldSkeleton` (szkielet z tarczą), `Ghoul` (ghul czekający w grobie),
  `BoneColossus` (boss nekropolii, rozpada się na szkielety), `UndeadModels` (modele szkieletów, ghula i Kolosa)
- `scripts/gathering/` – zbieranie: `GatherType` (rodzaj złoża), `GatherSpots` (gdzie są złoża, z ziarna),
  `GatherNode` (wygląd złoża), `GatherSpawner` (złoża przy graczu, zbieranie)
- `scripts/loot/` – łup: `LootConfig` (wszystko o łupie), `ItemRarity`, `ItemBase` (rodzaje przedmiotów), `Enchant`
  (efekty do slotów), `EnchantSet` (zestawy enchantów i ich bonusy), `Legend`, `Item`, `LootRoller` (losowanie łupu), `Inventory` (plecak, założone rzeczy, surowce,
  kolekcja enchantów, księga legend, koszty u zaklinacza),
  `PlayerStats` (liczby postaci z poziomu i przedmiotów), `LootBag` (worek na ziemi), `ItemModels` (modele broni),
  `EnchantEffect` (wygląd starszych efektów enchantów)
- `scripts/enchants/` – efekty enchantów z zestawów: `EnchantFx` (wspólna baza: trafienia, świecące materiały, cząsteczki),
  po jednym skrypcie na enchant (`chain_lightning`, `storm_ring`, `sky_bolt`, `ignite`, `phoenix`, `fire_tornado`,
  `rend`, `leech`, `blood_eruption`, `ice_spikes`, `crystal_wave`, `blizzard`; zbroja: `thorns`, `second_wind`,
  `bloom`, `riposte`, `steel_whirl`, `deflect`, `quake`, `stone_skin`, `stone_circle`, `light_barrier`,
  `blinding_flash`, `light_trail`),
  `BurningGround` (płonąca ziemia po Feniksie), `StatusView` (wygląd stanów na wrogu), `SetBonuses` (bonusy
  zestawów i co je budzi) z efektami `storm_eye`, `blood_vortex`, `ice_burst`, `root_feast`, `steel_scales`,
  `rock_mail`, `angel_wings`
- `scripts/dungeons/` – lochy: `DungeonType` (rodzaj lochu: wrogowie, boss, skrzynie, kolory), `DungeonLayout`
  (sale i tunele z ziarna, bez widoku; kopalnia albo krypta), `DungeonMesher` (siatka skał lub kamiennych ścian i ozdób), `Dungeon` (wnętrze lochu w grze),
  `DungeonChest` (skrzynia i mimik), `DynamiteChief` (boss z fazami), `FallingRock` (spadające skały);
  farma (loch na powierzchni): `FarmLayout` (robale na polach, skrzynie, z ziarna), `Farm` (farma w grze: pola,
  boss, nagroda), `FarmBarn` (stodoła i jej ruina)
- `data/terrain/default.tres` – parametry terenu (morze, góry, tarasy, kolory)
- `data/gathering/*.tres` – rodzaje złóż (biomy wskazują, co w nich rośnie)
- `data/loot/` – łup: `default.tres` (szanse, plecak, kolory materiałów), `rarities/`, `items/`, `enchants/`, `sets/` (zestawy enchantów), `legends/`
- `scripts/sea/` – morze: `Sea` (przystanie, okręt gracza, wejście na pokład i na ląd), `Harbors` (gdzie stoją przystanie,
  z ziarna), `HarborView`, `ShipDrive` (pływanie i mielizny), `ShipModel`, `PlayerShip` (ster, celowanie, burty), `Cannonball`,
  `SeaCamps` i `SeaSpawner` (wrogowie morza), `SeaFoe` (wspólna baza), `PirateShip`, `SeaBeast` (rekin, wąż), `Kraken`
  i `KrakenArm`, `SeaModels`, `WaterMark` (ostrzeżenia na wodzie); `data/sea/*.tres` – liczby okrętu i wrogów
- `data/dungeons/*.tres` – rodzaje lochów (biomy wskazują, które w nich stoją)
- `data/combat/default.tres` – liczby walki, `data/enemies/*.tres` – wrogowie (biomy wskazują, kto w nich żyje)
- `data/regions/default.tres` – regiony (rozmiar, przedziały poziomów, klimat, sylaby nazw, wioski i kapliczki),
  `data/biomes/*.tres` – biomy (kształt terenu, kolory trawy, gęstość i wygląd drzew, kwiaty, motyle i świetliki)
- `scripts/ui/`, `scenes/`, `ui/theme.tres` – ekrany i wygląd (w tym `MenuBackground` (tło menu), `Minimap`, `WorldMap`, `InventoryScreen`, `ItemIcons`, `EnchantIcons` (ikonki enchantów i bonusów rysowane w kodzie), `EnchantTile` (kwadrat z ikonką: slot, wybór, kolekcja), `EnchantCard` (opis enchantu po najechaniu lub dotknięciu), `GatherPrompt` i `DevMenu`)
- `translations/strings.csv` – teksty dla gracza (klucze, kolumny `pl` i `en`)
- `tests/` – testy bez okna, `tools/` – budowanie, zrzuty, CI
- Zapisy gracza: `user://saves/characters/<id>.json` (postać: imię, poziom, doświadczenie, plecak), `user://saves/worlds/<id>.json` (świat)
  i `user://saves/progress/<świat>_<postać>.json` (postęp postaci w świecie: odkryta mapa, kapliczki, kapliczka powrotu)
