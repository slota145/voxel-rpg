# Voxel RPG: dokument projektowy (GDD)

> Roboczy tytuł: **voxel-rpg**. Ostateczna nazwa gry i świata: do ustalenia.
> Ten dokument opisuje wizję. Zmieniamy go tylko po decyzji autora.
> Punkty oznaczone **[DO USTALENIA]** rozstrzyga autor, nie agent.

## 1. W jednym zdaniu

Voxelowe RPG akcji z trzeciej osoby w nieskończonym, proceduralnym świecie fantasy: zwiedzamy regiony
o rosnących poziomach, walczymy zręcznościowo, czyścimy lochy z drużyną udawanych graczy, zbieramy łup
z rzadkościami i legendami. Czuć się ma jak **MMO dla jednej osoby**, z naciskiem na walkę, poziomy
i rozwój postaci.

## 2. Filary

1. **Zwiedzanie.** Nieskończony świat z ziarna, regiony z własnym biomem, klimatem, stolicą, lochami i surowcami.
2. **Walka zręcznościowa.** Uniki, kombinacje, wyczucie czasu. Liczy się ręka gracza, nie tylko statystyki.
3. **Rozwój.** Poziomy, drzewko rozwoju z odnogami archetypów, łup z rzadkościami i legendami.
4. **Żywy świat.** Udawani gracze podróżują, walczą, zapraszają do drużyny, chodzą z nami do lochów.

## 3. Platformy

- **PC (Windows/Linux) i Android** od startu. **Sterowanie dotykiem od pierwszego etapu.**
- Silnik: **Godot 4.7** (GDScript).
- Budżet wydajności: telefon ze średniej/wyższej półki. Zasięg widzenia i gęstość szczegółów zależą od ustawień jakości.

## 4. Wygląd i klimat

- **Ogólne fantasy** (nie słowiańskie). Nazwy, rasy i historia świata: własne.
- **Styl voxelowy w duchu gatunku** (referencja autora: Cube World): jasne, nasycone kolory, bloczkowy teren
  z tarasami, okrągłe bloczkowe drzewa, postacie „chibi” z dużą głową, kamera za plecami postaci,
  minimapa/mapa jako bryła terenu.
- **Postacie bez rąk i nóg:** głowa i tułów, a **dłonie i stopy lewitują** obok ciała (prosta, czytelna animacja).
  Żeby nie wyglądać jak kopia, szukamy własnych proporcji, palety i stylu twarzy.
- **Skala:** postać ma ok. 3–4 bloczki wzrostu (bloczek ok. 0,5 m), więc teren jest drobniejszy i gładszy.
- **Własna tożsamość:** nie kopiujemy konkretnej gry (jej postaci, modeli, interfejsu, nazw, muzyki).
  Własne postacie, potwory, paleta, HUD i nazwy. Zrzuty referencyjne nie trafiają do repozytorium (jest publiczne).
- Teren **nie jest niszczalny**: świat w całości wynika z ziarna, zapis trzyma tylko stan gracza i świata (odkrycia, czyszczone lochy…).

## 5. Świat

### 5.1 Światy i postacie (jak w Terrarii)

- Gracz tworzy **dowolnie wiele światów** (nazwa + ziarno, losowe albo wpisane).
- **Każdą postacią można wejść do każdego świata**, także wysokopoziomową.
- Postać (poziom, drzewko, ekwipunek, wierzchowce) należy do postaci. Stan świata (odkryte miejsca,
  kapliczki, stan lochów, udawani gracze) należy do świata.
- **Odkrycia są osobne dla każdego świata i każdej postaci** (odkryta mapa, później kapliczki):
  ta sama postać w innym świecie i inna postać w tym samym świecie odkrywają wszystko od nowa.

### 5.2 Regiony

- Świat dzieli się na **regiony** (nieregularne obszary, **ok. 1,2 km** szerokości). Każdy region ma:
  biom i klimat, **przedział poziomów**, **stolicę (wioskę/miasto)**, kilka **kapliczek szybkiej podróży**
  do odkrycia, **lochy i rajdy**, własne **surowce**.
- **Nazwa regionu: biom + wymyślona nazwa** składana z sylab (np. „Las Varen”, „Góry Teldrum”), inna w każdym świecie.
  Przy wejściu do regionu na chwilę pojawia się jego nazwa i poziomy; mapa 3D pokazuje granice i nazwy odkrytych regionów.
