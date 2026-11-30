# DirhamWise (Flutter / iOS)

A Flutter port of the JavaFX `FinanceManager` desktop app. It keeps the same
SQLite schema, money rules, categories, and reports, adapted to an iOS tab bar.

## Features

- Overview: month navigation, balance/income/expenses/daily-average cards, cash-flow chart, recent activity.
- Transactions: add/edit/delete, search, type and period filters, sorting, optimistic-locking checks.
- Calendar: 6-week month grid with per-day expense totals and selected-day details.
- Reports: presets/custom ranges, daily chart, category pie chart, CSV export via the iOS share sheet.
- Balance: editable opening balance, confirmed "Reset to 0" (deletes all transactions), quick actions, monthly metrics, recent activity.

All amounts are stored as integer cents (`DH`), dates as `yyyy-MM-dd`, and the
wallet balance is `opening balance + income - expenses`.

## Database

On iOS the database lives in the app's Application Support directory as
`finance.db`. On first launch it creates the exact Java app schema
(`transactions`, `settings`, both indexes, `version` column) with no
transactions and a zero opening balance. Mutations and app lifecycle changes
write a private JSON snapshot to `dirhamwise_backup.json` in the same
directory. Backups are never imported automatically, and
`assets/seed_transactions.json` is no longer bundled with the app.

## Development

```bash
flutter pub get
flutter analyze
flutter test
```

## Building for iPhone with SideStore

The Xcode project is configured with:

- Bundle ID: `com.oussama.dirhamwise`
- Display name: `DirhamWise`
- Minimum iOS: 15.0
- No special entitlements or capabilities

On the cloud Mac (Xcode + Flutter installed):

```bash
flutter clean
flutter pub get
flutter build ios --release --no-codesign
mkdir -p build/unsigned/Payload
cp -R build/ios/iphoneos/Runner.app build/unsigned/Payload/
cd build/unsigned && zip -qr ../DirhamWise.ipa Payload
```

Transfer `build/DirhamWise.ipa` to the iPhone (AirDrop, iCloud Drive, or a
hosted link), open it with SideStore, and let SideStore sign and install it with
your Apple ID certificate. Rebuild with a higher `version:` in `pubspec.yaml`
before reinstalling updates so iOS replaces the same bundle ID.

# dirhamwiseappiso
