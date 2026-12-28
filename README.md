# Bateriku Customer App · Flutter foundation

The project provides the accepted Bateriku design token, theme, asset and reusable component foundations (UI-01–09), typed navigation contracts (UI-10), and shared data state contracts (UI-11). Navigation and state acceptance is fixture-based. ONB-01 introduces the customer-facing splash, walkthrough and Welcome screens. ONB-02 implements sign-up and sign-in phone entry. ONB-03 implements OTP entry and confirmed-customer handoffs. ONB-04 extends provider-controlled fixture recovery, attempt-limit handling and corrected-number routing. ONB-05 adds the verified new-customer profile form, retained-draft recovery and confirmed-account routing in the independent Onboarding Preview. ONB-06 adds fixture-backed protected-action resumption. ONB-07 adds feature-owned policy review and browser-return fixtures. ONB-08 adds contextual permission and manual-location recovery fixtures. ONB-09 adds session isolation and accessibility QA with restricted fixture funnel events. Live services, approved policy content/URLs and pilot integration remain open. The `lib/main.dart` entry point is the existing starter app.

## Run locally

Install Flutter, then run `flutter pub get` and `flutter run`. The default entry point opens the starter app.

## Preview entry points

- `flutter run -t lib/customer_journey_preview_main.dart`
- `flutter run -t lib/main.dart`
- `flutter run -t lib/navigation_preview_main.dart`
- `flutter run -t lib/onboarding_preview_main.dart`
- `flutter run -t lib/screen_state_preview_main.dart`
- `flutter run -t lib/widget_gallery_main.dart`