- **Poziom regionu rośnie z odległością od startu.** Przedziały na początku szerokie, potem węższe:
  1–10, 10–20, 20–30, 30–40, 40–50, 50–55, 55–60, dalej **regiony końcowe 60+**.
- **Regiony końcowe (60+)**: poziom rośnie dalej powoli, losowe modyfikatory regionu, lepszy łup.
  Dzięki temu świat jest nieskończony, a dalsza podróż dalej ma sens.
- **Biomy** (lista na start, do rozbudowy): polany/łąki, las, góry, bagna, pustynia, śnieg, biom lawowy.
  Biom zależy od „klimatu” (np. zimno na północy, gorąco na południu) i od poziomu (lawa tylko wysoko).
- **Woda: morza i wyspy.** Świat ma poziom morza, kontynenty i wyspy; start zawsze na lądzie.

### 5.3 Miejsca

- **Stolica regionu:** handlarze, rzemieślnicy, zadania, tablica ogłoszeń, kapliczka.
  Na start (M2): wioska ok. 60–80 m z brukowanym placem i kapliczką pośrodku, domki wokół, ścieżki; bez mieszkańców.
- **Kapliczki szybkiej podróży:** trzeba je odkryć; podróż między odkrytymi. Jedna na placu stolicy i do 5 w regionie.
  Odkrywa się je podejściem blisko; podróż z mapy, skądkolwiek (dotknięcie kapliczki albo lista).
- **Lochy (dungeony):** nie tylko pod ziemią. Także obóz bandytów, mroczny gaj, ruiny wieży, krypta,
  gniazdo pająków, jaskinia lawowa. Każdy typ lochu to szablon wypełniany przez generator.
