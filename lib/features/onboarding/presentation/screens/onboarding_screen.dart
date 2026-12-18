import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme_extension.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../data/datasources/local/hive_service.dart';
import '../../../../shared/widgets/app_button.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<_OnboardingItem> _pages = [
    _OnboardingItem(
      title: AppStrings.onboardingTitle1,
      description: AppStrings.onboardingDesc1,
      icon: Icons.egg_alt_rounded,
    ),
    _OnboardingItem(
      title: AppStrings.onboardingTitle2,
      description: AppStrings.onboardingDesc2,
      icon: Icons.calculate_rounded,
    ),
    _OnboardingItem(
      title: AppStrings.onboardingTitle3,
      description: AppStrings.onboardingDesc3,
      icon: Icons.history_edu_rounded,
    ),
  ];

  Future<void> _finishOnboarding() async {
    final hiveService = sl<HiveService>();
    await hiveService.setOnboardingCompleted();

    if (!mounted) return;

    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.login,
      (route) => false,
    );
  }

  void _onNextPressed() {
    if (_currentPage < _pages.length - 1) {
      _pageController.nextPage(
        duration: AppSizes.durationNormal,
        curve: AppSizes.curveNormal,
      );
    } else {
      _finishOnboarding();
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLastPage = _currentPage == _pages.length - 1;

    return Scaffold(
      backgroundColor: context.appColors.scaffoldBackground,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSizes.p16,
                vertical: AppSizes.p8,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
            child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(AppSizes.p6),
                        decoration: BoxDecoration(
                          color: context.appColors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.egg_alt_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: AppSizes.p8),
                      Flexible(child: Text(
                        AppStrings.appTitle,
                        style: AppTextStyles.titleMedium.copyWith(
                          fontWeight: FontWeight.bold,
                          color: context.appColors.primaryDark,
                        ),
                      )),
                    ],
                  ),
          ),
                  AnimatedOpacity(
                    duration: AppSizes.durationFast,
                    opacity: isLastPage ? 0.0 : 1.0,
                    child: IgnorePointer(
                      ignoring: isLastPage,
                      child: TextButton(
                        onPressed: _finishOnboarding,
                        child: Text(
                          AppStrings.skip,
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: context.appColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _pages.length,
                onPageChanged: (index) {
                  setState(() {
                    _currentPage = index;
                  });
                },
                itemBuilder: (context, index) {
                  final item = _pages[index];
                  final isCurrent = index == _currentPage;

                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSizes.p24,
                      vertical: AppSizes.p16,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: AppSizes.p20),
                        AnimatedScale(
                          scale: isCurrent ? 1.0 : 0.85,
                          duration: AppSizes.durationNormal,
                          curve: AppSizes.curveNormal,
                          child: AnimatedOpacity(
                            opacity: isCurrent ? 1.0 : 0.4,
                            duration: AppSizes.durationNormal,
                            child: Container(
                              width: 160,
                              height: 160,
                              decoration: BoxDecoration(
                                color: context.appColors.primaryContainer,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: context.appColors.primaryLight.withValues(alpha: 0.3),
                                  width: 2.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: context.appColors.primary.withValues(alpha: 0.08),
                                    blurRadius: 20,
                                    spreadRadius: 4,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Container(
                                  width: 100,
                                  height: 100,
                                  decoration: BoxDecoration(
                                    color: context.appColors.primary,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    item.icon,
                                    size: 52,
                                    color: context.appColors.textOnPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSizes.p32),
                        AnimatedOpacity(
                          opacity: isCurrent ? 1.0 : 0.0,
                          duration: AppSizes.durationNormal,
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(AppSizes.p24),
                            decoration: BoxDecoration(
                              color: context.appColors.surface,
                              borderRadius: BorderRadius.circular(AppSizes.r20),
                              border: Border.all(
                                color: context.appColors.border,
                                width: 1.0,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: context.appColors.shadow,
                                  blurRadius: 16,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                Text(
                                  item.title,
                                  textAlign: TextAlign.center,
                                  style: AppTextStyles.headlineMedium.copyWith(
                                    color: context.appColors.primaryDark,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: AppSizes.p12),
                                Text(
                                  item.description,
                                  textAlign: TextAlign.center,
                                  style: AppTextStyles.bodyMedium.copyWith(
                                    color: context.appColors.textSecondary,
                                    height: 1.6,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSizes.p24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      _pages.length,
                      (index) {
                        final isActive = index == _currentPage;
                        return AnimatedContainer(
                          duration: AppSizes.durationNormal,
                          curve: AppSizes.curveFast,
                          margin: const EdgeInsets.symmetric(
                            horizontal: AppSizes.p4,
                          ),
                          height: 8,
                          width: isActive ? 28 : 8,
                          decoration: BoxDecoration(
                            color: isActive
                                ? context.appColors.primary
                                : context.appColors.primaryLight.withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(AppSizes.r4),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppSizes.p24),
                  SizedBox(
                    width: double.infinity,
                    child: AppButton(
                      text: isLastPage ? AppStrings.startNow : AppStrings.next,
                      icon: isLastPage ? Icons.arrow_forward_rounded : Icons.chevron_left_rounded,
                      onPressed: _onNextPressed,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingItem {
  final String title;
  final String description;
  final IconData icon;

  const _OnboardingItem({
    required this.title,
    required this.description,
    required this.icon,
  });
}
