<p align="center">
  <img src="docs/images/social-preview.jpg" alt="DroneHub RC Widgets FrSky X20-ზე" width="860">
</p>

<p align="center"><a href="README.md">English</a> · <b>ქართული</b></p>

# DroneHub RC Widgets

ტელემეტრიის ეკრანები **FrSky ETHOS** და **RadioMaster EdgeTX** პულტებისთვის, დრონებზე ExpressLRS-ით და Betaflight-ით.
უფასო და ღია კოდით, ქმნის [DroneHub Georgia](https://dronehub.ge).

**[ჩამოტვირთე ბოლო ვერსია](https://github.com/demna63/dronehub-rc-widgets/releases/latest)** · [რა შეიცვალა](CHANGELOG.md) · [შეგვატყობინე ხარვეზი](https://github.com/demna63/dronehub-rc-widgets/issues/new/choose)

## რას აჩვენებს

**ფრენა**
- **DH Main**: flight mode, ტაიმერი, ბანკის და ბატარეის ძაბვა, LQ, RSSI, მანძილი სახლამდე, სიმაღლე, სიჩქარე, თანამგზავრები.
- **DH Horizon**: ხელოვნური ჰორიზონტი, roll და pitch სკალა, სიჩქარე და სიმაღლე.
- **DH Heading**: კომპასის ზოლი კურსით და სახლის მიმართულებით.
- **DH Timer**: დიდი ტაიმერი, რომელიც ფერს იცვლის, flight mode, ARMED / SAFE.

**ბატარეა და კავშირი**
- **DH Battery**: ბატარეის სკალა, თითო სეგმენტი თითო ბანკაა; ძაბვა, დახარჯული mAh.
- **DH Power**: დენი, ვატები, ბანკის ძაბვის 60-წამიანი გრაფიკი და მინიმუმი.
- **DH Link**: LQ, ორივე RSSI, SNR, TX power, ანტენა და LQ-ის 60-წამიანი გრაფიკი.

**პოზიცია**
- **DH GPS**: რადარი გაფრენილი ტრეკით. კავშირის დაკარგვისას ბოლო კოორდინატები წითლად რჩება.
- **DH Finder**: ისარი და მანძილი ბოლო fix-მდე, გასული დრო, სიგნალის ტენდენცია.

**ფრენის შემდეგ და მაგიდაზე**
- **DH Stats**: მაქსიმალური მანძილი, სიმაღლე, სიჩქარე და დენი, მინიმალური ძაბვა და LQ. arm-ზე თავიდან იწყება.
- **DH Sticks**: ორივე სტიკი mode 1-ში ან 2-ში, მნიშვნელობები µs-ში, არხები 5-დან 8-მდე.

ვიჯეტი ზონის ზომას თვითონ ერგება, სრული ეკრანიდან 3×2 განლაგებამდე. 128×64 პულტებს ვიჯეტები არ აქვს, ამიტომ მათთვის ერთი
სკრიპტია ექვსი გვერდით: MAIN, HORIZON, GPS, LINK, STATS, STICKS.

## ეკრანები

| FrSky X20: link, power, stats, finder, heading, timer | FrSky X20: სტიკები |
|---|---|
| ![ექვსი ვიჯეტი ერთ ეკრანზე](preview/screen_extra.png) | ![სტიკები და AUX არხები](preview/screen_sticks.png) |

| TX16S MK3: GPS სრულ ეკრანზე | კავშირი დაკარგულია |
|---|---|
| ![GPS რადარი გაფრენილი ტრეკით](preview/tx16s_mk3_full_gps.png) | ![ოთხი ვიჯეტი კავშირის დაკარგვის შემდეგ](preview/screen_linklost.png) |

<details>
<summary>TX16S MK1 / MK2 და RadioMaster Pocket</summary>

| TX16S, 2×2 | TX16S, 3×2 |
|---|---|
| ![TX16S, ოთხი ვიჯეტი](preview/tx16s_grid.png) | ![TX16S, ექვსი ვიჯეტი](preview/tx16s_extra.png) |

![RadioMaster Pocket, ყველა გვერდი](preview/bw_all.png)

</details>

<sub>სურათები სიმულატორშია გენერირებული იმავე Lua კოდით. პულტზე შრიფტი ოდნავ განსხვავდება.</sub>

## დაყენება

| პულტი | ფაილი | სად ჩააკოპირო SD ბარათზე |
|---|---|---|
| FrSky X20 / X20S, ETHOS | [`dhtlm.zip`](https://github.com/demna63/dronehub-rc-widgets/releases/latest/download/dhtlm.zip) | `dhtlm` ფოლდერი `scripts/`-ში |
| RadioMaster TX16S MK1 / MK2 (EdgeTX 2.9+), MK3 (EdgeTX 3.0+) | [`dhtlm-edgetx.zip`](https://github.com/demna63/dronehub-rc-widgets/releases/latest/download/dhtlm-edgetx.zip) | `SCRIPTS` და `WIDGETS` ბარათის ძირში |
| RadioMaster Pocket, Zorro, Boxer, TX12 (128×64) | [`dhtlm-bw.zip`](https://github.com/demna63/dronehub-rc-widgets/releases/latest/download/dhtlm-bw.zip) | `SCRIPTS` ბარათის ძირში |

1. მიაერთე პულტი USB-ით (FrSky-ზე **Ethos Suite** რეჟიმი, RadioMaster-ზე **USB Storage**), ჩააკოპირე ფაილები, გააკეთე eject და გადატვირთე პულტი.
2. ჩართე დრონი, შემდეგ **Model → Telemetry → Discover new sensors**.
3. დაამატე ეკრანები:
   - **X20 / TX16S**: გახსენი ეკრანის რედაქტირება, აირჩიე layout და ჩასვი `DH …` ვიჯეტები.
   - **128×64**: **Model → Display → Screen 1 → Script → dhub**. TELE ხსნის სკრიპტს, scroll wheel ცვლის გვერდს,
     ხანგრძლივი ENTER GPS-ზე ან STATS-ზე ანულებს home-ს ან სტატისტიკას.

## პარამეტრები

პარამეტრები Lua ფაილის თავშია. შეცვალე ტექსტურ რედაქტორში და გადატვირთე პულტი.

| პულტი | ფაილი SD ბარათზე |
|---|---|
| X20 / X20S | `scripts/dhtlm/main.lua` |
| TX16S | `SCRIPTS/DHTLM/main.lua` |
| 128×64 | `SCRIPTS/TELEMETRY/dhub.lua` (მხოლოდ * მონიშნული) |

| პარამეტრი | ნაგულისხმევი | აღწერა |
|---|---|---|
| `CELLS` * | `0` | 0 ბანკებს თვითონ ითვლის, ან მიუთითე, მაგ. `6` |
| `CELL_WARN` * / `CELL_CRIT` | `3.50` / `3.30` | გაფრთხილების ზღვრები, V ბანკაზე |
| `LQ_WARN` * / `LQ_CRIT` | `70` / `50` | გაფრთხილების ზღვრები, LQ % |
| `STICK_MODE` * | `2` | `2`: throttle მარცხნივ, `1`: მარჯვნივ |
| `AUX_CHANNELS` | `{ 5, 6, 7, 8 }` | არხები DH Sticks-ში |
| `TIMER_WARN_S` / `TIMER_CRIT_S` | `180` / `240` | DH Timer-ის ფერის ზღვრები, წამი |
| `ATT_IN_RADIANS` | `nil` | `true` ან `false`, თუ ჰორიზონტი არასწორად ბრუნავს |
| `ATT_PITCH_SIGN` * / `ATT_ROLL_SIGN` * | EdgeTX-ზე `-1` / `1` | ჰორიზონტის მიმართულება. ArduPilot-ზე pitch `1` |
| `SENSORS` | ELRS / CRSF სახელები | სენსორის სახელები, თუ შენს პულტზე სხვანაირია |

## თუ რამე არ მუშაობს

- **ყველგან `--` წერია**: დრონი ჩართული უნდა იყოს და სენსორები ნაპოვნი.
- **`NO HOME`**: home პირველივე fix-ზე ფიქსირდება, როცა მინიმუმ 6 თანამგზავრია.
- **ბანკების რაოდენობა არასწორია**: მიუთითე `CELLS`. ავტომატური დათვლა დატენილ ბატარეაზეა გათვლილი.
- **home-ის განულება**: ETHOS-ზე DH GPS → configure → Reset, TX16S-ზე პულტის გადატვირთვა.

## მდგომარეობა

ETHOS ვერსია გატესტილია FrSky X20-ზე (0.6.1). **TX16S** და **128×64** ვერსიები **beta**-ა: 0.6.2 ასწორებს ჩატვირთვას EdgeTX 2.12-ზე
(ნაპოვნია Jumper T15-ზე), მაგრამ 0.6.2-ის საბოლოო ფაილები მხოლოდ EdgeTX-ის Lua ინტერპრეტატორში გაეშვა და არა პულტზე. თუ გაუშვი, [მოგვწერე შედეგი](https://github.com/demna63/dronehub-rc-widgets/issues/new/choose).

- ბოლო კოორდინატები მხოლოდ მეხსიერებაშია. **დაკარგული დრონის ძებნისას პულტი არ გამორთო.**
- DH Finder მანძილს home წერტილიდან ითვლის და არა იქიდან, სადაც დგახარ. ისარი north-up-ია.
- ვიჯეტები მხოლოდ აჩვენებს ტელემეტრიას. ბატარეისა და LQ-ის ხმოვანი განგაშები პულტზე ჩართული დატოვე.

## აწყობა და მონაწილეობა

აწყობის ბრძანებები [ინგლისურ გვერდზეა](README.md#build-and-contribute). იდეები, ტესტები და შესწორებები მიიღება
[Issues](https://github.com/demna63/dronehub-rc-widgets/issues)-სა და Pull request-ებში.

## ლიცენზია

[MIT](LICENSE). დამოუკიდებელი პროექტია და არ არის დაკავშირებული FrSky-სთან, RadioMaster-თან, EdgeTX-თან, ExpressLRS-თან ან Betaflight-თან.