- **Rajdy:** większe lochy dla pełnej drużyny, z bossem i lepszym łupem.
- **Pierwsze lochy: trzy dla polan** (ustalone, pomysły autora + ankiety):
  - **Jak działają:** lochy naziemne są **wbudowane w świat** (jak wioski). Podziemne to **osobne mapy**,
    ale ich wejście jest częścią świata i wstępem do lochu: przed szybem kopalni stoją budynki kopalni
    i kilku wrogów, a samo wejście ładnie wpasowuje się w teren.
  - **Wnętrze:** generator składa loch z gotowych kawałków (sale, korytarze, sala bossa) według ziarna, więc
    każdy loch danego typu jest trochę inny, ale w tym samym klimacie. **Krótkie:** 5–10 minut, 3–5 sal
    z wrogami i skrzyniami, potem sala bossa.
  - **Poziom i powtórki:** loch ma poziom miejsca, w którym stoi (jak wrogowie). Po wyczyszczeniu odnawia się
    po czasie (na start ok. 30 minut gry), więc można do niego wracać.
  - **Skrzynie:** zwykłe skrzynie w salach (1–2 na loch, łup jak z wrogów, czasem enchant), skrzynia bossa
    (pojawia się po jego pokonaniu: pewny lepszy przedmiot i szansa na enchant) oraz **mimiki** – wyglądają
    jak skrzynia, ale uważny gracz dostrzeże wskazówkę (np. lekko się rusza, wystaje ząbek); gryzą przy
    otwarciu i dają lepszy łup. Połowa enchantów z lochu pochodzi z jego zestawów, reszta jest dowolna; Kopalnia koboldów: Ziemia, Ogień i Stal (pozostałe lochy do ustalenia).
  - **Kopalnia koboldów** (wejście w świecie: budynki kopalni, wózki, kilka koboldów; w środku podziemna mapa).
    - *Kobold z kilofem:* szybki, słaby, chodzi grupkami; zamach kilofem przed siebie.
    - *Kobold z procą:* stoi z tyłu na skrzyniach i rusztowaniach, strzela kamykami.
    - Boss *Wódz z Dynamitem:* rzuca laski dynamitu (kilka kół na ziemi), woła koboldy na pomoc, a ze stropu
      sypią się kamienie.
  - **Farma zajęta przez robale** (cała na powierzchni, wbudowana w świat: pola, płoty, stodoła).
    - *Czerw spod ziemi:* kopie pod ziemią (widać ruszającą się ziemię) i wyskakuje pod graczem.
    - *Żuk pancerny:* szarżuje; z przodu twardy pancerz, z boku i z tyłu łatwy do zranienia.
    - Boss *Wielki Czerw spod Stodoły:* zanurza się, wyskakuje pod graczem, zamiata ogonem; w 2. fazie
      rozwala stodołę i wypuszcza larwy.
    - **Ustalone:** przebieg jak w kopalni, ale na powierzchni: najpierw oczyszczasz 8 dużych pól dookoła stodoły
      (po 3–4 robale na pole, ścieżki między polami),
      potem ziemia pod stodołą drży i wyskakuje Wielki Czerw. Skrzynie na polach i w szopie, czasem mimik,
      po bossie skrzynia bossa. Rozwalona stodoła zostaje ruiną (deski, dziura w ziemi), aż farma się
      odnowi (ok. 30 minut gry). Połowa enchantów z farmy pochodzi z zestawów Natury, Ziemi i Krwi.
  - **Cmentarz z nekropolią** (cmentarz na powierzchni w świecie, pod nim nekropolia jako osobna mapa).
    - *Szkielet z tarczą:* blokuje ciosy z przodu – trzeba go obejść, przebić mocnym atakiem albo sparować.
    - *Szkielet łucznik:* strzela z daleka, chowa się za nagrobkami.
    - *Ghul spod ziemi:* wyskakuje z grobów, gdy gracz przechodzi; szybkie pazury.
    - Boss *Kostny Kolos* (na dole, w nekropolii): olbrzym z kości, ciężkie ciosy; w 2. fazie rozpada się
      na kilka szkieletów, a potem składa z powrotem.
    - **Ustalone:** na powierzchni ogrodzony cmentarz z nagrobkami: ghule wyskakują z grobów, gdy gracz
      przechodzi obok, łucznicy strzelają zza nagrobków. Z cmentarza schody w krypcie prowadzą do nekropolii:
      3–5 sal ze szkieletami (z tarczą i łucznikami), na końcu Kostny Kolos. Szkielet z tarczą: tarcza
      zatrzymuje zwykłe ciosy z przodu, mocny atak wytrąca ją na chwilę, sparowanie jego ciosu go ogłusza,
      z boku i z tyłu jest bezbronny. Kostny Kolos przy połowie życia rozpada się na 4 szkielety; po ok. 10 s
      ocalałe kawałki wracają i Kolos odzyskuje życie za każdy z nich. Skrzynie w salach nekropolii,
      czasem mimik, po bossie skrzynia bossa. Połowa enchantów z cmentarza pochodzi z zestawów Światłości,
      Lodu, Krwi i Burzy.
- **Wywoływanie lochów:** lochy można odpalać na wyższym poziomie trudności (np. bardzo silną postacią) – **[DO USTALENIA]** jak dokładnie (klucze, stopnie trudności, modyfikatory).

## 6. Postać i rozwój

- **Bez klas.** Jedna postać może używać każdej broni.
- **Drzewko rozwoju z odnogami archetypów:** wspólny środek, odnogi prowadzą w stronę archetypów
  (np. wojownik, łowca, mag, łotrzyk – nazwy i liczba **[DO USTALENIA]**). Można mieszać.
- **Poziomy bez limitu, miękki próg na 60:** do 60 normalne tempo, potem bardzo wolne wbijanie
  (dalej dają punkty, ale rzadko).
- **Śmierć łagodna:** powrót przy ostatniej odkrytej lub odwiedzonej kapliczce (bez kapliczki: na starcie);
  kara: utrata 10% doświadczenia potrzebnego do następnego poziomu, nigdy całego poziomu.
- Doświadczenie za pokonanych wrogów; słabsi o kilka poziomów dają coraz mniej, silniejsi trochę więcej.
  Nowy poziom: więcej zdrowia i obrażeń.

## 7. Walka

- **Zręcznościowa, z trzeciej osoby:** atak lekki/ciężki, kombinacje, unik (przewrót), blok/parada,
  umiejętności z drzewka. **Wytrzymałość** (szybko wraca) ogranicza przewroty, mocne ataki i blokowanie.
- Na start (M3) **miecz**: kombinacja trzech ciosów, mocny atak; inne bronie przyjdą z łupem.
  Przewrót chwilowo chroni przed ciosami, blok przyjmuje część obrażeń, blok tuż przed ciosem to parada
  (bez obrażeń, wróg traci równowagę).
