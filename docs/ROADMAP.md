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

- [x] Ataki, kombinacje, unik, blok; pierwsi wrogowie z zapowiedziami ataków
- [x] Zdrowie, śmierć i powrót przy kapliczce, poziomy i doświadczenie

## M4 – Łup

- [x] Przedmioty, rzadkości, losowe cechy, ekwipunek, pierwsze legendy

## M5 – Surowce (pierwsze)

- [x] Złoża najsłabszych surowców: skała z miedzią, młoda brzoza, słoneczny dzwonek (zbieranie przytrzymaniem, odrastanie)
- [x] Zające (skóra) i obozy goblinów – dźgacze i miotacze oszczepów (len)

## M6 – Enchanty (ustalone z autorem)

- [x] Część 1: statystyki bazowe przedmiotów (od rodzaju i poziomu) zamiast losowych cech; sloty na enchanty
  według rzadkości; legendarne efekty jako enchanty (na stałe, poziom V); sumowanie szans; enchanty
  w plecaku; rzadkie znajdowanie enchantów
- [x] Część 2: poziomy I–V (kolejne kopie albo esencja), zaklinacz w wiosce (nakładanie za surowce i esencję),
  księga legend
- [x] Część 3, krok 1: zestawy Burza i Ogień ze stanami naelektryzowanie i podpalenie, każdy enchant z własnym efektem
- [x] Część 3, krok 2: zestawy Krew i Lód ze stanami krwawienie, chłód i zamrożenie
- [ ] Reszta części 3: enchanty zestawów częściej z silniejszych wrogów, później z lochów; Trzęsienie Ziemi
  i Widmowy Wir czekają na swoje zestawy (ziemia, iluzja)
- [x] Enchanty na zbroję, krok 1: zestawy Natura i Stal ze stanami oplątanie i pęknięty pancerz
  (wyzwalacze: przewrót, blok i parowanie, otrzymany cios, niskie zdrowie)
- [x] Enchanty na zbroję, krok 2: zestawy Ziemia i Światłość
- [x] Bonusy zestawów zbroi: Pożerające Korzenie, Stalowa Łuska, Skalny Pancerz, Anielskie Skrzydła
- [x] Ikonki enchantów (rysowane w kodzie) i dopracowany ekran zaklinacza i kolekcji; ładne ikonki później
  (pomysły na później: Ścieżka Pnączy, Ognisty Ślad, Skalne Kolce, Miażdżyciel)
- [x] Część 4: bonusy zestawów (3 enchanty z jednego zestawu na jednym przedmiocie dają dodatkowy efekt),
  zestawy w kolekcji
- [ ] Później: kolejne zestawy po trochu (np. ziemia, woda, natura, powietrze, światłość, ciemność, czas,
  trucizna, iluzja, stal, anielskie, smocze); lochy tematyczne częściej dają enchanty swojego zestawu

## Narzędzia

- [x] Tryb deweloperski (przełącznik w Opcjach, menu w pauzie): przedmioty, postać, wrogowie i zwierzęta, surowce, świat

## Szlif

- [x] Ataki różne dla każdej broni, odczucie trafienia, smugi, kurz, rozpad wrogów w klocki, efekty legend, dźwięki
- [x] Wioski z krętymi uliczkami, ładniejsze domy, drogi między stolicami, żywe kolory, światło, woda, przyroda, wygląd menu

## Dalej (kolejność do ustalenia)

- Drzewko rozwoju z archetypami
- Lochy (szablony naziemne i podziemne), bossowie, rajdy; na start trzy lochy polan (GDD 5.3):
  - [x] Kopalnia koboldów (wejście w świecie, podziemia z sal, koboldy z kilofem i procą, Wódz z Dynamitem),
    skrzynie, skrzynia bossa, mimiki, odnawianie lochu
  - [x] Zestawy lochów: połowa enchantów z lochu z jego zestawów (Kopalnia: Ziemia, Ogień, Stal)
  - [x] Farma zajęta przez robale (na powierzchni: czerw, żuk pancerny, Wielki Czerw spod Stodoły)
  - [x] Cmentarz z nekropolią (szkielety z tarczą i łucznicy, ghule, Kostny Kolos)
- [x] Okręt i morze (GDD 11.1): przystanie, pływanie, burty armat, piraci, rekiny, węże morskie, Kraken
- Surowce wyższych poziomów (żelazo, dąb, zioła leśne…), crafting, handel
- Udawani gracze, drużyna, wyszukiwarka drużyn
- Wierzchowce naziemne, potem latające
- Kolejne biomy: bagna, pustynia, śnieg, lawa; regiony końcowe 60+

## Pomysły na później (propozycje, jeszcze nie ustalone)

- Czerwone kropki wrogów na minimapie
- Dźwięki walki i otoczenia
- Wygodniejszy klawisz przewrotu
- Elitarny wróg albo boss w obozie
- Kolejne legendy (np. dla tarczy albo pierścienia)
- Dźwięk i błysk przy podniesieniu legendarnego przedmiotu
- Sortowanie plecaka jednym przyciskiem
- Doświadczenie za zbieranie surowców
- Złoża na minimapie (ikonki rudy, drzewka i roślinki)
- Rzadkie, błyszczące złoża z większą ilością surowca
- Tryb deweloperski: liczniki na ekranie (klatki na sekundę, pozycja, region i biom)
- Tryb deweloperski: przyspieszanie i zatrzymywanie czasu (np. odrastania złóż)
- Tryb deweloperski: zapamiętane zestawy przedmiotów do szybkiego testowania postaci
