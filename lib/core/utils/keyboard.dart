import 'package:flutter/widgets.dart';

/// For a text field's `onTapOutside`: closes the keyboard when the user taps
/// anywhere else. On Android and iOS a field keeps focus — and the keyboard
/// stays up — after a tap outside it unless told otherwise. Taps on another
/// text field don't count as outside (all fields share one tap region), so
/// moving between fields doesn't flicker the keyboard.
void dismissKeyboard(PointerDownEvent _) =>
    FocusManager.instance.primaryFocus?.unfocus();
