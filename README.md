# DroneHub ETHOS Widgets

ტელემეტრიის ვიჯეტები FrSky ETHOS-ისთვის (X20 / X20S, 800×480) — ExpressLRS (CRSF) + Betaflight.
Telemetry widgets for FrSky ETHOS radios (X20 / X20S) with ExpressLRS and Betaflight.

**ჩამოტვირთვა / Download:** [dhtlm.zip](https://github.com/demna63/dronehub-ethos-widgets/releases/latest/download/dhtlm.zip)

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

## ინსტალაცია

1. ჩამოტვირთე [dhtlm.zip](https://github.com/demna63/dronehub-ethos-widgets/releases/latest/download/dhtlm.zip) და გახსენი.
2. პულტი მიაერთე USB-ით და აირჩიე **Ethos Suite** რეჟიმი.
3. `dhtlm` ფოლდერი ჩააკოპირე SD ბარათის `scripts/` ფოლდერში → `scripts/dhtlm/main.lua`.
4. დისკი eject, პულტი გადატვირთე.
5. დრონი ჩართე → **Model → Telemetry → Discover new sensors**.
6. ეკრანის რედაქტირება → აირჩიე layout → ჩასვი `DH …` ვიჯეტები.

### Install (English)

Download [dhtlm.zip](https://github.com/demna63/dronehub-ethos-widgets/releases/latest/download/dhtlm.zip), copy the `dhtlm` folder to `scripts/` on the radio SD card, restart the radio, discover telemetry sensors, then add the `DH …` widgets to any screen layout.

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

- Home reset: DH GPS → configure → Reset.
- Stats reset: DH Stats → configure → Reset (ავტომატურად arm-ზეც).
- Arm-ის ამოცნობა: Betaflight CRSF flight mode-ს `*` ერთვის disarmed-ზე.

## შენიშვნები

- ბოლო კოორდინატები მხოლოდ მეხსიერებაშია — პულტის გამორთვისას იკარგება.
- Finder-ის ისარი north-up-ია: პულტმა არ იცის, საით დგახარ.
- `preview/` სურათები გენერირებულია `tools/render_preview.py`-ით (mock ETHOS API, იგივე `main.lua`).

## Preview-ს გენერაცია

```sh
pip install lupa cairocffi
python3 tools/render_preview.py scripts/dhtlm/main.lua preview
```

## License

[MIT](LICENSE) © 2026 DroneHub Georgia

---

DroneHub Georgia — [dronehub.ge](https://dronehub.ge)
