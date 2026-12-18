import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';

/// Shared responsive policy for the three supported Booking Home form factors.
///
/// Phone dimensions and existing visual breakpoints are intentionally preserved:
/// 360 px stays compact, tablet widths use the expanded content layout, and
/// Android TV uses the same content design with remote-friendly navigation.
enum BookingFormFactor { phone, tablet, tv }

class BookingAdaptiveSpec {
  final BookingFormFactor formFactor;
  final bool wideContent;
  final bool useNavigationRail;
  final double horizontalPageInset;
  final double contentMaxWidth;

  const BookingAdaptiveSpec._({
    required this.formFactor,
    required this.wideContent,
    required this.useNavigationRail,
    required this.horizontalPageInset,
    required this.contentMaxWidth,
  });

  factory BookingAdaptiveSpec.from({
    required Size size,
    required bool isTv,
  }) {
    final isTablet = size.shortestSide >= 600;
    final isTelevision = isTv;
    return BookingAdaptiveSpec._(
      formFactor: isTelevision
          ? BookingFormFactor.tv
          : isTablet
              ? BookingFormFactor.tablet
              : BookingFormFactor.phone,
      // Keep the established breakpoints to avoid changing phone composition.
      wideContent: isTelevision || size.width >= 760,
      useNavigationRail: isTelevision || size.width >= 950,
      horizontalPageInset: isTelevision ? 48 : 18,
      contentMaxWidth: 1180,
    );
  }
}


/// Explicitly maps the Android TV remote's Select/OK key to Flutter's
/// standard activation intent. Kept outside MaterialApp so Flutter's built-in
/// arrow, Enter, Escape and gamepad shortcuts remain available as fallbacks.
class TvRemoteShortcutLayer extends StatelessWidget {
  final Widget child;
  const TvRemoteShortcutLayer({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Shortcuts(
        shortcuts: <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.select): const ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.gameButtonA): const ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.enter): const ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.numpadEnter): const ActivateIntent(),
        },
        child: child,
      );
}