- Wrogowie z czytelnymi zapowiedziami ataków (telegrafy: czerwone pole na ziemi wypełnia się do ciosu), bossowie z fazami.
- **Pierwsi wrogowie** żyją w obozach (1–3 sztuki), różni w biomach: Glutek (łąki, skok na miejsce gracza),
  Kłowiec (lasy, szarża po prostej), Głazownik (góry, uderzenie w ziemię wokół siebie).
  Poziom wroga zależy od miejsca: rośnie z odległością od startu, w granicach przedziału regionu.
  Wioski, kapliczki i okolica startu są bezpieczne.
- Sterowanie dotykiem od razu: **pływająca gałka ruchu** (pojawia się tam, gdzie dotkniesz lewą połową ekranu),
  przeciąganie kamery prawą połową, przyciski ataku, uniku i umiejętności.
- Na PC kamera obraca się ruchem myszy (kursor przechwycony, Esc go zwalnia i otwiera pauzę).

## 8. Łup i przedmioty

- **Rzadkości** (ustalone): zwykły, niezwykły, rzadki, epicki, legendarny. Rzadsze mają więcej slotów na enchanty.
- **Miejsca na postaci** (ustalone): broń, druga ręka, głowa, tułów, dłonie, stopy, amulet, pierścień.
- **Bronie** (ustalone, na start): miecze, topory i młoty, jednoręczne i dwuręczne. Druga ręka: tarcza
  albo druga broń jednoręczna; broń dwuręczna zajmuje obie ręce.
- **Statystyka bazowa** (ustalone): zależy od rodzaju i poziomu przedmiotu (poziom = poziom wroga, z którego
  wypadł): broń – obrażenia (dwuręczna więcej, wolniej), tarcza – blok, zbroja – pancerz i zdrowie,
  biżuteria – trochę zdrowia i wytrzymałości. Bez losowych cech liczbowych.
