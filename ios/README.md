# Grader for iPhone

Photograph an answer key, photograph a paper, go through the suggested marks. Native SwiftUI, iOS 17 and later.

- `Core/`: everything that isn't a screen, StoreKit or the camera. Builds and is tested on Linux too.
- `App/`: the screens, StoreKit (`Store.swift`) and on-device text recognition (`PageReader.swift`).
- `AppTests/`, `UITests/`: purchases, page reading, and the whole flow in the Simulator with screenshots.
- `AppStore/`: the listing and the App Privacy answers.
- `../shared/`: the plan and the test cases that the app, the website and the server all use.

## Build and test

```sh
swift test --package-path ios/Core          # macOS or Linux, Swift 6
brew install xcodegen                       # needs Xcode 26
cd ios && xcodegen generate && open Grader.xcodeproj
```

Product > Test runs the rest. Purchases in the Simulator use `AppTests/Grader.storekit`; those tests need a simulator
running iOS 26.2 or earlier, because StoreKit's test store fails from the command line on 26.4 and 26.5.

A build from Xcode can't check papers against the real server, which accepts only copies signed by the App Store or
TestFlight. Use TestFlight for that, or add `GRADER_DEMO_CHECKS_USED=0` to the scheme's environment for a stand-in server.

CI runs the Core tests on every push (`ci.yml`), and the Simulator tests when the app changes (`ios.yml`), which also
keeps the App Store screenshots as an artifact.

## How it works

Photos are turned into text on the iPhone and never sent. The teacher looks over the text, then the app sends it with the
key to `POST /api/app/check`, after asking permission once (`ConsentView`). Keys, papers and grading options are saved only
on the iPhone.

There is no account. Each request carries two records signed by Apple: one for the download, one for the subscription. The
server verifies both, so the phone is never trusted about what it may do.

Left out of this version: class rosters and analytics, practice problems, topic breakdowns, and key templates. Those are on
the website.

## Before you launch

Do the website's steps in [the main README](../README.md) first. Then:

1. Put your site's address in `Config/Site.xcconfig`. A Release build refuses the placeholder.
2. Register the bundle ID `com.chrsle.grader` and create the app in App Store Connect.
3. Create a subscription group "Grader Plus" with one monthly subscription, product ID `com.chrsle.grader.plus.monthly`.
   The listing is written for any price; $4.99 was used in testing. Leave Billing Grace Period off: the server stops at the
   paid-until date.
4. Put the app's Apple ID (App Information) in the server's `APP_STORE_APP_ID`.
5. Fill in the listing from `AppStore/`, with the screenshots from the latest "iPhone app" run. You also need a support URL.
6. Create an App Store Connect API key with Admin access, and add the repository secrets `ASC_KEY_ID`, `ASC_ISSUER_ID` and
   `ASC_KEY`. Then run the "Release iPhone app" workflow.
7. Try one check and one purchase in TestFlight on a real iPhone, with real handwriting, before you submit.
