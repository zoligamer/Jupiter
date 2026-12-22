# Változási Napló

## Jupiter v2.4.0

- **Saját Órarend Események:** Helyi egyéni órák, konzultációk és programok hozzáadása (egyszeri, heti, páros/páratlan heti és kétheti ismétlődéssel), natív dial óraválasztóval, naptárral és saját ikonokkal (online, offline, ICS és widget integrációval).
- **Tárgyfelvétel Tervező v2:** Korlátok nélküli élő Neptun tantárgy- és kurzusszinkron (kizárólag a modul megnyitásakor/kérésre tölt be), aktív félévi eredmények és státuszok áttekintése/szimulációs szerkesztése, több mentett tervverzió (`Terv A / B`), közös ütközésvizsgálat a saját órákkal, **Automata Órarend-Generáló**, és egykattintásos előnézet a fő órarendbe.
- **Duolingo-stílusú Natív Widget Motor:** Élő natív `Chronometer` visszaszámláló, azonnali feloldáskori és órahatár-átmeneti frissítés (`AlarmManager` + `USER_PRESENT`), valamint átfogó háttérszinkron.
- **Teljes Offline-First & Titkosított Tárolás:** Megszűnt az időszakok és tantárgyak újraindítás utáni eltűnése; minden fő és másodlagos fül (`EncryptedSharedPreferences`) titkosított helyi cache-t használ, és fiók-/gyorsítótár-váltáskor az egyéni adatok is tisztán törlődnek.
- **Adatforgalom-kímélő mód & ICS belépés:** Mobilneten csak helyi tárhelyből tölt (Wi-Fi-n automatikusan frissít), továbbá `.ics` fájl vagy link már a belépési képernyőről is betölthető.

---

## Jupiter v2.3.1

- **Biztonságos és tiszta frissítési folyamat:** Az alkalmazást mostantól nem jelzi tévesen kártékonynak a Google Play Protect, és a telepítés zökkenőmentesen végbemegy.
- **Miért jelzett korábban a telefon?** A régebbi kiadásokban egy belső automata frissítő közvetlenül a háttérben töltötte le az új verziót, amihez közvetlen csomagtelepítési engedélyre volt szüksége. A Google automatikus védelmi rendszere ezt a háttérbeli APK-letöltési mintát kockázatosnak ítélte meg, mivel a kártékony trójai letöltők is hasonló módszert használnak.
- **Biztonságos böngészős átirányítás:** A belső APK-telepítő mechanizmust és a hozzátartozó jogosultságot teljesen eltávolítottuk. Új verzió megjelenésekor az alkalmazás biztonságosan megnyitja a Jupiter hivatalos weboldalát a telefon alapértelmezett böngészőjében, ahonnan két kattintással letölthető a frissítés.
- **Google Play megfelelőség:** A kockázatos jogosultság kivezetésével az alkalmazás teljes mértékben megfelel a Google Play Áruház biztonsági követelményeinek is.
- **Letisztultabb ellenőrzőkódok:** Megszüntettük a felesleges duplikációkat, így mostantól kizárólag az áttekinthető .apk.sha256 ellenőrző fájlok készülnek el a letöltések mellé.

---

## Jupiter v2.3.0

- **Kezdőképernyő widgetek:** Az órarend, az egyetemi egyenleg, a kreditek, az üzenetek és a fontos határidők már közvetlenül a telefon kezdőképernyőjén is láthatók.
- **Mester vezérlősáv:** Egyetlen összefoglaló kártyán követheted a következő órád termét és kezdési idejét, valamint az új üzenetek és teendők jelzőfényeit.
- **Kérdőívek és véleményezések:** A tantárgyi és tanári kérdőíveket mostantól közvetlenül az alkalmazásból töltheted ki külön jelszómegadás nélkül.
- **Több mint harminc új színtéma:** Rengeteg új színvilág közül válogathatsz a hangulatos éjszakai stílusoktól a letisztult világos megjelenésekig.
- **Automatikus szezonális megjelenés:** Bekapcsolhatod, hogy az alkalmazás színei maguktól igazodjanak az aktuális évszakhoz vagy a közelgő ünnepekhez.
- **Lebegő témaválasztó:** A beállításokban egy kényelmesen görgethető, színes kis dobozokból álló ablakban próbálhatod ki a különböző stílusokat.
- **Megbízhatóbb widget működés:** Kijavítottuk a kreditek modul hibáját, így minden kezdőképernyős elem gyorsan és stabilan indul el.
- **Szebb frissítési ablak:** Az új verziók bemutatója mostantól formázott szövegekkel és képekkel jelenik meg.
- **Biztonságosabb letöltések:** A letölthető telepítőcsomagok mellé automatikusan elkészül a modern ellenőrzőkód is a fájlok eredetiségének megerősítésére.