- **Enchanty** (ustalone, pomysł autora): przedmioty mają sloty na enchanty według rzadkości – zwykły 0,
  niezwykły 1, rzadki 2, epicki 3, legendarny 3 + własny legendarny efekt (na stałe, zawsze na V).
  Każda rzadkość ma małą szansę (ok. 3%) na jeden slot więcej.
  - Enchant to efekt jak dotychczasowe legendarne (szansa przy trafieniu itp.). Te same enchanty na kilku
    slotach **sumują szanse**; ponad 100% efekt działa na pewno, a nadwyżka to szansa na drugi raz z rzędu.
    Krótka przerwa między odpaleniami tego samego efektu.
  - **Poziomy I–V** (cyfry rzymskie) zwiększają siłę i szansę. Poziom należy do enchantu w **kolekcji**
    (ulepszenie działa na wszystkich przedmiotach z tym enchantem). Ulepszanie: kolejne znalezione kopie
    albo esencja u zaklinacza (z poziomu L: 2·L esencji rzadkości następnego poziomu – niezwykłej, rzadkiej,
    epickiej; liczby do dostrojenia).
  - **Kolekcja enchantów**: znaleziony enchant zostaje na stałe; nałożenie go u zaklinacza kosztuje surowce
    i esencję (główny surowiec przedmiotu z jego progu: 2 + poziom enchantu, i 1 esencja według poziomu),
    wyjęty wraca do kolekcji (darmowo). Wkładać i wyjmować można tylko u zaklinacza – stoi na rynku każdej
    stolicy regionu. Enchanty broni (przy trafieniu) pasują do broni, enchanty zbroi
    (przy przewrocie, bloku, otrzymaniu ciosu) do zbroi; biżuteria przyjmuje oba.
  - Skąd: rzadko z wrogów, częściej z silniejszych; potem głównie z lochów.
  - **Księga legend**: kolekcja zdobytych legendarnych przedmiotów.
  - **Zestawy enchantów** (ustalone, pomysł autora): enchanty należą do zestawów tematycznych po 3
    (np. ogień, lód, krew, burza, ziemia, woda, natura, powietrze, światłość, ciemność, czas, trucizna,
    iluzja, stal, anielskie, smocze), żeby gracz mógł grać „swoją fantazję”. **Trzy enchanty z jednego
    zestawu na jednym przedmiocie** dają dodatkowy efekt zestawu (więc pełny zestaw mieści się na
    przedmiotach z 3 slotami: epickich, legendarnych albo z dodatkowym slotem). Zestaw jest „na broń” albo
    „na zbroję”, żeby dało się go skompletować na jednym przedmiocie; biżuteria przyjmuje oba.
    Zestawów przybywa stopniowo (najpierw 3–4), każdy wyraźnie inny; lochy tematyczne częściej dają
    enchanty swojego zestawu. [DO USTALENIA: mieszane zestawy tylko na biżuterię]
  - **Zasada projektowania** (ustalone): każdy enchant i zestaw ustalamy z autorem w ankietach wielokrotnego
    wyboru. Każdy żywioł ma swój **stan na wrogu**; enchanty zestawu go nakładają, a **bonus zestawu
    przemienia ten stan** w coś widowiskowego. Bossowie i silni wrogowie są odporni na „twarde” stany
    (np. zamrożenie zamienia się w mocne spowolnienie). Limit efektów na ekranie (telefony).
  - **Pierwsze cztery zestawy** (ustalone, pomysły autora + dopiski z ankiety; wszystkie na broń – przy
    trafieniu; nazwy robocze, do potwierdzenia):
    - **Burza** – stan: *naelektryzowanie* (stacki od każdego efektu burzy).
      - *Burzowy Szept*: łańcuch błyskawic przeskakujący z wroga na wroga (3–5 skoków; zastępuje wiązkę).
      - *Pierścień Burzy*: nova błyskawic, która powoli rozchodzi się wokół trafionego wroga i wraca do
        niego, lekko ściągając wrogów do środka.
      - *Gniew Niebios*: piorun z nieba na wroga w pobliżu – najpierw na naelektryzowanych, zadaje im więcej.
      - Zestaw *Oko Burzy*: po zebraniu iluś (na start 12) stacków naelektryzowania nad postacią pojawia się chmura
        burzowa, która co chwilę razi wrogów piorunami; ładunki zebrane w tym czasie przedłużają ją
        i przyspieszają pioruny.
    - **Krew** – stan: *krwawienie* (stacki, obrażenia w czasie).
      - *Rozdarcie*: trafienie może nałożyć stack krwawienia.
      - *Pijawka*: szansa na wyssanie życia z wroga, mocniejsza na krwawiących.
      - *Krwawa Erupcja*: krwawiący wróg może eksplodować krwią, przenosząc krwawienie na wrogów wokół.
      - Zestaw *Krwawy Wir*: krew z zabitych zbiera się w krople wirujące wokół postaci – w różnych
        odległościach, na różnych wysokościach i pod różnymi kątami (wir, nie okręgi). Im więcej zabitych,
        tym więcej kropel; krople ranią i nakładają krwawienie na wrogów, przez których przelatują.
        Pełny wir (12 kropel) wybucha falą krwi wokół, a krople leczą postać (2% zdrowia za kroplę);
        bez nowych zabitych krople po chwili opadają.
    - **Lód** – stan: *chłód* (stacki od każdego efektu lodu; każdy widocznie spowalnia ruch i ataki).
      Po iluś stackach wróg **zamarza w lodowym krysztale** i otrzymuje w nim więcej obrażeń (bossowie
      i silni wrogowie: tylko mocne spowolnienie).
      - *Lodowe Kolce*: nova mrozu – wybuch lodowych kolców wokół postaci, wystających z ziemi pod kątem
        na zewnątrz.
      - *Kryształowa Fala*: fala kryształów od trafionego wroga do tyłu, w kształcie stożka.
      - *Zamieć*: burza śnieżna na obszarze wokół trafionego wroga, rani w czasie i co chwilę nakłada chłód.
      - Zestaw *Pękający Lód*: gdy zamrożenie się kończy albo wróg w krysztale ginie, kryształ wybucha,
        raniąc i mocno mrożąc wrogów wokół (zamrażanie łańcuchowe).
      - Liczby lodu (pierwsze ustawienia, do dostrojenia): zamrożenie przy 5 stackach, trwa 2,5 s, wróg
        w krysztale dostaje +30% obrażeń, potem 2 s nie da się go zamrozić; każdy stack chłodu spowalnia o 10%.
    - **Ogień** – stan: *podpalenie* (stacki, obrażenia w czasie).
      - *Żar*: trafienie może podpalić cel.
      - *Feniks*: z postaci w stronę wroga wylatuje ognisty feniks, podpalając wszystkich na pasie ok.
        4 bloków; ziemia na pasie płonie kilka sekund i podpala każdego, kto w nią wejdzie.
      - *Ogniste Tornado*: tornado ognia błądzi chaotycznie po polu walki, skręcając w stronę wrogów.
      - Zestaw *Pożoga*: podpalenie zadaje wszystkie swoje obrażenia w 1 sekundę, z widocznym wybuchem
        płomienia.
  - **Zestawy na zbroję** (ustalone, ankiety: motywy Natura, Stal, Ziemia i Światłość; najpierw Natura i Stal,
    potem Ziemia i Światłość, potem bonusy zestawów). Enchanty zbroi odpalają się **przy przewrocie,
    przy bloku i parowaniu, przy otrzymaniu ciosu albo przy niskim zdrowiu**; po parowaniu efekty bloku są
    mocniejsze (×1,5). Pomysły na później: Ścieżka Pnączy, Ognisty Ślad.
    - **Natura** – stan: *oplątanie* (stacki pnączy; każdy spowalnia chodzenie o 8%). Przy 5 stackach wróg
      jest przyrośnięty do ziemi na 2 s: może bić, ale nie chodzi, nie szarżuje i nie skacze; potem 2 s
      odporności. Silni wrogowie (golemy, bossowie) tylko mocno zwalniają. Stacki znikają 4 s po ostatnim.
      - *Ciernie* (przy otrzymaniu ciosu): z pancerza wystrzeliwują kolce – oddają napastnikowi część
        obrażeń (od siły broni) i go oplątują; mniejsze kolce ranią wrogów tuż obok.
      - *Drugi Oddech* (przy niskim zdrowiu, poniżej 35%; raz na 60 s): wybuch liści i kwiatów leczy postać
        (na V 25% zdrowia) i mocno oplątuje wrogów wokół.
      - *Kwitnąca Tarcza* (przy bloku i parowaniu): wokół postaci rozkwita wielki kwiat, który odpycha
        wrogów, rani ich i oplątuje korzeniami.
    - **Stal** – stan: *pęknięty pancerz* (stacki rys; każdy +4% otrzymywanych obrażeń, do 10 stacków,
      znikają 6 s po ostatnim; widać pęknięcia i odpryski).
      - *Riposta* (przy bloku i parowaniu): widmowe stalowe ostrze od razu kontruje atakującego mocnym
        cięciem (po parowaniu mocniejszym).
      - *Stalowy Wir* (przy przewrocie): wokół postaci wirują ostrza i tną wrogów, przez których się
        przetacza.
      - *Odbicie* (przy bloku i parowaniu): cios odbija się stalową falą uderzeniową w stożku przed postacią;
        zablokowana włócznia wraca do rzucającego.
    - **Ziemia** – stan: *ogłuszenie* (stacki wstrząsu, znikają 4 s po ostatnim). Przy 5 stackach wróg jest
      ogłuszony na 1,5 s: przerywa atak i stoi, nad głową krążą gwiazdki; potem 2 s odporności. Silni wrogowie
      tylko się chwieją (krótko przerywają atak).
      - *Wstrząs* (przy przewrocie): gdy przewrót się kończy, ziemia pęka, a pierścień kamiennych bloków
        wyskakuje wokół postaci, raniąc i ogłuszając.
      - *Kamienna Skóra* (przy otrzymaniu ciosu): ciało pokrywają kamienne płyty, które przez 4 s zmniejszają
        obrażenia (na V o 30%); odpryski ogłuszają napastnika.
      - *Kamienny Krąg* (przy niskim zdrowiu, raz na 60 s): wokół postaci wyrasta krąg kamiennych filarów,
        który odpycha wrogów na zewnątrz, ogłusza ich i przez chwilę nie wpuszcza do środka.
    - **Światłość** – stan: *oślepienie* (stacki blasku, znikają 4 s po ostatnim; każdy daje wrogowi 10% szans
      na chybienie). Przy 5 stackach wróg jest oślepiony na 2 s: zawsze chybia i błądzi; potem 2 s odporności.
      Silni wrogowie tylko częściej chybiają.
      - *Bariera Światła* (przy otrzymaniu ciosu): kopuła ze złotych płytek światła pochłania obrażenia przez
        5 s (na V do 20% zdrowia); gdy pęka albo gaśnie, rozbłyska, oślepiając wrogów wokół.
      - *Oślepiający Błysk* (przy bloku i parowaniu): tarcza rozbłyska światłem w stożku przed postacią, raniąc
        i oślepiając wrogów.
      - *Świetlisty Ślad* (przy przewrocie): w miejscu startu zostaje świetlista kopia postaci, która po chwili
        wybucha blaskiem, raniąc i oślepiając wrogów.
    - **Bonusy zestawów zbroi** (ustalone, ankiety; liczby na poziomie V, niższe poziomy słabiej, do dostrojenia):
      - Natura – *Pożerające Korzenie*: korzenie przyrośniętego wroga wysysają z niego życie (co 0,5 s 15% ciosu
        broni, przez cały czas przyrośnięcia), a zielone iskry lecą do postaci i leczą ją (1,5% zdrowia za każde
        wyssanie). W chwili przyrośnięcia pnącza przeskakują na najbliższego wroga (do 4 m) i oplątują go
        (2 stacki).
      - Stal – *Stalowa Łuska*: każda rysa na wrogach w pobliżu (do 8 m) daje postaci stalową łuskę, widoczną
        na ciele (najwyżej 5; każda −4% otrzymywanych obrażeń). Przy pełnych łuskach cios wroga odbija się
        z iskrami: napastnik dostaje 60% ciosu broni.
      - Ziemia – *Skalny Pancerz*: każde ogłuszenie wroga daje postaci kamienną płytę na ciele (najwyżej 3).
        Płyta pochłania cały jeden cios (także zablokowany) i pęka: odłamki ranią napastnika (50% ciosu broni)
        i go ogłuszają (2 stacki). Płyty zostają aż do trafienia.
      - Światłość – *Anielskie Skrzydła*: 3 oślepienia w ciągu 10 s dają postaci świetliste skrzydła na 6 s:
        leczą (2% zdrowia na sekundę), postać biega i przewraca się o 30% szybciej, a każde chybienie wroga
        wypuszcza w niego pióro-promień (50% ciosu broni, 1 stack blasku).
