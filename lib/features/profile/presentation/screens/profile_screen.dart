import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/design_system/app_dimens.dart';
import '../../../../core/design_system/app_radius.dart';
import '../../../../core/design_system/app_spacing.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/strings/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_bottom_nav_bar.dart';
import '../../../../core/widgets/gradient_background.dart';
import '../../../../core/widgets/tab_back_to_home_scope.dart';
import '../../../auth/domain/entities/auth_user.dart';
import '../../../auth/presentation/auth_error_display.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../auth/presentation/providers/session_provider.dart';
import '../../../auth/presentation/widgets/auth_error_banner.dart';

/// SCR-10 — the profile tab: who is signed in, the menu, and sign out behind a
/// confirm dialog.
///
/// This screen only renders behind `AuthGate` (see `app_router.dart`), but the
/// session can still be momentarily loading or empty while it rebuilds — the
/// identity card says nothing about the user until there is one.
///
/// No `data/`/`domain/` folder: everything here reads `sessionProvider` and
/// calls `signOutViewModelProvider`, both published by `features/auth/`.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  /// Shows the sign-out confirm dialog and returns once it's closed. `true`
  /// only when the user tapped the confirm action.
  ///
  /// Closes via `context.pop<bool>(...)`, never `Navigator.of(context)` —
  /// `lib/` bans `Navigator` outright (`no_imperative_navigation_test.dart`).
  /// `showDialog`'s default `useRootNavigator: true` puts the dialog on the
  /// same Navigator `go_router` itself manages, so `context.pop()` closes
  /// the dialog rather than the screen underneath it — verified the same
  /// way `condition_grade_guide_sheet.dart`'s dismissal button was.
  Future<bool> _confirmSignOut(BuildContext context) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        // At large text sizes the title and body are taller than a small
        // screen.
        scrollable: true,
        backgroundColor: AppColors.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        title: Text(
          AppStrings.profileSignOutConfirmTitle,
          style: AppTextStyles.authCardHeading,
        ),
        content: Text(
          AppStrings.profileSignOutConfirmBody,
          style: AppTextStyles.bodyDescription,
        ),
        actions: [
          TextButton(
            onPressed: () => dialogContext.pop<bool>(false),
            child: const Text(AppStrings.profileSignOutConfirmCancel),
          ),
          TextButton(
            onPressed: () => dialogContext.pop<bool>(true),
            child: Text(
              AppStrings.profileSignOutConfirmConfirm,
              style: const TextStyle(color: AppColors.accentRed),
            ),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _onSignOutTap(BuildContext context, WidgetRef ref) async {
    final bool confirmed = await _confirmSignOut(context);
    // The session can end while the dialog is open, taking this screen (and
    // its `ref`) with it.
    if (!confirmed || !context.mounted) return;
    await ref.read(signOutViewModelProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<AuthUser?> session = ref.watch(sessionProvider);
    final AsyncValue<void> signOut = ref.watch(signOutViewModelProvider);
    final AuthErrorDisplay? failure = signOut.isLoading
        ? null
        : authErrorDisplayFor(signOut.error);

    return TabBackToHomeScope(
      child: Scaffold(
        backgroundColor: AppColors.surfaceDark,
        body: Stack(
          fit: StackFit.expand,
          children: [
            const AppGradientBackground(),
            SafeArea(
              bottom: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xl,
                  vertical: AppSpacing.xxl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _IdentityCard(session: session),
                    const SizedBox(height: AppSpacing.xl),
                    _MenuCard(
                      rows: [
                        _MenuRow(
                          icon: Icons.receipt_long_outlined,
                          label: AppStrings.ordersTitle,
                          // `go`, not `push`: orders is a tab.
                          onTap: () => context.go(AppRoutes.ordersPath),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _MenuCard(
                      rows: [
                        const _SupportRow(),
                        _MenuRow(
                          icon: Icons.description_outlined,
                          label: AppStrings.termsPageTitle,
                          onTap: () => context.push(AppRoutes.termsPath),
                        ),
                        _MenuRow(
                          icon: Icons.privacy_tip_outlined,
                          label: AppStrings.privacyPageTitle,
                          onTap: () => context.push(AppRoutes.privacyPath),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    if (failure != null) ...[
                      Semantics(
                        container: true,
                        liveRegion: true,
                        child: AuthErrorBanner(
                          message: failure.message,
                          code: failure.code,
                          onDarkGround: true,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    _SignOutButton(
                      busy: signOut.isLoading,
                      onPressed: () => _onSignOutTap(context, ref),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: const AppBottomNavBar(),
      ),
    );
  }
}

/// The signed-in identity. Phone-only sign-in leaves `email` null (A4-D2 #5)
/// — `AuthUser` has no phone field to fall back to, and none is added just to
/// show one here (ADR-0020 D9: no new PII surface).
class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.session});

  final AsyncValue<AuthUser?> session;

  @override
  Widget build(BuildContext context) {
    final AuthUser? user = session.value;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.glassCardFill,
        border: Border.all(color: AppColors.glassCardBorder),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.account_circle_outlined,
            size: AppDimens.iconMd,
            color: AppColors.textPrimary,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: user != null
                ? Text(
                    user.email ?? AppStrings.profilePhoneLoginLabel,
                    style: AppTextStyles.authCardHeading,
                    overflow: TextOverflow.ellipsis,
                  )
                : session.isLoading
                ? const Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox.square(
                      dimension: AppDimens.iconMd,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : const SizedBox(height: AppDimens.iconMd),
          ),
        ],
      ),
    );
  }
}

/// A rounded group of rows with a rule between them. A [Material] rather than
/// a decorated box, so a row's ripple paints on top of the fill.
class _MenuCard extends StatelessWidget {
  const _MenuCard({required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.sectionFill,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: const BorderSide(color: AppColors.sectionBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (int index, Widget row) in rows.indexed) ...[
            if (index > 0)
              const Divider(
                height: 1,
                thickness: 1,
                color: AppColors.sectionBorder,
              ),
            row,
          ],
        ],
      ),
    );
  }
}

/// A row that goes somewhere — the chevron is what says so.
class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          children: [
            Icon(icon, size: AppDimens.iconMd, color: AppColors.textSecondary),
            const SizedBox(width: AppSpacing.lg),
            Expanded(child: Text(label, style: AppTextStyles.bodyDescription)),
            const SizedBox(width: AppSpacing.sm),
            const Icon(
              Icons.chevron_right,
              size: AppDimens.iconMd,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

/// How to reach the shop. Information, not a control: no ripple, no chevron
/// (there is no `url_launcher` to open LINE with).
class _SupportRow extends StatelessWidget {
  const _SupportRow();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: [
          const Icon(
            Icons.help_outline,
            size: AppDimens.iconMd,
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.profileSupportTitle,
                  style: AppTextStyles.bodyDescription,
                ),
                Text(
                  AppStrings.profileSupportLine,
                  style: AppTextStyles.statusBody,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SignOutButton extends StatelessWidget {
  const _SignOutButton({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: busy ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accentRed,
        foregroundColor: AppColors.white,
        disabledBackgroundColor: AppColors.accentRedSoft,
        minimumSize: const Size.fromHeight(AppDimens.buttonHeight),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      child: busy
          ? const SizedBox.square(
              dimension: AppDimens.iconMd,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.textPrimary,
                semanticsLabel: AppStrings.profileSigningOut,
              ),
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.logout, size: AppDimens.iconMd),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: Text(
                    AppStrings.profileSignOutButton,
                    style: AppTextStyles.statusActionLabel.copyWith(
                      color: AppColors.white,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
    );
  }
}
