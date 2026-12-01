import 'package:flutter/material.dart';

class AppBackgroundState {
  final String bgType;
  final String bgPresetId;
  final String bgCustomBase64;

  const AppBackgroundState({
    this.bgType = 'none',
    this.bgPresetId = '',
    this.bgCustomBase64 = '',
  });

  bool get hasBackground =>
      (bgType == 'preset' && bgPresetId.isNotEmpty) ||
      (bgType == 'custom' && bgCustomBase64.isNotEmpty);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AppBackgroundState &&
            other.bgType == bgType &&
            other.bgPresetId == bgPresetId &&
            other.bgCustomBase64 == bgCustomBase64);
  }

  @override
  int get hashCode => Object.hash(bgType, bgPresetId, bgCustomBase64);
}

class AppSettings {
  static final ValueNotifier<ThemeMode> themeMode = ValueNotifier(
    ThemeMode.light,
  );
  static final ValueNotifier<bool> forceLock = ValueNotifier(false);
  static final ValueNotifier<AppBackgroundState> background = ValueNotifier(
    const AppBackgroundState(),
  );
  static final ValueNotifier<String> language = ValueNotifier('km');

  static bool get isEnglish => language.value == 'en';

  static void setDarkMode(bool isDark) {
    final target = isDark ? ThemeMode.dark : ThemeMode.light;
    if (themeMode.value != target) {
      themeMode.value = target;
    }
  }

  static void setLanguage(String lang) {
    final normalized = lang == 'en' ? 'en' : 'km';
    if (language.value != normalized) {
      language.value = normalized;
    }
  }

  static void setBackground({
    required String bgType,
    String bgPresetId = '',
    String bgCustomBase64 = '',
  }) {
    final next = AppBackgroundState(
      bgType: bgType,
      bgPresetId: bgPresetId,
      bgCustomBase64: bgCustomBase64,
    );
    if (background.value != next) {
      background.value = next;
    }
  }

  static void resetBackground() {
    const empty = AppBackgroundState();
    if (background.value != empty) {
      background.value = empty;
    }
  }

  static void lockNow() {
    forceLock.value = true;
  }
}
