# InkSeed 3D

InkSeed 3D je potezna strateška igra za iPhone i iPad. Crtaš po mreži na providnoj kocki ili trougaonoj prizmi, prelaziš preko ivica i dodaješ čvorove. Cilj je da protivniku ponestane legalnih poteza.

## Table, režimi i teme

Pre prve tačke, u meniju pored dimenzija izaberi **Cube** ili **Triangular Prism** i od 3 do 20 podela po ivici. Prizma ima kvadratnu mrežu na tri pravougaone strane i trougaonu mrežu na oba kraja.

| Režim | Ko igra | Početne tačke |
| --- | --- | --- |
| **2 Players** | Dva igrača na istom uređaju | 3–7 |
| **vs AI** | Ti igraš prvi, AI odgovara | 3–7 |
| **AI vs AI** | Dva AI igrača, uz **Pause** i **Resume** | 3–12 |

Oba AI režima rade lokalno, bez interneta, na oba oblika table. U meniju **⋯ → Theme** možeš da izabereš **Dark**, **Neon** ili **Light**. Aplikacija pamti izbor teme.

## Kako se igra

1. Izaberi režim, tapni na slobodna temena da postaviš početne tačke i pritisni **Start**.
2. Povuci liniju od jedne tačke do druge ili napravi petlju do početne tačke. Linija prati ivice mreže i može da pređe na susednu stranu. Sa postojećom linijom sme da se sastane samo u zajedničkom krajnjem čvoru.
3. Tapni na osvetljeno slobodno teme duž nove linije da dodaš čvor. Svaki čvor može imati najviše tri veze, a petlja troši dve veze na početnom čvoru.
4. Kad sledeći igrač nema legalan potez, drugi pobeđuje. U **Paint the Match** možeš da obojiš zatvorena polja, uključujući ona preko više strana.

**Hint** prikazuje legalnu putanju. **Undo** vraća poslednji potez, a u režimu **vs AI** vraća i odgovor AI-ja ako je već odigrao.

## Gestovi za tablu

- **Crtanje.** Povuci jednim prstom od čvora ili od istaknutog vrha započete linije.
- **Rotacija.** Povuci jednim prstom izvan siluete table ili povuci dva prsta zajedno.
- **Zumiranje.** Raširi ili skupi dva prsta da zumiraš do 4×.
- **Pomeranje kadra.** Povuci tri prsta zajedno dok je tabla zumirana.
- **Prikaz cele table.** Dvaput tapni izvan siluete ili na naslov **InkSeed 3D**. Trenutni ugao se zadržava.

Dugme za mrežu u zaglavlju uključuje ili skriva stranice i mrežu.

## Prikaz na iPhone-u i iPad-u

Kocka i Neon tema na iPhone-u, trougaona prizma i Light tema na iPad-u.

<p>
  <img src="docs/screenshots/iphone.png" alt="InkSeed 3D na iPhone-u — kocka u Neon temi sa odigranim potezima" width="260">
  <img src="docs/screenshots/ipad.png" alt="InkSeed 3D na iPad-u — trougaona prizma u Light temi sa 12 početnih tačaka u režimu AI vs AI" width="380">
</p>

## Pokretanje u Xcode-u

Projekat je proveren u Xcode-u 27.2.

```sh
git clone https://github.com/sgazz/inkseed3d.git
cd inkseed3d
open InkSeed3D.xcodeproj
```

U Xcode-u izaberi šemu **InkSeed3D**, zatim iPhone ili iPad simulator i pritisni **⌘R**.
