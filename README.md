# DroneHub RC Widgets

ტელემეტრიის ვიჯეტები RC პულტებისთვის: **ExpressLRS (CRSF) + Betaflight**. უფასო, ღია კოდით.
ბატარეა, LQ / RSSI, GPS რადარი, ჰორიზონტი, სტიკები და ბოლო კოორდინატები კავშირის დაკარგვისას.

*Free telemetry widgets for RC radios with ExpressLRS and Betaflight. [English instructions ↓](#english)*

![DroneHub RC Widgets, FrSky X20](preview/screen_flying.png)

## ჩამოტვირთვა

| პულტი | ეკრანი | firmware | ფაილი | სტატუსი |
|---|---|---|---|---|
| FrSky X20 / X20S | 800×480 | ETHOS | [**dhtlm.zip**](https://github.com/demna63/dronehub-rc-widgets/raw/main/dhtlm.zip) · [ინსტალაცია](#ethos) | ✓ გატესტილია |
| RadioMaster TX16S MK1 / MK2 | 480×272 | EdgeTX 2.9+ | [**dhtlm-edgetx.zip**](https://github.com/demna63/dronehub-rc-widgets/raw/main/dhtlm-edgetx.zip) · [ინსტალაცია](#tx16s) | **beta** |
| RadioMaster TX16S MK3 | 800×480 | EdgeTX 3.0+ | [**dhtlm-edgetx.zip**](https://github.com/demna63/dronehub-rc-widgets/raw/main/dhtlm-edgetx.zip) · [ინსტალაცია](#tx16s) | **beta** |
| RadioMaster Pocket, Zorro, Boxer, TX12 | 128×64 | EdgeTX | [**dhtlm-bw.zip**](https://github.com/demna63/dronehub-rc-widgets/raw/main/dhtlm-bw.zip) · [ინსტალაცია](#pocket) | **beta** |

**✓** რეალურ პულტზე შემოწმებულია (v0.6.1). **beta:** სიმულატორში მუშაობს, რეალურ პულტზე ტესტი ჯერ არ დადასტურებულა. თუ გაუშვი, [მოგვწერე შედეგი](https://github.com/demna63/dronehub-rc-widgets/issues).

ამ გვერდის ეკრანები სიმულატორშია გენერირებული იმავე კოდით. პულტზე შრიფტი ოდნავ განსხვავდება.

<a id="ethos"></a>
## ინსტალაცია: FrSky X20 / X20S

1. ჩამოტვირთე [dhtlm.zip](https://github.com/demna63/dronehub-rc-widgets/raw/main/dhtlm.zip) და გახსენი.
2. პულტი მიაერთე USB-ით და აირჩიე **Ethos Suite** რეჟიმი.
3. `dhtlm` ფოლდერი ჩააკოპირე SD ბარათის `scripts/` ფოლდერში. უნდა გამოვიდეს `scripts/dhtlm/main.lua`.
4. დისკი eject, პულტი გადატვირთე.
5. ჩართე დრონი → **Model → Telemetry → Discover new sensors**.
6. ეკრანის რედაქტირება → აირჩიე layout → ჩასვი `DH …` ვიჯეტები.

<a id="tx16s"></a>
## ინსტალაცია: RadioMaster TX16S (beta)

1. ჩამოტვირთე [dhtlm-edgetx.zip](https://github.com/demna63/dronehub-rc-widgets/raw/main/dhtlm-edgetx.zip) და გახსენი. ერთი ZIP სამივე ვერსიისთვისაა.
2. პულტი მიაერთე USB-ით → **USB Storage (SD)**.
3. `SCRIPTS` და `WIDGETS` ჩააკოპირე SD ბარათის ძირში. არსებულ ფოლდერებს შეუერთდება.
4. დისკი eject, პულტი გადატვირთე.
5. ჩართე დრონი → **Model → Telemetry → Discover new**.
6. **TELE / Screens → Setup widgets** → აირჩიე layout → ჩასვი `DH …` ვიჯეტები.

| TX16S MK1 / MK2 | TX16S MK3 |
|---|---|
| ![TX16S MK2, 2x2](preview/tx16s_grid.png) | ![TX16S MK3, 2x2](preview/tx16s_mk3_grid.png) |
| ![TX16S MK2, 3x2](preview/tx16s_extra.png) | ![TX16S MK3, 3x2](preview/tx16s_mk3_extra.png) |

<a id="pocket"></a>
## ინსტალაცია: RadioMaster Pocket და სხვა 128×64 (beta)

მონოქრომ პულტებს ვიჯეტები არ აქვს, ამიტომ აქ ერთი telemetry სკრიპტია 6 გვერდით: MAIN, HORIZON, GPS, LINK, STATS, STICKS.

1. ჩამოტვირთე [dhtlm-bw.zip](https://github.com/demna63/dronehub-rc-widgets/raw/main/dhtlm-bw.zip) და გახსენი.
2. `SCRIPTS` ჩააკოპირე SD ბარათის ძირში. უნდა გამოვიდეს `SCRIPTS/TELEMETRY/dhub.lua`.
3. ჩართე დრონი → **Model → Telemetry → Discover new**.
4. **Model → Display → Screen 1 → Script → dhub**.
5. მთავარ ეკრანზე **TELE** ხსნის სკრიპტს, scroll wheel ცვლის გვერდებს.
6. GPS ან STATS გვერდზე ხანგრძლივი **ENTER** ანულებს home-ს ან სტატისტიკას.

![Pocket, 128x64](preview/bw_all.png)

## ვიჯეტები

| ვიჯეტი | რას აჩვენებს |
|---|---|
| DH Main | flight mode, timer, V/cell, pack V, %, LQ, RSSI, home / alt / speed / sats |
| DH Horizon | ხელოვნური ჰორიზონტი, roll scale, pitch ladder, speed / alt |
| DH GPS | რადარი: ფრენის ტრეკი, კურსი, მანძილი; კავშირის დაკარგვისას LAST FIX |
| DH Battery | ბატარეის gauge (სეგმენტი = ბანკა), V/cell, pack, mAh |
| DH Link | LQ, RSSI 1 / 2, SNR, TX power, ანტენა, LQ-ის გრაფიკი 60 წმ |
| DH Power | დენი, ვატები, mAh, V/cell-ის გრაფიკი 60 წმ, min V/cell |
| DH Stats | ფრენის max მანძილი / სიმაღლე / სიჩქარე / დენი, min cell / LQ, ფრენის დრო |
| DH Finder | დაკარგული დრონი: ისარი ბოლო fix-ისკენ, მანძილი, გასული დრო, RSSI ტენდენცია |
| DH Heading | კომპასის ზოლი კურსით და სახლის მიმართულებით |
| DH Timer | დიდი ტაიმერი ფერის ზღვრებით, flight mode, ARMED / SAFE |
| DH Sticks | ორივე სტიკი (mode 1 / 2), µs მნიშვნელობები, AUX CH5–CH8 |

ვიჯეტი ზონის ზომას თავად ერგება, სრული ეკრანიდან 3×2 layout-მდე.

| | |
|---|---|
| ![Link, Power, Stats, Finder, Heading, Timer](preview/screen_extra.png) | ![Link lost](preview/screen_linklost.png) |
| ![Sticks](preview/screen_sticks.png) | ![GPS](preview/tx16s_mk3_full_gps.png) |

## პარამეტრები

პარამეტრები Lua ფაილის თავშია. შეცვალე ტექსტურ რედაქტორში და პულტი გადატვირთე.

| პულტი | ფაილი SD ბარათზე |
|---|---|
| X20 / X20S | `scripts/dhtlm/main.lua` |
| TX16S | `SCRIPTS/DHTLM/main.lua` |
| Pocket და სხვა 128×64 | `SCRIPTS/TELEMETRY/dhub.lua` (მხოლოდ * მონიშნული) |

| პარამეტრი | ნაგულისხმევი | აღწერა |
|---|---|---|
| `CELLS` * | `0` | 0 = auto-detect, ან ხელით (მაგ. `6`) |
| `CELL_WARN` * / `CELL_CRIT` | `3.50` / `3.30` | V/cell გაფრთხილების ზღვრები |
| `LQ_WARN` * / `LQ_CRIT` | `70` / `50` | LQ გაფრთხილების ზღვრები |
| `STICK_MODE` * | `2` | `2` = throttle მარცხნივ, `1` = მარჯვნივ |
| `AUX_CHANNELS` | `{ 5, 6, 7, 8 }` | DH Sticks-ში საჩვენებელი არხები |
| `TIMER_WARN_S` / `TIMER_CRIT_S` | `180` / `240` | DH Timer-ის ფერის ზღვრები (წამი) |
| `ATT_IN_RADIANS` | `nil` | nil = auto; `true` / `false`, თუ ჰორიზონტი არასწორად ბრუნავს |
| `SENSORS` | ELRS / CRSF სახელები | სენსორის სახელები, თუ პულტი სხვანაირად არქმევს |

## თუ რამე არ მუშაობს

- **ყველგან `--` წერია:** დრონი ჩართული უნდა იყოს და სენსორები ნაპოვნი (Discover new sensors).
- **`NO HOME`:** home ფიქსირდება პირველივე fix-ზე, როცა მინიმუმ 6 თანამგზავრია.
- **ბანკების რაოდენობა არასწორია:** დააყენე `CELLS` ხელით. auto-detect სავსე ბატარეაზეა გათვლილი.
- **Home-ის განულება:** ETHOS-ზე DH GPS → configure → Reset; TX16S-ზე პულტის გადატვირთვა.
- **სტატისტიკის განულება:** ავტომატურად arm-ზე; ETHOS-ზე ასევე DH Stats → configure → Reset.

სხვა პრობლემა ან იდეა [Issues](https://github.com/demna63/dronehub-rc-widgets/issues)-ში დაწერე. მიუთითე პულტი, firmware-ის ვერსია და დაურთე ეკრანის ფოტო.

## გაითვალისწინე

- ბოლო კოორდინატები მხოლოდ მეხსიერებაშია და პულტის გამორთვისას იკარგება. დაკარგული დრონის ძებნისას პულტი არ გამორთო.
- DH Finder-ის მანძილი და ისარი **აფრენის წერტილიდან** (home) ითვლება და არა იქიდან, სადაც შენ დგახარ. ისარი north-up-ია.
- ვიჯეტები მხოლოდ აჩვენებს ტელემეტრიას. პულტის საკუთარი ხმოვანი განგაშები (ბატარეა, LQ) ჩართული დატოვე.

<a id="english"></a>
## English

| Radio | File | Copy to the SD card |
|---|---|---|
| FrSky X20 / X20S (ETHOS), tested | [dhtlm.zip](https://github.com/demna63/dronehub-rc-widgets/raw/main/dhtlm.zip) | `dhtlm` folder into `scripts/` |
| RadioMaster TX16S MK1 / MK2 (EdgeTX 2.9+), MK3 (EdgeTX 3.0+), **beta** | [dhtlm-edgetx.zip](https://github.com/demna63/dronehub-rc-widgets/raw/main/dhtlm-edgetx.zip) | `SCRIPTS` and `WIDGETS` to the card root |
| Pocket, Zorro, Boxer, TX12 (EdgeTX 128×64), **beta** | [dhtlm-bw.zip](https://github.com/demna63/dronehub-rc-widgets/raw/main/dhtlm-bw.zip) | `SCRIPTS` to the card root |

1. Copy the files, eject the card and restart the radio.
2. Power the drone and run **Model → Telemetry → Discover new sensors**.
3. Colour radios: add the `DH …` widgets to a screen. 128×64 radios: **Model → Display → Screen 1 → Script → dhub**, then press TELE; the scroll wheel switches pages.

Beta means it runs in the simulator but is not yet confirmed on a real radio; please [report how it goes](https://github.com/demna63/dronehub-rc-widgets/issues). Screenshots are rendered in a simulator from the same Lua code. DH Finder measures from the home point, not from where you stand, and the last fix is lost when the radio is switched off.

## დეველოპერებისთვის

ფერადი პულტების ვიჯეტების კოდი ერთია: `scripts/dhtlm/main.lua`. EdgeTX-ზე მას `edgetx/SCRIPTS/DHTLM/edgetx.lua` უშვებს, რომელიც ETHOS API-ს EdgeTX-ზე თარგმნის. 128×64-ის სკრიპტი ცალკეა: `edgetx-bw/SCRIPTS/TELEMETRY/dhub.lua`.

```sh
pip install lupa cairocffi pillow
python3 tools/render_preview.py scripts/dhtlm/main.lua preview   # ETHOS, Lua 5.4
python3 tools/render_edgetx.py . preview                         # TX16S MK1/MK2, Lua 5.2
python3 tools/render_edgetx.py . preview mk3                     # TX16S MK3
python3 tools/render_bw.py . preview                             # 128x64
./tools/build_dist.sh                                            # სამივე ZIP
```

Lua-ს ცვლილების შემდეგ ZIP-ებიც ააწყვე და commit-ში ჩასვი: ჩამოტვირთვის ლინკები `main`-ზე მდებარე ფაილებს იყენებს.

## ლიცენზია

[MIT](LICENSE) © 2026 [DroneHub Georgia](https://dronehub.ge)
