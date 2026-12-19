# Plan prac (ROADMAP)

Pracujemy etapami. Po każdym etapie gra się uruchamia i da się ją sprawdzić na PC i telefonie.
Zrobione punkty odhaczamy `[x]`. Kolejność dalszych etapów może się zmienić po decyzji autora.

## M0 – Szkielet gry

- [x] Projekt Godot 4.7, ustawienia PC i Android, warstwy kolizji, akcje wejścia
- [x] Menu główne (graj, opcje, „Co nowego”, „Plan prac”, wyjście), działa dotykiem
- [x] Lista postaci: tworzenie (imię), usuwanie, wybór
- [x] Lista światów: tworzenie (nazwa, ziarno), usuwanie, wybór; zapis postaci i świata osobno
- [x] Okno „Co nowego” i „Plan prac” z plików danych w grze
- [x] Automatyczne aktualizacje z GitHuba (paczka `.pck`, wzór z Watra Mobile)
- [x] CI: testy, build Windows, Linux i APK
- [x] Testy bez okna (headless)

## M1 – Teren i postać

- [x] Generowanie voxelowego terenu w kawałkach wokół gracza (osobny wątek), poziomy szczegółów w oddali
- [x] Postać voxelowa z trzeciej osoby: chód, bieg, skok, kamera; gałka i przeciąganie na dotyku
- [x] Ustawienia jakości (zasięg widzenia) dla telefonu

## M2 – Regiony i biomy

- [x] Podział świata na regiony, poziom z odległości od startu, biom z klimatu
- [x] Pierwsze biomy: polana, las, góry
- [x] Stolica regionu i kapliczki szybkiej podróży (odkrywanie, podróż)
- [x] Mapa świata i minimapa

## M3 – Walka

- [ ] Ataki, kombinacje, unik, blok; pierwsi wrogowie z zapowiedziami ataków
- [ ] Zdrowie, śmierć i powrót przy kapliczce, poziomy i doświadczenie

## M4 – Łup

- [ ] Przedmioty, rzadkości, losowe cechy, ekwipunek, pierwsze legendy

## Dalej (kolejność do ustalenia)

- Drzewko rozwoju z archetypami
- Lochy (szablony naziemne i podziemne), bossowie, rajdy
- Surowce, zbieranie, crafting, handel
- Udawani gracze, drużyna, wyszukiwarka drużyn
- Wierzchowce naziemne, potem latające
- Kolejne biomy: bagna, pustynia, śnieg, lawa; regiony końcowe 60+
