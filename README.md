# InkSeed 3D

InkSeed 3D je potezna igra za dva igrača na istom iPhone-u ili iPad-u. Igrate na providnoj kocki sa mrežom od 3 × 3 do 20 × 20 kvadratića po strani. Cilj je da protivniku ponestane legalnih poteza.

## Kako se igra

1. Izaberi veličinu kocke, tapni na slobodna temena mreže da postaviš 3–6 početnih tačaka i pritisni **Start Match**.
2. Povuci liniju od jedne tačke do druge ili napravi petlju do početne tačke. Linija ide duž ivica kvadratića i može da pređe na susednu stranu kocke. Sa postojećom linijom sme da se sastane samo u zajedničkoj krajnjoj tački.
3. Tapni na jedno od osvetljenih slobodnih temena duž nove linije da dodaš tačku. Nova tačka deli liniju na dve veze. Svaka tačka može imati najviše tri veze, a petlja troši dve veze na početnoj tački.
4. Ako sledeći igrač nema legalan potez, drugi igrač pobeđuje. U režimu **Paint the Match** možeš da obojiš zatvorena polja koja se prostiru preko jedne ili više strana.

## Gestovi za kocku

- **Crtanje.** Jednim prstom povuci od čvora ili od osvetljenog vrha započete linije.
- **Rotacija.** Povuci jednim prstom od tačke izvan siluete kocke. Ako kocka ispuni ekran, povuci dva prsta zajedno.
- **Zumiranje.** Raširi ili skupi dva prsta da zumiraš deo mreže do 4×.
- **Pomeranje kadra.** Kad je kocka zumirana, povuci tri prsta zajedno da pomeriš kadar uz isti zum i ugao.
- **Prikaz cele kocke.** Dvaput tapni izvan siluete ili na naslov **InkSeed 3D**. Trenutni ugao se zadržava.

Ikonica kocke u zaglavlju prikazuje ili skriva mrežu i stranice.

## Prikaz na iPhone-u i iPad-u

<p>
  <img src="docs/screenshots/iphone.png" alt="InkSeed 3D na iPhone-u: staklena kocka i panel za postavljanje tačaka" width="260">
  <img src="docs/screenshots/ipad.png" alt="InkSeed 3D na iPad-u: staklena kocka i panel za postavljanje tačaka" width="380">
</p>

## Pokretanje u Xcode-u

Projekat je proveren u Xcode-u 27.2.

```sh
git clone https://github.com/sgazz/inkseed3d.git
cd inkseed3d
open InkSeed3D.xcodeproj
```

U Xcode-u izaberi šemu **InkSeed3D**, zatim iPhone ili iPad simulator i pritisni **⌘R**.