- **Łup na ziemi** (ustalone): świecący worek w kolorze rzadkości, podniesienie przez podejście.
- **Wygląd** (ustalone): wszystko, co postać nosi, widać na niej (bryłki), kolor według materiału i poziomu.
- **Legendy z unikalnymi efektami** (pierwsze trzy, pomysł autora; nazwy to propozycje):
  Trzęsienie Ziemi – młot dwuręczny, szansa na falę uderzeniową przy trafieniu;
  Burzowy Szept – miecz jednoręczny, szansa na wiązkę błyskawic;
  Widmowy Wir – topór, szansa, że widmowy topór zatoczy krąg wokół postaci.
- **Plecak**: 30 miejsc (ustalone). **Plecaki i torby** (z tkanin) powiększą go później.
- **Rozbieranie** (ustalone): niepotrzebne przedmioty rozbiera się na surowce według materiału i poziomu
  (drabinka z sekcji 9; biżuteria daje kamienie szlachetne), rzadsze dają więcej i esencję swojej rzadkości.

## 9. Surowce, crafting i handel

- **Crafting nie jest obowiązkowy:** wszystko da się zdobyć z łupu. Crafting to skrót, kontrola i droga do części legend.
- Surowce można też **sprzedać/wymienić** (handlarze, udawani gracze – **[DO USTALENIA]** czy jest rynek).
- **Drabinka surowców** (szkic, nazwy robocze):

