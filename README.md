# OpenTransit SG

Bus arrivals, routes and trips in Singapore, without Google services, ads or tracking.

OpenTransit SG is an independent app. LTA does not make or endorse it.

## Install

Download the APK from the [newest release](https://github.com/yyan115/OpenTransit-SG/releases) and open it. Most phones need the file that ends in `arm64-v8a`. The app needs Android 10 or later. It works on GrapheneOS.

To receive updates, add `https://github.com/yyan115/OpenTransit-SG` to [Obtainium](https://obtainium.imranr.dev/).

Releases are signed with one certificate. Compare its fingerprint before you install, for example with [AppVerifier](https://github.com/soupslurpr/AppVerifier).

```text
SHA-256  F8:9B:AB:D9:B4:B0:DD:5D:19:45:03:96:79:C4:BB:C8:72:ED:D8:BB:B7:E2:78:40:1C:3F:79:F1:A0:5A:C2:0E
```

Each release has a `SHA256SUMS` file, a list of components and a build provenance attestation.

```sh
gh attestation verify opentransit-sg-<version>-arm64-v8a.apk --repo yyan115/OpenTransit-SG
```

## Features

* Favourite and nearby stops with live arrival times. Favourites can lead in the morning or in the evening.
* The next three buses of each service with crowding, single or double deck and wheelchair access.
* First and last bus, frequency and the stops of each route.
* An offline 3D map with stops, routes and the buses coming to a stop. The camera can follow a bus.
* Trips that are direct or have one change, with an alert before your stop.
* Alerts when a bus is near, when it is time to leave and before the last bus.
* Train disruptions and flood alerts from LTA.
* A home screen widget, launcher shortcuts, and backup and restore of favourites.

## Limits

* Bus positions come from LTA every 20 seconds. The movement between updates is estimated.
* LTA gives buses no number, so the app can mistake one bus for another when two are close.
* Trip times are estimates from the first bus timetable.
* The lines on the map come from OpenStreetMap and can differ from the newest routes.

## Privacy

* The app has no ads, analytics, crash reporting, account or server of its own.
* It uses no Google services.
* It connects only to LTA DataMall to ask for stops, routes, arrivals and notices. LTA can see your address on the network and the stops you ask about.
* The map is inside the app, so no map server learns where you look.
* Your location is used only on the phone, for nearby stops and alerts.
* Android backup and device transfer leave the data of the app out.
* The error log stays on the phone and names failures without stops or places.

## Data sources

* Contains information from LTA DataMall datasets accessed on the day shown in the app, which is made available under the terms of the [Singapore Open Data Licence version 1.0](https://data.gov.sg/open-data-licence).
* Stops, routes, places and map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), under the Open Database Licence.
* Map tiles by [Protomaps](https://protomaps.com). Map fonts are Noto Sans under the SIL Open Font License.

## Security

Report a security problem privately with **Report a vulnerability** on the Security tab.

## Build

You need Flutter 3.50.4, JDK 21 or later and the Android SDK.

```sh
flutter pub get
flutter build apk --release --dart-define=DEMO=true
```

This builds an app with real stops and routes and made up arrival times.

Every check runs with one command.

```sh
dart run tool/check.dart
```

## Contributing

Bug reports and ideas are welcome as issues. Code contributions are not accepted.

## License

[GPL-3.0](LICENSE)
