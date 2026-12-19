# Voxel RPG

Voxelowe RPG akcji z trzeciej osoby w nieskończonym, proceduralnym świecie fantasy (Godot 4.7, GDScript),
na **PC (Windows/Linux) i Androida**, sterowanie dotykiem od startu. „MMO dla jednej osoby”: regiony
z przedziałami poziomów, lochy, łup z rzadkościami i legendami, udawani gracze.

**Wizja: `docs/GDD.md`** (przeczytaj przed implementacją gameplayu; punkty [DO USTALENIA] rozstrzyga autor).
**Plan: `docs/ROADMAP.md`.**

Projekt jest na starcie (repozytorium bez kodu). Pierwszy etap: M0 – szkielet gry.

## Współpraca

- Komunikacja z autorem **po polsku**, prosto, bez żargonu; formy neutralne płciowo („możesz”, „wpisz”).
- Bądź miły i entuzjastyczny, proponuj pomysły, ale **wyraźnie oddzielaj je od ustaleń**
  i nie dodawaj funkcji bez zgody autora. Bądź szczery, gdy coś jest ryzykowne lub zbyt pracochłonne.
- Wybory dla autora zadawaj w formie ankiety (opcje do kliknięcia, rekomendacja na pierwszym miejscu).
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

## Aktualizacje gry

Wzór: `Watra-Mobile/scripts/updater.gd` (paczka `.pck` + `version.json`, poziom APK podbijany przy zmianach
`project.godot`, `export_presets.cfg`, samego updatera albo wersji Godota). Przenieść i dostosować w M0.