| Poziomy | Ruda | Skóra (zwierzyna) | Drewno (kostury, łuki) | Tkanina (z humanoidów) | Zioła (eliksiry) |
|---|---|---|---|---|---|
| 1–10 | miedź | cienka skóra | brzoza | len | zioła łąkowe |
| 10–20 | żelazo | zwykła skóra | dąb | wełna | zioła leśne |
| 20–30 | srebro | gruba skóra | sosna górska | płótno | zioła górskie |
| 30–40 | ciemne żelazo | twarda skóra | cis bagienny | jedwab | zioła bagienne |
| 40–50 | szkarłatny kruszec | łuska | drewno pustynne | runiczna tkanina | zioła pustynne i śnieżne |
| 50–60 | żarowiec | smocza skóra | drewno żarowe | tkanina cienia | zioła lawowe |

- Do tego: **kamienie szlachetne** (z rud), **części potworów** (kły, rdzenie) na ulepszenia i legendy.
- **Zbieranie** (ustalone): złoża w świecie (skała z rudą, młode drzewko do ścięcia, roślinka); przytrzymanie
  przycisku „Zbierz”, zebrane złoże odrasta po czasie (10 minut). Skóra – z **zajęcy** (uciekają, padają od 1–2
  ciosów), tkanina (len) – z **goblinów** (mieszane obozy: dźgacze i miotacze oszczepów).
