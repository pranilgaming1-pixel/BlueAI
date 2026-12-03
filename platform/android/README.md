# NOVA Android bridge

These Kotlin and XML sources are copied into the generated Flutter Android
project by the GitHub Actions workflow.

The initial milestone is intentionally read-only:
- The user must manually enable NOVA in Android Accessibility settings.
- The service reads visible, non-password UI labels only when the app explicitly
  requests a screen summary.
- Text from editable fields and password fields is excluded.
- No screen data is sent to a server or AI provider by this foundation.
- No taps, typing, payments, message sending, deletion, or settings changes are
  implemented in this milestone.

The next milestone adds the blue NOVA assistant surface and explicit,
user-confirmed actions.
