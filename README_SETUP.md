# PetPal – Automatic Firestore Setup

This package contains the updated `lib/` source folder, the original `pubspec.yaml`, and Firestore security rules for the Firebase project configured in `lib/firebase_options.dart` (`petpal-220c9`).

## What is automated

1. When a person registers or signs in, the app creates or updates `users/{uid}` with their profile and timestamps.
2. When the admin signs in, the app checks the `articles` collection and adds only missing default articles. Existing articles are preserved; the seeder no longer deletes existing documents just because there are fewer than nine.
3. The app already creates the following collections when the corresponding feature saves its first record: `pets`, `reminders`, `vaccinations`, `medications`, `vet_visits`, `surgeries`, and `allergies`.
4. Nearby veterinarian results are fetched from OpenStreetMap/Overpass by `VetsVM`; they are not currently stored in Firestore.
5. The health-record auth listener was adjusted so it remains active after logout and can load records again after the next login.

## Important Firestore behavior

Cloud Firestore does not store empty collections. A collection appears in the Firebase console only after the app writes its first document to it. Do not create fake placeholder records just to make collection names visible.

## Apply the files

1. Back up your current project first.
2. Extract this ZIP.
3. Replace your project's `lib/` folder with the `lib/` folder in this package.
4. Keep your existing `pubspec.yaml`; it already contains `firebase_core`, `firebase_auth`, and `cloud_firestore`. The copy included here is the uploaded original and has not been changed.
5. Copy `firestore.rules` to the root of your project (the same level as `pubspec.yaml`).
6. Open Firebase Console → Firestore Database → Rules. Review the included rules, paste them into the Rules editor, and click **Publish**.
7. In a terminal at the project root, run:

   ```bash
   flutter clean
   flutter pub get
   flutter run
   ```

## First run

- Register a normal user in PetPal. The app should create `users/{uid}` automatically.
- Add a pet, reminder, vaccination, medication, vet visit, surgery, or allergy from the relevant screen. The matching collection and document will be created automatically.
- To seed the nine built-in articles, sign in through the admin login with an account whose email is exactly `admin123@gmail.com` or `admin@petpal.com`. That is the same admin allow-list currently present in `AdminVM` and in the included Firestore rules.
- The admin account must already exist in Firebase Authentication. Do not put an admin password or service-account key in the app source code.

## Security notes

- The included rules let each signed-in user read/write only records whose `userId` equals their Firebase Auth UID.
- Article reads are public; article writes are limited to the two admin emails listed above.
- If your real admin email is different, update the allow-list in both `lib/viewmodels/admin_vm.dart` and `firestore.rules` before using the app.
- These rules are based on the collection names and `userId` fields used by the supplied Flutter source. Review them before publishing if you have made other backend changes.

## Validation limitation

The source changes were reviewed against the uploaded Dart files. Flutter/Dart SDK is not installed in this execution environment, so `flutter analyze` and an Android build could not be run here. Run the commands above on your development computer and share any compiler or Firebase error output if it appears.
