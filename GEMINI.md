# Workspace Instructions & Rules: Simsdey

## Core Project Guidelines

### 1. UI Layout & Overflow Prevention (STRICT REQUIREMENT)
Every UI screen, dialog, and modal sheet must be immune to `RenderFlex` overflow errors across all screen sizes (down to 320px width), landscape orientations, font scaling, and software keyboard openings:

1. **Dialogs (`AlertDialog`, `Dialog`)**:
   - Wrap `content` in `SingleChildScrollView`:
     ```dart
     AlertDialog(
       title: Text(...),
       content: SingleChildScrollView(
         child: Column(
           mainAxisSize: MainAxisSize.min,
           children: [...],
         ),
       ),
       actions: [...],
     );
     ```
   - Never place unscrollable form inputs or multi-row receipts in dialogs.

2. **Modal Bottom Sheets (`showModalBottomSheet`)**:
   - Set `isScrollControlled: true`.
   - Wrap the sheet body in `SingleChildScrollView` or `Flexible(child: SingleChildScrollView(...))`.
   - Account for software keyboards using `MediaQuery.of(context).viewInsets.bottom`.

3. **Horizontal Rows (`Row`)**:
   - Never place unconstrained variable text in a `Row`.
   - Always wrap dynamic text in `Flexible` or `Expanded` with `overflow: TextOverflow.ellipsis`.

4. **Dialpads, Keypads & Vertical Full-Screen Views**:
   - Use `LayoutBuilder` + `SingleChildScrollView(physics: const ClampingScrollPhysics())` + `ConstrainedBox(minHeight: constraints.maxHeight)` + `IntrinsicHeight` to support both expanding on tall screens and scrolling on short screens.

5. **Currency & Balances**:
   - Display large balances using `FittedBox(fit: BoxFit.scaleDown, child: Text(...))`.

### 2. Live API Providers & Keys Persistence
- Carrier APIs (Telnyx, SMSPool, 5SIM, Paystack) are loaded from Firestore via `FirestoreService`.
- Local SharedPreferences cache must never wipe out active in-code credentials on empty responses.
