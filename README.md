# DroneHub RC Widgets

ტელემეტრიის ვიჯეტები RC პულტებისთვის — ExpressLRS (CRSF) + Betaflight. ერთი კოდი, რამდენიმე პულტი.
Telemetry widgets for RC radios with ExpressLRS and Betaflight. One codebase, multiple radios.

| პულტი | firmware | ეკრანი | სტატუსი |
|---|---|---|---|
| FrSky X20 / X20S | ETHOS | 800×480 | ✓ |
| RadioMaster TX16S MK1 / MK2 | EdgeTX 2.9+ | 480×272 | ✓ |
| RadioMaster TX16S MK3 | EdgeTX 3.0+ | 800×480 | ✓ |
| RadioMaster Pocket და სხვა 128×64 (Zorro, Boxer, TX12…) | EdgeTX | 128×64 მონოქრომი | ✓ |
| სხვა მოდელები | — | — | იგეგმება |

**ჩამოტვირთვა / Download:**
- FrSky X20 / X20S (ETHOS): [dhtlm.zip](https://github.com/demna63/dronehub-rc-widgets/raw/main/dhtlm.zip)
- RadioMaster TX16S MK1 / MK2 / MK3 (EdgeTX): [dhtlm-edgetx.zip](https://github.com/demna63/dronehub-rc-widgets/raw/main/dhtlm-edgetx.zip)
- RadioMaster Pocket და სხვა 128×64 (EdgeTX): [dhtlm-bw.zip](https://github.com/demna63/dronehub-rc-widgets/raw/main/dhtlm-bw.zip)

![Main screen](preview/screen_flying.png)

## ვიჯეტები

| Widget | რას აჩვენებს |
|---|---|
| DH Main | flight mode, timer, V/cell, pack V, %, LQ, RSSI, HOME / ALT / SPEED / SATS |
| DH Horizon | ხელოვნური ჰორიზონტი, roll scale, pitch ladder, speed / alt |
| DH GPS | რადარი: compass, ფრენის ტრეკი, course arrow, LAST FIX კავშირის დაკარგვისას |
| DH Battery | ბატარეის gauge (სეგმენტი = ბანკა), V/cell, pack, mAh |
| DH Link | LQ, RSS1 / RSS2 (dBm), SNR, TX power, ანტენა, LQ-ის გრაფიკი 60 წმ |
| DH Power | დენი, ვატები, mAh, V/cell-ის გრაფიკი 60 წმ, min V/cell |
| DH Stats | ფრენის max dist / alt / speed / current, min cell / LQ, ფრენის დრო (reset arm-ზე) |
| DH Finder | დაკარგული დრონი: ისარი ბოლო fix-ისკენ (north-up), მანძილი, LOST FOR, RSSI ტენდენცია |
| DH Heading | კომპასის ზოლი კურსით და სახლის მიმართულებით |
| DH Timer | დიდი ტაიმერი ფერის ზღვრებით, flight mode, ARMED / SAFE |
| DH Sticks | ორივე სტიკი (mode 1 / 2), µs მნიშვნელობები, AUX CH5–CH8 |

ვიჯეტები ზონის ზომას თავად ერგება — სრული ეკრანიდან 3×2 layout-მდე.

![Extra widgets](preview/screen_extra.png)
![Sticks](preview/screen_sticks.png)
![Link lost](preview/screen_linklost.png)

## ინსტალაცია — X20 / X20S (ETHOS)

1. ჩამოტვირთე [dhtlm.zip](https://github.com/demna63/dronehub-rc-widgets/raw/main/dhtlm.zip) და გახსენი.
2. პულტი მიაერთე USB-ით და აირჩიე **Ethos Suite** რეჟიმი.
3. `dhtlm` ფოლდერი ჩააკოპირე SD ბარათის `scripts/` ფოლდერში → `scripts/dhtlm/main.lua`.
4. დისკი eject, პულტი გადატვირთე.
5. დრონი ჩართე → **Model → Telemetry → Discover new sensors**.
6. ეკრანის რედაქტირება → აირჩიე layout → ჩასვი `DH …` ვიჯეტები.

## ინსტალაცია — TX16S (EdgeTX)

![TX16S 2x2](preview/tx16s_grid.png)

1. ჩამოტვირთე [dhtlm-edgetx.zip](https://github.com/demna63/dronehub-rc-widgets/raw/main/dhtlm-edgetx.zip) და გახსენი.
2. პულტი მიაერთე USB-ით → **USB Storage (SD)**.
3. `SCRIPTS` და `WIDGETS` ფოლდერები ჩააკოპირე SD ბარათის ძირში (არსებულ ფოლდერებს შეუერთდება).
4. დისკი eject, პულტი გადატვირთე.
5. დრონი ჩართე → **Model → Telemetry → Discover new**.
6. **TELE / Screens → Setup widgets** → აირჩიე layout → ჩასვი `DH …` ვიჯეტები.

TX16S-ზე იგივე 11 ვიჯეტია, იგივე კოდით (`scripts/dhtlm/main.lua`) — `edgetx/SCRIPTS/DHTLM/edgetx.lua` ETHOS API-ს EdgeTX-ზე თარგმნის. ერთი ZIP ყველა ვერსიისთვისაა — ვიჯეტები ეკრანის და ზონის ზომას თავად ერგება:

| მოდელი | ეკრანი | EdgeTX |
|---|---|---|
| TX16S MK1 / MK2 | 480×272 | 2.9+ რეკომენდებული |
| TX16S MK3 | 800×480 | 3.0+ (MK3-ის მინიმუმი) |

პატარა ზონებში (მაგ. MK2-ის 2×2) ვიჯეტები კომპაქტურ რეჟიმზე გადადის.

| | |
|---|---|
| ![](preview/tx16s_full_main.png) | ![](preview/tx16s_full_gps.png) |
| ![](preview/tx16s_full_horizon.png) | ![](preview/tx16s_full_sticks.png) |

![TX16S extra](preview/tx16s_extra.png)

**TX16S MK3 (800×480):**

![TX16S MK3 2x2](preview/tx16s_mk3_grid.png)
![TX16S MK3 extra](preview/tx16s_mk3_extra.png)

## ინსტალაცია — RadioMaster Pocket (128×64)

მონოქრომ პულტებს ვიჯეტები არ აქვს, ამიტომ აქ ერთი telemetry სკრიპტია 6 გვერდით: MAIN, HORIZON, GPS, LINK, STATS, STICKS.

![Pocket](preview/bw_all.png)

1. ჩამოტვირთე [dhtlm-bw.zip](https://github.com/demna63/dronehub-rc-widgets/raw/main/dhtlm-bw.zip), `SCRIPTS` ფოლდერი ჩააკოპირე SD ბარათის ძირში → `SCRIPTS/TELEMETRY/dhub.lua`.
2. **Model → Display → Screen 1 → Script → dhub**.
3. მთავარ ეკრანზე **TELE** ღილაკი ხსნის; scroll wheel ცვლის გვერდებს.
4. GPS ან STATS გვერდზე ხანგრძლივი **ENTER** — home / stats reset.

### Install (English)

- **ETHOS (X20/X20S):** download [dhtlm.zip](https://github.com/demna63/dronehub-rc-widgets/raw/main/dhtlm.zip), copy the `dhtlm` folder to `scripts/` on the SD card, restart the radio, discover telemetry sensors, then add the `DH …` widgets.
- **EdgeTX 128x64 (Pocket, Zorro, Boxer, TX12):** download [dhtlm-bw.zip](https://github.com/demna63/dronehub-rc-widgets/raw/main/dhtlm-bw.zip), copy `SCRIPTS` to the SD card root, then Model > Display > Screen 1 > Script > `dhub`. Scroll to switch pages.
- **EdgeTX (TX16S):** download [dhtlm-edgetx.zip](https://github.com/demna63/dronehub-rc-widgets/raw/main/dhtlm-edgetx.zip), copy `SCRIPTS` and `WIDGETS` to the SD card root, restart, discover sensors, add the `DH …` widgets. EdgeTX 2.9+ recommended.

## კონფიგურაცია

`scripts/dhtlm/main.lua`-ს თავში:

| პარამეტრი | ნაგულისხმევი | აღწერა |
|---|---|---|
| `SENSORS` | ELRS / CRSF სახელები | სენსორის სახელები, თუ ETHOS სხვანაირად არქმევს |
| `CELLS` | `0` | 0 = auto-detect, ან ხელით (მაგ. `6`) |
| `CELL_WARN` / `CELL_CRIT` | `3.50` / `3.30` | V/cell ფერის ზღვრები |
| `LQ_WARN` / `LQ_CRIT` | `70` / `50` | LQ ფერის ზღვრები |
| `ATT_IN_RADIANS` | `nil` | nil = auto; `true`/`false`, თუ ჰორიზონტი არასწორად ბრუნავს |
| `STICK_MODE` | `2` | `2` = throttle მარცხნივ, `1` = მარჯვნივ |
| `AUX_CHANNELS` | `{ 5, 6, 7, 8 }` | DH Sticks-ში საჩვენებელი არხები |
| `TIMER_WARN_S` / `TIMER_CRIT_S` | `180` / `240` | DH Timer ფერის ზღვრები (წამი) |

- Home reset: DH GPS → configure → Reset (ETHOS). EdgeTX-ზე home ახლდება პულტის გადატვირთვით.
- Stats reset: DH Stats → configure → Reset (ETHOS); ორივე პლატფორმაზე ავტომატურად arm-ზე.
- Arm-ის ამოცნობა: Betaflight CRSF flight mode-ს `*` ერთვის disarmed-ზე.

## შენიშვნები

- ბოლო კოორდინატები მხოლოდ მეხსიერებაშია — პულტის გამორთვისას იკარგება.
- Finder-ის ისარი north-up-ია: პულტმა არ იცის, საით დგახარ.
- `preview/` სურათები გენერირებულია `tools/render_preview.py`-ით (mock ETHOS API, იგივე `main.lua`).

## Preview და build

```sh
pip install lupa cairocffi
python3 tools/render_preview.py scripts/dhtlm/main.lua preview   # ETHOS, Lua 5.4
python3 tools/render_edgetx.py . preview                         # EdgeTX MK1/MK2, Lua 5.2
python3 tools/render_edgetx.py . preview mk3                     # EdgeTX MK3 800x480
python3 tools/render_bw.py . preview                             # EdgeTX 128x64 (Pocket)
./tools/build_dist.sh                                            # dhtlm.zip, dhtlm-edgetx.zip, dhtlm-bw.zip
```

ორივე რენდერერი რეალურ `main.lua`-ს უშვებს mock API-ზე — EdgeTX-ის ვერსია Lua 5.2-ზე, რომ თავსებადობა შემოწმდეს.

## License

[MIT](LICENSE) © 2026 DroneHub Georgia

---

DroneHub Georgia — [dronehub.ge](https://dronehub.ge)
