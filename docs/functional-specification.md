# PrintGlance – funkční specifikace

Verze dokumentu: odpovídá aplikaci **1.2.1+8** (stav `main` k 5. 10. 2026, viz [CHANGELOG](../CHANGELOG.md)).

Dokument popisuje, co aplikace dělá a jak se chová podle zdrojového kódu. Není to popis ověřeného chování: co bylo vyzkoušeno na reálném zařízení, je shrnuto v kapitole [Stav ověření](#12-stav-ověření). Klíče, názvy polí a hodnoty uvedené níže odpovídají kódu v `lib/`.

## Obsah

1. [Účel a rozsah](#1-účel-a-rozsah)
2. [Platforma a prostředí](#2-platforma-a-prostředí)
3. [Uživatelské scénáře](#3-uživatelské-scénáře)
4. [Obrazovka a ovládací prvky](#4-obrazovka-a-ovládací-prvky)
5. [Funkční požadavky](#5-funkční-požadavky)
6. [Komunikace s tiskárnou](#6-komunikace-s-tiskárnou)
7. [Datový model](#7-datový-model)
8. [Stavy tiskárny](#8-stavy-tiskárny)
9. [Lokalizace](#9-lokalizace)
10. [Nefunkční požadavky a bezpečnost](#10-nefunkční-požadavky-a-bezpečnost)
11. [Známá omezení](#11-známá-omezení)
12. [Stav ověření](#12-stav-ověření)
13. [Struktura zdrojového kódu](#13-struktura-zdrojového-kódu)

---

## 1. Účel a rozsah

PrintGlance je mobilní aplikace, která umožní **rychle se podívat na stav tisku** na 3D tiskárně Bambu Lab. Název lze číst jako „rychlý pohled“ (angl. *glance*) na průběh tisku. Aplikace je přepis původní macOS aplikace [talic/PrintGlance](https://github.com/talic/PrintGlance).

PrintGlance je **nezávislý, neoficiální projekt**. Není to oficiální aplikace Bambu Lab a není s touto firmou nijak spojena, ani ji firma neschvaluje či nesponzoruje. Název „Bambu Lab“ a související názvy se používají jen k popisu toho, s jakými tiskárnami aplikace pracuje, a patří jejich vlastníkům. Upozornění platí pro všechny platformy a zobrazuje se i v nastavení aplikace.

**Co aplikace dělá**

- připojí se k jedné tiskárně Bambu Lab v místní síti (LAN) a zobrazuje její stav v reálném čase,
- ukazuje stav tisku, průběh v procentech, zbývající čas, název tiskové úlohy a teploty trysky a podložky,
- pamatuje si údaje o tiskárně, takže se po spuštění připojí sama.

**Co aplikace nedělá**

- neovládá tiskárnu (nespouští, nepozastavuje ani neruší tisk),
- nepoužívá cloud Bambu Lab ani aplikaci Bambu Studio, komunikuje přímo s tiskárnou,
- neposílá upozornění a nesleduje tiskárnu na pozadí,
- nepodporuje více tiskáren najednou (viz [Známá omezení](#11-známá-omezení)).

## 2. Platforma a prostředí

| Položka | Hodnota |
|---------|---------|
| Cílová platforma | Android |
| Framework | Flutter (Dart SDK `>=3.13.1 <4.0.0`) |
| Identifikátor aplikace | `com.example.print_glance_android` |
| Název v systému | PrintGlance |
| Minimální verze Androidu | určuje Flutter (`flutter.minSdkVersion`), v projektu není nastavena ručně |
| Oprávnění | `android.permission.INTERNET` (deklarováno v hlavním manifestu) |
| Síť | tiskárna musí být dosažitelná z telefonu v místní síti, port **8883** (MQTT přes TLS) |
| Závislosti | `mqtt_client`, `shared_preferences`, `flutter_secure_storage`, `flutter_localizations` |

Projekt obsahuje i složku `windows/` z původní šablony Flutteru. Nejde o podporovanou cílovou platformu, tato specifikace ji nepopisuje.

## 3. Uživatelské scénáře

| Č. | Scénář | Průběh |
|----|--------|--------|
| S1 | První spuštění | Uživatel vyplní název (nepovinný), IP adresu a přístupový kód tiskárny a stiskne **Uložit a připojit**. Po úspěšném připojení se formulář skryje a zobrazí se karta tiskárny. |
| S2 | Další spuštění | Aplikace načte uložené údaje a připojí se automaticky. Formulář zůstane skrytý. |
| S3 | Sledování tisku | Uživatel otevře aplikaci a na kartě vidí stav, procenta, zbývající čas, název úlohy a teploty. |
| S4 | Výpadek spojení | Spojení se přeruší. Aplikace se pět krát pokusí připojit sama (zhruba minutu), stav je po tu dobu „Připojování…“. Když se to nepodaří, stav se změní na „Chyba připojení“, data z karty zmizí a uživatel může stisknout **Zkusit znovu**. |
| S5 | Špatné údaje | Pole se zvýrazní chybovou hláškou, případně se po neúspěšném připojení zobrazí formulář a upozornění. |
| S6 | Změna tiskárny nebo kódu | Uživatel otevře nastavení (ikona ozubeného kola), změní údaje a znovu stiskne **Uložit a připojit**. |
| S7 | Zapomenutí tiskárny | Uživatel v nastavení stiskne **Zapomenout tiskárnu** a potvrdí. Údaje se smažou. |
| S8 | Jazyk a vzhled | Uživatel v nastavení změní jazyk nebo motiv. Volba se uloží. |

## 4. Obrazovka a ovládací prvky

Aplikace má jedinou obrazovku (`HomeScreen`) s posuvným obsahem.

### 4.1 Horní lišta

- Nadpis: **PrintGlance** (klíč `title`), vycentrovaný.
- Ikona **ozubeného kola**: přepíná zobrazení formuláře s nastavením (zobrazit/skrýt).

### 4.2 Nastavení (zobrazuje se podle stavu)

Pořadí prvků shora dolů:

| Prvek | Popis |
|-------|-------|
| Název tiskárny | Textové pole, nepovinné. Nápověda `X1E`. |
| IP adresa tiskárny | Textové pole s numerickou klávesnicí. Nápověda např. `192.168.1.50`. Zobrazuje chybu `error_ip_invalid`. |
| Přístupový kód | Textové pole, výchozí stav skrytý. Ikona oka přepíná zobrazení. Zobrazuje chybu `error_code_required`. |
| Uložit a připojit | Primární tlačítko. |
| Zapomenout tiskárnu | Sekundární tlačítko s potvrzovacím dialogem (**Zrušit** / **Zapomenout tiskárnu**). |
| Sériové číslo | Jen informativní, vybratelný text (lze zkopírovat). Zobrazí se až poté, co tiskárna poslala první zprávu; do té doby chybí. |
| Jazyk aplikace | Výběr z dialogu: Čeština, English. |
| Vzhled | Přepínač tří hodnot: Systém, Světlý, Tmavý. |
| Upozornění | Malý vycentrovaný text (klíč `disclaimer`) na konci nastavení: aplikace je nezávislá, neoficiální a není spojena s Bambu Lab. |

Formulář je při prvním spuštění viditelný. Skryje se, když jsou uloženy údaje o tiskárně (při startu), nebo po úspěšném připojení.

### 4.3 Karta tiskárny

Zobrazuje se vždy (i bez připojení) pod formulářem. Obsahuje zleva doprava textové údaje a vpravo kruhový ukazatel průběhu.

| Údaj | Podmínka zobrazení | Obsah |
|------|--------------------|-------|
| Stav připojení | vždy | barevná tečka a text: Připojování… (oranžová), Připojeno (zelená), Odpojeno (šedá), Chyba připojení (červená) |
| Název tiskárny | vždy | zadaný název, jinak `-` |
| Tiskne se | tiskne se a známe název úlohy | `subtask_name` z tiskárny |
| Zbývá | tiskne se a zbývá více než 0 minut | např. `2 h 15 min`, nebo `45 min` |
| Tryska | vždy | aktuální teplota v °C, za lomítkem cílová teplota, je-li větší než 0 |
| Podložka | vždy | aktuální teplota v °C, za lomítkem cílová teplota, je-li větší než 0 |
| Stav | vždy | lokalizovaný stav tiskárny, barevně podle stavu (viz [kapitola 8](#8-stavy-tiskárny)) |
| Zkusit znovu | stav připojení je „Chyba připojení“ | tlačítko, které znovu spustí připojení se zadanými údaji (včetně kontroly vstupu, viz FR-2) |
| Kruhový ukazatel | tiskne se | průběh a procenta uprostřed, barva podle stavu |

Teploty se zaokrouhlují na celá čísla. Jednotky zbývajícího času: `h` a `min` (česky), `h` a `m` (anglicky).

## 5. Funkční požadavky

### FR-1 Konfigurace tiskárny

- Aplikace umožní zadat název, IP adresu a přístupový kód jedné tiskárny.
- Tlačítko **Uložit a připojit** nejdříve údaje zkontroluje (FR-2), pak je uloží (FR-3) a až potom zahájí připojení (FR-4). Údaje se tedy uloží i tehdy, když se připojení nezdaří.
- Název tiskárny se při uložení ořízne o mezery. Prázdný název se uloží jako prázdný text.

### FR-2 Validace vstupu

- **IP adresa** musí být platná adresa **IPv4**: čtyři části oddělené tečkou, každá 1 až 3 číslice v rozsahu 0 až 255. Názvy hostitelů nejsou povoleny.
- **Přístupový kód** nesmí být prázdný (po oříznutí mezer). Délka ani formát se nekontrolují.
- Při chybě se pod příslušným polem zobrazí lokalizovaná hláška, formulář nastavení zůstane (nebo se znovu) zobrazí a k připojení nedojde.
- Hláška u pole zmizí, jakmile uživatel začne pole upravovat.
- Validace platí i při automatickém připojení po spuštění. Chybějící nebo neplatné uložené hodnoty tedy otevřou formulář s chybou.

### FR-3 Ukládání údajů

| Údaj | Úložiště | Klíč |
|------|----------|------|
| IP adresa | `shared_preferences` | `bambu_ip` |
| Název tiskárny | `shared_preferences` | `bambu_name` |
| Přístupový kód | `flutter_secure_storage` (Android Keystore) | `bambu_code` |
| Jazyk | `shared_preferences` | `app_language` (`cs` / `en`) |
| Vzhled | `shared_preferences` | `app_theme` (`system` / `light` / `dark`) |

- **Migrace:** kód uložený starší verzí aplikace v `shared_preferences` pod klíčem `bambu_code` se při načtení jednou přenese do bezpečného úložiště a ze `shared_preferences` se smaže.
- Pokud bezpečné úložiště nelze přečíst nebo zapsat, aplikace funguje dál: čtení vrátí prázdný kód (uživatel jej zadá znovu), selhání zápisu připojení neblokuje.

### FR-4 Připojení k tiskárně

- Při spuštění aplikace načte uložené údaje. Je-li uložena IP adresa, formulář se skryje a aplikace se připojí.
- Parametry spojení jsou popsány v [kapitole 6](#6-komunikace-s-tiskárnou).
- Při novém volání připojení se nejdříve ukončí předchozí klient, časovač i příjem zpráv, aby nezůstalo běžet nic ze starého spojení.
- Po úspěšném připojení se formulář nastavení skryje.
- Při neúspěšném **prvním** připojení (po spuštění nebo po stisku **Uložit a připojit**): stav připojení je „Chyba připojení“, zobrazí se formulář nastavení a v dolní části obrazovky hláška `error_connect_failed` (viz [kapitola 9](#9-lokalizace)). Aplikace se v tom případě sama znovu nepokouší, protože nejčastější příčinou jsou chybné údaje; uživatel může stisknout **Zkusit znovu** nebo údaje opravit.

### FR-5 Příjem a zpracování dat

- Aplikace odebírá zprávy tiskárny a z JSON pole `print` zpracovává údaje popsané v [kapitole 7](#7-datový-model).
- Zpracovává se každá zpráva v dávce přijatých zpráv.
- Zprávy, které nejsou JSON, nejsou objekt nebo neobsahují objekt `print`, se ignorují.
- Pole s neočekávaným typem se ignorují, hodnota si ponechá předchozí stav. Jednotlivé pole tedy neshodí zpracování celé zprávy.
- Zpráva může obsahovat jen část údajů. Chybějící pole se doplní z posledního známého stavu.

### FR-6 Zobrazení stavu

Karta (viz [4.3](#43-karta-tiskárny)) se aktualizuje při každé nové zprávě. Při ztrátě spojení **zůstanou po dobu automatických pokusů o připojení (FR-8) zobrazeny poslední známé hodnoty**, mění se pouze indikátor připojení. Když se pokusy vyčerpají, přijatá data se vymažou a karta se vrátí do výchozího stavu (název tiskárny zůstane).

### FR-7 Aktualizace dat

- Aplikace po připojení vyžádá od tiskárny úplný stav (viz [kapitola 6](#6-komunikace-s-tiskárnou)): první žádost přibližně 0,5 s po připojení, další každých **10 s**.
- Žádost se odesílá jen tehdy, když je klient připojen.

### FR-8 Automatické opětovné připojení

- Opakování řídí aplikace sama (automatické opětovné připojení knihovny `mqtt_client` je vypnuté, protože u něj nelze počet pokusů omezit).
- Zahájí se, když se **již navázané** spojení neočekávaně přeruší (vypnutá tiskárna, výpadek Wi-Fi, uspání telefonu).
- Pokusů je **5**, s pauzou před každým z nich **2 s, 4 s, 8 s, 16 s a 30 s** (pauzy dohromady 60 s; protože jeden pokus trvá nejvýše 5 s, vyčerpání všech pokusů trvá nejvýše zhruba 85 s). Mezi pokusy i během nich je stav „Připojování…“.
- Úspěšný pokus: stav „Připojeno“, obnoví se odběr témat a aplikace si vyžádá čerstvá data. Počet pokusů se vynuluje po přijetí první zprávy z tiskárny; samotné navázání spojení ho nenuluje, takže spojení, které se ihned zase přeruší, nemůže opakovat pokusy donekonečna.
- Vyčerpání pokusů: stav „Chyba připojení“, přijatá data se vymažou a na kartě se objeví tlačítko **Zkusit znovu**. Další pokusy aplikace sama už nedělá.
- Při odpojení vyvolaném aplikací (zapomenutí tiskárny, nové připojení) aplikace ruší obslužné funkce klienta, zastaví plánované pokusy a volá `disconnect()`, takže se nic znovu nepřipojuje.

### FR-9 Zapomenutí tiskárny

Po potvrzení dialogem aplikace:

1. odpojí se od tiskárny a vynuluje přijatá data,
2. smaže uloženou IP adresu a název (`shared_preferences`) i přístupový kód (bezpečné úložiště, případně starou kopii v `shared_preferences`),
3. vymaže pole formuláře a chybové hlášky, vynuluje kartu a zobrazí nastavení.

Nastavení jazyka a vzhledu zůstává zachováno.

### FR-10 Jazyk

- Podporované jazyky: **čeština (`cs`)** a **angličtina (`en`)**.
- Výchozí jazyk bez uložené volby je **angličtina**. Aplikace nepřebírá jazyk systému.
- Změna jazyka se projeví okamžitě a ukládá se.

### FR-11 Vzhled

- Volby: **Systém**, **Světlý**, **Tmavý**. Bez uložené volby se aplikace řídí motivem systému.
- Změna se projeví okamžitě a ukládá se.
- Karta tiskárny má v tmavém motivu pevné tmavé pozadí (`#2C2C2C`), ve světlém barvu karty daného motivu.

## 6. Komunikace s tiskárnou

Aplikace používá lokální MQTT rozhraní tiskárny.

| Parametr | Hodnota |
|----------|---------|
| Protokol | MQTT přes TLS |
| Adresa a port | zadaná IP adresa, port **8883** |
| Uživatelské jméno | `bblp` |
| Heslo | přístupový kód tiskárny |
| ID klienta | `printglance_<náhodné hexadecimální číslo>`, nové při každém spuštění aplikace, aby se mohlo připojit více zařízení současně |
| Čisté sezení | ano (`startClean`) |
| Keep-alive | 20 s |
| Časový limit jednoho pokusu o připojení | 5 s |
| Automatické opakování po výpadku | 5 pokusů, pauzy 2, 4, 8, 16, 30 s (viz FR-8) |
| Ověření certifikátu | **neprobíhá** (viz [kapitola 10](#10-nefunkční-požadavky-a-bezpečnost)) |
| Protokolování knihovny | zapnuto pouze v ladicím buildu |

**Témata a zprávy**

| Směr | Téma | Obsah |
|------|------|-------|
| Odběr | `device/+/report` | stavové zprávy tiskárny; sériové číslo se bere z druhé části tématu (`device/<sériové číslo>/report`) |
| Odeslání | `device/<sériové číslo>/request` | `{"pushing": {"sequence_id": "0", "command": "pushall"}}` |

Dokud není sériové číslo známé (před první přijatou zprávou), žádost se odesílá na záložní téma `device/request`. Úroveň kvality služby je `atMostOnce`.

## 7. Datový model

### 7.1 Telemetrie (`TelemetryData`)

| Pole | Zdroj v JSON (`print`) | Typ | Výchozí hodnota | Poznámka |
|------|------------------------|-----|-----------------|----------|
| `nozzleTemp` | `nozzle_temper` | číslo | 0 | teplota trysky, °C |
| `nozzleTargetTemp` | `nozzle_target_temper` | číslo | 0 | cílová teplota trysky |
| `bedTemp` | `bed_temper` | číslo | 0 | teplota podložky, °C |
| `bedTargetTemp` | `bed_target_temper` | číslo | 0 | cílová teplota podložky |
| `remainingMinutes` | `mc_remaining_time` | celé číslo | 0 | chápáno jako minuty; neplatná hodnota se nastaví na 0 |
| `progressValue` | `mc_percent` | 0,0 až 1,0 | 0,0 | procenta / 100; aktualizuje se jen ve zprávách obsahujících `mc_percent` |
| `rawGcodeState` | `gcode_state` | text, velká písmena | `IDLE` | aktualizuje se spolu s `mc_percent`; není-li text, použije se `IDLE` |
| `isPrinting` | odvozeno z `gcode_state` | ano/ne | ne | ano pouze pro `RUNNING` a `PREPARE` |
| `taskName` | `subtask_name` | text | není | aktualizuje se spolu s `mc_percent` |
| `serialNumber` | téma zprávy | text | není | z každé přijaté zprávy |

### 7.2 Stav připojení

Hodnoty: `disconnected` (výchozí), `connecting`, `connected`, `error`.

| Událost | Nový stav |
|---------|-----------|
| zahájení připojení | `connecting` |
| spojení navázáno | `connected` |
| neúspěch připojení | `error` |
| neočekávané přerušení spojení (začíná opakování) | `connecting` |
| další automatický pokus | `connecting` |
| automatické připojení úspěšné | `connected` |
| vyčerpání automatických pokusů | `error` (a vymazání telemetrie) |
| odpojení vyvolané uživatelem (zapomenutí tiskárny) | `disconnected` |

## 8. Stavy tiskárny

Stav se zobrazí jako `state_<hodnota malými písmeny>` z lokalizačního slovníku a obarví se.

| `gcode_state` | Česky | Anglicky | Barva | Je to tisk (`isPrinting`) |
|---------------|-------|----------|-------|---------------------------|
| `RUNNING` | Tiskne | Printing | zelená | ano |
| `PREPARE` | Příprava | Preparing | tyrkysová | ano |
| `PAUSE` | Pozastaveno | Paused | oranžová | ne |
| `FINISH` | Dokončeno | Finished | zelená | ne |
| `FAILED` | Chyba tisku | Failed | červená | ne |
| `IDLE` | Nečinná | Idle | šedá | ne |
| jiný | zobrazí se klíč `state_<hodnota>` | – | šedá | ne |

Řádek **Tiskne se**, řádek **Zbývá** a kruhový ukazatel se zobrazují pouze při `isPrinting`, tedy ve stavech `RUNNING` a `PREPARE`.

## 9. Lokalizace

- Texty jsou ve slovnících `lib/l10n/cs.dart` a `lib/l10n/en.dart` (mapa klíč → text), seznam jazyků v `lib/l10n/languages.dart`.
- Pro jazyk, který slovník nezná, se použije angličtina. Chybějící klíč se zobrazí jako samotný klíč.
- Pro přidání jazyka je potřeba nový slovník, položka v `AppLocalizations.values` a v `supportedLanguages`.

**Texty hlášek**

| Klíč | Česky | Anglicky |
|------|-------|----------|
| `error_ip_invalid` | Zadejte platnou IPv4 adresu, např. 192.168.1.50 | Enter a valid IPv4 address, e.g. 192.168.1.50 |
| `error_code_required` | Zadejte přístupový kód | Enter the access code |
| `error_connect_failed` | K tiskárně se nepodařilo připojit. Zkontrolujte IP adresu a přístupový kód a že jste ve stejné síti jako tiskárna. | Could not connect to the printer. Check the IP address and access code, and that you are on the same network as the printer. |
| `btn_retry` | Zkusit znovu | Try again |
| `disclaimer` | PrintGlance je nezávislá, neoficiální aplikace. Není oficiální aplikací Bambu Lab a není s touto firmou spojena, ani ji firma neschvaluje či nesponzoruje. | PrintGlance is an independent, unofficial app. It is not an official Bambu Lab application and is not affiliated with, endorsed by or sponsored by Bambu Lab. |
| `forget_confirm` | Odstranit z tohoto zařízení uloženou tiskárnu a její přístupový kód? | Remove the saved printer and its access code from this device? |

Slovníky obsahují 37 klíčů, v obou jazycích shodných, a každý se v kódu používá (klíče `state_*` se skládají dynamicky z `gcode_state`).

## 10. Nefunkční požadavky a bezpečnost

- **Ochrana přístupového kódu:** kód se ukládá v bezpečném úložišti platformy, ne v prostém textu. Na obrazovce je skrytý, dokud uživatel neklepne na ikonu oka.
- **Protokolování:** protokolování MQTT knihovny je zapnuto pouze v ladicím (debug) buildu.
- **Ověření certifikátu tiskárny:** tiskárna používá certifikát podepsaný sama sebou, proto aplikace přijímá **jakýkoli certifikát** (`onBadCertificate` vždy vrací `true`). Spojení je šifrované, ale totožnost tiskárny se neověřuje. Pro důvěryhodnou domácí síť je to běžné řešení, v nedůvěryhodné síti hrozí odposlech nebo podvržení tiskárny.
- **Síť:** aplikace komunikuje pouze s adresou zadanou uživatelem. Nepřipojuje se k žádné službě na internetu a nesbírá analytická data.
- **Odezva:** aplikace vyžaduje nová data každých 10 s. Skutečná prodleva zobrazení závisí také na tiskárně a nebyla měřena.
- **Běh na pozadí:** aplikace nespouští službu na pozadí ani upozornění. Chování po přechodu do pozadí řídí Android a nebylo zkoumáno.

## 11. Známá omezení

Seznam vychází z kódu a nejde o vady, které by byly ověřeny na zařízení.

1. **Jedna tiskárna.** Aplikace ukládá a zobrazuje jedinou tiskárnu.
2. **Jen IPv4.** Názvy hostitelů ani IPv6 adresy validace nepropustí.
3. **Neověřený certifikát** (viz [kapitola 10](#10-nefunkční-požadavky-a-bezpečnost)).
4. **Neznámý stav tiskárny.** Pro `gcode_state`, který slovník nezná, se uživateli zobrazí technický klíč místo přeloženého textu.
5. **Data během opakování.** Po dobu automatických pokusů (zhruba minutu) karta ukazuje poslední známé hodnoty a rozlišuje je jen indikátor připojení „Připojování…“.
6. **Prázdný název neruší zobrazený název.** Uložením prázdného názvu se hodnota ve `shared_preferences` vymaže, ale název na kartě zůstane do příštího spuštění. Úplné vymazání provede až **Zapomenout tiskárnu**.
7. **Sériové číslo před první zprávou.** Dokud tiskárna nepošle první zprávu, žádost o data míří na záložní téma `device/request`. U modelů, které posílají data až po žádosti, se tak mohou první údaje objevit později.
8. **Výchozí jazyk.** Bez uložené volby je jazyk angličtina, nikoli jazyk systému.
9. **Název okna aplikace.** Titulek `MaterialApp` je `PrintGlance Android`, název v nadpisu a systému `PrintGlance`.
10. **Automatické testy.** Soubor `test/widget_test.dart` je šablonový test čítače z generátoru Flutteru a s touto aplikací nesouvisí. Aplikace nemá vlastní automatické testy.
11. **Bez upozornění.** Aplikace neupozorní na dokončení ani selhání tisku.
12. **Jedna chybová hláška.** „Chyba připojení“ nerozlišuje příčinu (špatný kód, vypnutá tiskárna, jiná síť).
13. **Připojeno bez dat.** Když se spojení naváže, ale tiskárna nepošle žádnou zprávu, aplikace to nijak nehlásí a karta zůstane prázdná.
14. **Po vyčerpání pokusů ručně.** Po minutě neúspěšných pokusů už se aplikace sama nepřipojuje, dokud uživatel nestiskne **Zkusit znovu** (nebo aplikaci nespustí znovu).

## 12. Stav ověření

- Aplikace verze 1.1.0 byla sestavena a vyzkoušena autorem na tiskárně **Bambu Lab X1E** s telefonem s Androidem. Aplikace se připojila a funguje.
- Pozorování autora: dřívější verze se po zmizení tiskárny (vypnutí, jiná síť) připojovala bez omezení a stav zůstal „Připojování…“. Tuto chybu popisují změny v CHANGELOGu.
- Změny ve verzi 1.2.0 (omezené opakování připojení, tlačítko **Zkusit znovu**, přesun sériového čísla do nastavení) sestavil a vyzkoušel autor na tiskárně **Bambu Lab X1E** s telefonem s Androidem. Jednotlivé scénáře nejsou samostatně popsány.
- Verzi 1.2.1 (upozornění v nastavení) sestavil autor a potvrdil, že APK funguje. Kód vznikl bez možnosti ho přeložit nebo spustit; jednotlivé scénáře nejsou samostatně popsány.
- Jednotlivé funkce (zapomenutí tiskárny, přepínání vzhledu, chování validace, migrace starého kódu) nebyly samostatně a systematicky ověřeny.
- Jiné modely tiskárn nebyly vyzkoušeny.
- Změny od verze 1.0.4 vznikly s pomocí Claude Code bez možnosti kód přeložit nebo spustit. Přehled změn je v [README](../README.md).

## 13. Struktura zdrojového kódu

| Soubor | Obsah |
|--------|-------|
| `lib/main.dart` | spuštění aplikace, motiv a jazyk, obrazovka `HomeScreen` (formulář, ukládání, validace, zapomenutí tiskárny), třída `AppLocalizations` |
| `lib/mqtt_service.dart` | třída `MqttService` (připojení, opakování po výpadku, odběr, žádosti o data, zpracování zpráv), `TelemetryData`, výčet `MqttConnectionStateStatus` |
| `lib/printer_card.dart` | widget `PrinterCard` s kartou tiskárny |
| `lib/l10n/cs.dart`, `lib/l10n/en.dart` | slovníky textů |
| `lib/l10n/languages.dart` | seznam podporovaných jazyků |
| `CHANGELOG.md` | přehled změn po verzích |
| `release-notes/` | texty GitHub release, jeden soubor na verzi (např. `v1.2.1.md`); používají se při `gh release create --notes-file` |
| `android/` | konfigurace Android buildu, manifest, podpis (`key.properties` se do repozitáře nedává) |
