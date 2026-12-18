import 'package:flutter/foundation.dart';

/// The faint logo behind the app is hidden on the splash and shown afterwards.
final ValueNotifier<bool> backdropLogoVisible = ValueNotifier<bool>(false);