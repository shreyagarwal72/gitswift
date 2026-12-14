# GitSwift Engineering Rules (Verify Before Edit)

1. **Verify Existing Methods & Widgets First**:
   - Before adding a method to `lib/services/github_service.dart`, `grep` for it first to avoid duplicate definitions.
   - Before using `Gs*` UI widgets, verify their exact names and parameters in `lib/ui/components.dart` and `lib/ui/controls.dart` (e.g., `GsInput`, `GsToggle`, `GsButton`, `showGsToast`).

2. **Wire Every New Screen**:
   - Never leave a new screen in `lib/screens/` unreferenced. Wire it into its parent screen, `link_router.dart`, or `WIRING.md` in the same commit.

3. **No `material.dart` in `lib/ui/`**:
   - `scripts/check_material.sh` blocks new `package:flutter/material.dart` imports. Always use `package:flutter/widgets.dart` and `Gs` tokens.

- Never leave partial work: always wire every new screen, parameter, and service method end-to-end (UI trigger + caller + backend) in the same change.
