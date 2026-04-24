import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final settingsProvider = StateNotifierProvider<SettingsNotifier, SettingsState>(
  (ref) {
    return SettingsNotifier();
  },
);

class SettingsState {
  final bool isLargeGrid;
  final bool showGridLines;

  SettingsState({this.isLargeGrid = false, this.showGridLines = true});

  SettingsState copyWith({bool? isLargeGrid, bool? showGridLines}) {
    return SettingsState(
      isLargeGrid: isLargeGrid ?? this.isLargeGrid,
      showGridLines: showGridLines ?? this.showGridLines,
    );
  }
}

class SettingsNotifier extends StateNotifier<SettingsState> {
  SettingsNotifier() : super(SettingsState()) {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    state = state.copyWith(
      isLargeGrid: prefs.getBool('isLargeGrid') ?? false,
      showGridLines: prefs.getBool('showGridLines') ?? true,
    );
  }

  Future<void> toggleGridSize() async {
    final prefs = await SharedPreferences.getInstance();
    final newValue = !state.isLargeGrid;
    await prefs.setBool('isLargeGrid', newValue);
    state = state.copyWith(isLargeGrid: newValue);
  }

  Future<void> toggleGridLines() async {
    final prefs = await SharedPreferences.getInstance();
    final newValue = !state.showGridLines;
    await prefs.setBool('showGridLines', newValue);
    state = state.copyWith(showGridLines: newValue);
  }
}
