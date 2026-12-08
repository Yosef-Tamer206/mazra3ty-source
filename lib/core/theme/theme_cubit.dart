import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/datasources/local/hive_service.dart';
import 'app_palettes.dart';

class ThemeCubit extends Cubit<AppPalette> {
  final HiveService _hiveService;

  ThemeCubit(this._hiveService)
      : super(AppPalettes.byId(_hiveService.getThemeId() ??
            (_hiveService.isDarkMode() ? 'darkGreen' : 'green')));

  bool get isDarkMode => state.dark;

  Future<void> setPalette(AppPalette p) async {
    await _hiveService.setThemeId(p.id);
    emit(p);
  }

  Future<void> toggleTheme(bool isDark) =>
      setPalette(AppPalettes.byId(isDark ? 'darkGreen' : 'green'));
}
