# App versioning

## Pitfall

The DeskUtils target uses a custom `DeskUtils/Info.plist` (`GENERATE_INFOPLIST_FILE = NO`). Build settings such as `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` only reach the app bundle if the plist references them.

A hardcoded `CFBundleShortVersionString` (`1.0`) once caused `install.sh` to install a 1.0 app after the project was bumped to 1.1.

## Rule

- Keep `CFBundleShortVersionString` = `$(MARKETING_VERSION)` and `CFBundleVersion` = `$(CURRENT_PROJECT_VERSION)` in `DeskUtils/Info.plist`.
- Bump versions only in the Xcode build settings (Debug and Release), never in the plist.
- To verify a build: `PlistBuddy -c "Print :CFBundleShortVersionString"` on `.build/install/Release/DeskUtils.app/Contents/Info.plist`.
