# UI Overflow Prevention Guidelines & Rules

All present and future builds, refactors, and widget additions in this project must strictly comply with these layout and overflow prevention rules:

## 1. Dialogs & Alert Windows (`AlertDialog`, `SimpleDialog`, `Dialog`)
- **Always Wrap Dialog Content in `SingleChildScrollView`**:
  Whenever an `AlertDialog` or `Dialog` contains multiple children, dynamic text, receipts, forms, or `TextField` inputs, the `content` widget must be wrapped in `SingleChildScrollView`:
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
- **Keyboard Compaction**: Software keyboards reduce the available viewport by up to 350px. Any dialog containing a `TextField` will immediately throw a `RenderFlex overflowed by X pixels` error if not wrapped in `SingleChildScrollView`.

## 2. Modal Bottom Sheets (`showModalBottomSheet`, `DraggableScrollableSheet`)
- **Scroll Control**: Always set `isScrollControlled: true` on bottom sheets with multiple elements or form inputs.
- **Scrollable Body**: Wrap the sheet body in `SingleChildScrollView` or `Flexible(child: SingleChildScrollView(...))`.
- **Keyboard Insets**: Account for on-screen keyboards by applying bottom viewInsets padding:
  ```dart
  padding: EdgeInsets.only(
    left: 20,
    right: 20,
    top: 16,
    bottom: MediaQuery.of(context).viewInsets.bottom + 20,
  )
  ```

## 3. Horizontal Rows (`Row`) & Dynamic Text
- **Never Place Unconstrained Dynamic Text in a `Row`**:
  In any `Row` containing labels, formatted amounts, user names, or descriptions, always wrap the text in `Flexible` or `Expanded` with `overflow: TextOverflow.ellipsis`:
  ```dart
  Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Flexible(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      const SizedBox(width: 8),
      Flexible(
        child: Text(
          value,
          textAlign: TextAlign.end,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ],
  )
  ```
- **Avoid Bare `Spacer()` with Wide Headers**: Avoid placing `Spacer()` between a wide title and an action icon without wrapping the title in `Expanded(child: Text(..., overflow: TextOverflow.ellipsis))`.

## 4. Full-Screen Keypads, PIN Dials, & Vertical Layouts
- **Responsive Heights**: Screens featuring dialpads, biometric scanners, or large illustrations (e.g. `AppLockScreen`, `DialpadScreen`, `AddFundsScreen`) must never rely on rigid `Spacer()` inside a raw `Column`.
- **Adaptive Layout Pattern**:
  ```dart
  SafeArea(
    child: LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                children: [
                  // Headers, Badges
                  Expanded(
                    child: DialpadOrContent(),
                  ),
                  // Bottom Actions
                ],
              ),
            ),
          ),
        );
      },
    ),
  )
  ```
  This guarantees the layout stretches and centers beautifully on large screens, while seamlessly scrolling on compact screens (<700px), split screens, and landscape orientation.

## 5. Currency & Balance Numbers
- **Large Value Display**: Wrap large currency displays in `FittedBox`:
  ```dart
  FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text(currency.format(balance)),
  )
  ```
- This ensures high account balances (e.g., ₦10,000,000.00 or GH₵500,000.00) scale down gracefully on 320px–360px width devices without clipping.
