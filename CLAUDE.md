# Voxel RPG

Voxelowe RPG akcji z trzeciej osoby w nieskończonym, proceduralnym świecie fantasy (Godot 4.7, GDScript),
na **PC (Windows/Linux) i Androida**, sterowanie dotykiem od startu. „MMO dla jednej osoby”: regiony
z przedziałami poziomów, lochy, łup z rzadkościami i legendami, udawani gracze.

**Wizja: `docs/GDD.md`** (przeczytaj przed implementacją gameplayu; punkty [DO USTALENIA] rozstrzyga autor).
**Plan: `docs/ROADMAP.md`.**

Stan: M0–M5 (szkielet, teren i postać, regiony i biomy, walka, łup, pierwsze surowce) gotowe, do tego okręt i morze, tryb deweloperski i szlif (animacje, wioski, drogi, światło, dźwięki). Następny etap: do ustalenia z autorem (ROADMAP „Dalej”).
Jak uruchomić testy, buildy i zrzuty ekranu oraz struktura folderów: `README.md`.

## Współpraca

- Komunikacja z autorem **po polsku**, prosto, bez żargonu; formy neutralne płciowo („możesz”, „wpisz”).
- Bądź miły i entuzjastyczny, proponuj pomysły, ale **wyraźnie oddzielaj je od ustaleń**
  i nie dodawaj funkcji bez zgody autora. Bądź szczery, gdy coś jest ryzykowne lub zbyt pracochłonne.
- Wybory dla autora zadawaj w formie ankiety (opcje do kliknięcia, rekomendacja na pierwszym miejscu).
- **Każdy enchant i efekt zestawu** ustalaj z autorem w ankietach wielokrotnego wyboru (pomysły autora jako baza,
  dopiski do zaznaczenia) i zapisuj w GDD (rozdz. 8) przed implementacją.
- Autor zgadza się na scalanie PR do `main` bez pytania, gdy praca jest skończona, a testy i CI przechodzą.
- Styl wizualny: voxelowy w duchu gatunku, ale **nie kopia konkretnej gry** (własne postacie, modele, HUD, nazwy).
  Zrzuty z innych gier nie trafiają do repozytorium (jest publiczne).

## Konwencje

- Kod, nazwy plików, identyfikatory i commity: **po angielsku**. Dokumenty: po polsku.
- Statyczne typowanie wszędzie, wcięcia tabami, pliki `snake_case`, klasy `PascalCase`, stałe `UPPER_SNAKE`,
  prywatne z `_`, sygnały w czasie przeszłym.
- Logika (generowanie świata, łup, statystyki) oddzielona od widoku i testowalna bez okna.
- Dane (przedmioty, rzadkości, biomy, surowce, wrogowie) jako zasoby/pliki danych, nie stałe w kodzie.
- Teksty dla gracza przez system tłumaczeń (klucze), od startu.
- Commituj pliki `*.uid` i `*.import`; nie commituj `.godot/` i `build/`.
- Każda zmiana widoczna dla gracza: wpis w `docs/CHANGELOG.md` (gra pokazuje go w „Co nowego”);
  zrobione punkty planu odhaczaj w `docs/ROADMAP.md` (gra pokazuje go w „Plan prac”).
- Nowe teksty: klucz w `translations/strings.csv` z kolumnami `pl` i `en` (test sprawdza, czy niczego nie brakuje).
- Przed commitem: `tests/run_tests.sh`; przy zmianach wyglądu obejrzyj `tools/screenshot.sh`.

## Aktualizacje gry

`scripts/core/updater.gd` (przeniesiony z Watra Mobile): CI publikuje w wydaniu GitHuba `nightly` paczki
`game-android.pck` i `game-desktop.pck` oraz `version.json`; gra pobiera samą paczkę. Przy zmianach
`project.godot`, `export_presets.cfg`, samego updatera albo wersji Godota **podbij `BASE_LEVEL`**
(gra poprosi wtedy o pełne pobranie; CI odmówi publikacji, gdy tego zabraknie). Zmiana `config/version`
też jest zmianą `project.godot` – wersję podbijaj na koniec etapu razem z `BASE_LEVEL` i `version/name` w presecie Androida.