- Pierwsze zioło (propozycja): **słoneczny dzwonek** – zioła łąkowe z poziomów 1–10.

## 10. Udawani gracze (symulowany świat MMO)

- Spotykamy ich losowo: podróżują, walczą z potworami, zbierają surowce, odpoczywają w stolicach.
- **Drużyna:** możemy ich zaprosić albo oni zapraszają nas.
- **Wyszukiwarka drużyn do lochów (dungeon finder):** dobiera losową drużynę i przenosi do lochu.
- **[DO USTALENIA]** Czy udawani gracze handlują, piszą na czacie, mają gildie?

## 11. Wierzchowce

- **Naziemne** wcześniej, **latające** później (zasięg widzenia na telefonie mniejszy).
- **[DO USTALENIA]** Skąd się biorą: oswajanie w biomie, drop z bossów, zakup w stolicy?

### 11.1 Okręt i morze

**Ustalone z autorem:**

- **Skąd:** przystanie na wybrzeżach (pomost i zacumowany okręt), za darmo, od pierwszego poziomu, widoczne na mapie.
- **Armaty:** burta w stronę kamery – patrzysz w bok, widać łuk lotu kul, przycisk ataku odpala całą burtę, potem ładowanie.
- **Przeciwnicy:** statki piratów (krążą, strzelają burtą, zostawiają pływający łup), Kraken (rzadki boss na głębokiej
  wodzie: macki biją w pokład, między nimi pokazuje się głowa do ostrzelania), mniejsze potwory (rekiny, węże morskie).
- **Zatopienie:** okręt tonie, gracz dopływa wpław, po minucie okręt czeka naprawiony w swojej przystani. Nic nie przepada.

**Dobrane przy robieniu (do zmiany po graniu):**

- Kadłub 220 i 18 obrażeń na kulę na 1. poziomie, rosną z poziomem postaci; 3 armaty na burtę, ładowanie 2,6 s.
- Kadłub naprawia się sam (2% na sekundę po 10 s spokoju). Na pokładzie gracz stoi za sterem i nie obrywa.
- Poziomy wrogów na morzu biorą się z regionów, które ciągną się pod wodą.
- Kraken: 4 macki po 80 życia, głowa 440; głowa zostaje dłużej, gdy odcięto wszystkie macki. Wraca po 20 minutach gry.
- Położenie okrętu nie jest zapisywane: po wczytaniu gry każdy okręt stoi w swojej przystani.

## 12. Meta i interfejs (od startu)

- **Menu główne:** graj, opcje, „Co nowego”, „Plan prac”, wyjście.
- **Lista postaci i lista światów;** zapisy przypisane do postaci (postać = osobny plik), światy osobno.
- **Minimapa** w rogu: płaski widok z góry z cieniowaniem rzeźby terenu, północ zawsze u góry, strzałka postaci.
- **Mapa świata** jako bryła terenu 3D z bloczków (obracanie, przybliżanie palcami i myszą).
  Obie pokazują **tylko odkryte miejsca** – świat odsłania się podczas zwiedzania.
- **Automatyczne aktualizacje przez GitHub** (repo publiczne): gra pobiera samą paczkę z grą (`.pck`),
  a nie całe APK. Pełna instalacja tylko przy zmianach silnika/ustawień projektu.
- **„Co nowego” (changelog):** lista wersji z opisem zmian, czytana z pliku w grze.
- **„Plan prac” (roadmap):** co jest zaplanowane, czytane z pliku w grze.

## 13. Czego nie będzie (na razie)

- Niszczenia i budowania terenu.
- Prawdziwego trybu sieciowego (gra jest dla jednej osoby).
- Klas postaci.
