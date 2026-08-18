# REST iOS

This directory contains the native SwiftUI implementation of the REST rest countdown.

- Deployment target: iOS 26+
- Background countdown: AlarmKit
- Lock Screen and Dynamic Island: WidgetKit + ActivityKit
- Persistence: local UserDefaults
- No web/API/account synchronization in the first version

Before signing a production build, register these identifiers with the Apple
Developer account:

- App Group: `group.com.raquelyang.restcountdown`
- App: `com.raquelyang.restcountdown`
- Widget: `com.raquelyang.restcountdown.widget`

Open RestCountdown.xcodeproj with Xcode 26 or later. The command-line-tools-only
environment used to generate this project cannot run xcodebuild or install to a
physical iPhone; device verification must be completed in Xcode with an Apple
development team selected for code signing.
