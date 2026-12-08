import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'app_palettes.dart';
import 'app_theme_extension.dart';
import 'theme_cubit.dart';

class ThemePicker {
  static void show(BuildContext context) {
    final cubit = context.read<ThemeCubit>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        final c = ctx.appColors;
        return BlocProvider.value(
          value: cubit,
          child: SafeArea(
            child: BlocBuilder<ThemeCubit, AppPalette>(
              builder: (ctx, current) => ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(16),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'themeSetting'.tr(),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                  for (final p in AppPalettes.all)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: p.swatch,
                          shape: BoxShape.circle,
                          border: Border.all(color: c.border),
                        ),
                      ),
                      title: Text('theme_${p.id}'.tr(),
                          style: TextStyle(color: c.textPrimary)),
                      trailing: p.id == current.id
                          ? Icon(Icons.check_circle, color: c.primary)
                          : null,
                      onTap: () => cubit.setPalette(p),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
