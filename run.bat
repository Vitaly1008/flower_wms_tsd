@echo off
flutter clean && flutter pub get --offline && flutter build apk --release && flutter install
pause