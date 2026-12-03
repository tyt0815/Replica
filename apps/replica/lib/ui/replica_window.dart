import 'package:flutter/material.dart';

import '../theme/replica_theme.dart';

typedef ReplicaWindowInsetsResolver = EdgeInsets Function(BuildContext context);

class ReplicaWindowScope extends InheritedWidget {
  const ReplicaWindowScope({
    super.key,
    required this.resolveInsets,
    required super.child,
  });

  final ReplicaWindowInsetsResolver resolveInsets;

  static ReplicaWindowScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ReplicaWindowScope>();

  @override
  bool updateShouldNotify(ReplicaWindowScope oldWidget) =>
      resolveInsets != oldWidget.resolveInsets;
}

Future<T?> showReplicaWindow<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  ReplicaWindowInsetsResolver? resolveInsets,
}) {
  final scopeResolver =
      resolveInsets ?? ReplicaWindowScope.maybeOf(context)?.resolveInsets;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final barrierLabel = MaterialLocalizations.of(context)
      .modalBarrierDismissLabel;

  return showGeneralDialog<T>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: barrierDismissible,
    barrierLabel: barrierLabel,
    barrierColor: Colors.black.withValues(alpha: isDark ? 0.58 : 0.42),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (dialogContext, _, _) => LayoutBuilder(
      builder: (ctx, constraints) {
        final viewInsets = MediaQuery.viewInsetsOf(ctx);
        final rawPaneInsets = scopeResolver?.call(ctx) ?? EdgeInsets.zero;
        final paneInsets = constraints.maxWidth > rawPaneInsets.horizontal + 160
            ? rawPaneInsets
            : EdgeInsets.zero;

        return Padding(
          padding: EdgeInsets.only(
            left: paneInsets.left,
            right: paneInsets.right,
            bottom: viewInsets.bottom,
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: builder(ctx),
                ),
              ),
            ),
          ),
        );
      },
    ),
    transitionBuilder: (ctx, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.08),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class ReplicaWindowCard extends StatelessWidget {
  const ReplicaWindowCard({
    super.key,
    required this.child,
    this.maxHeightFactor = 0.78,
  });

  final Widget child;
  final double maxHeightFactor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final media = MediaQuery.of(context);
    final availableHeight =
        (media.size.height -
                media.viewInsets.vertical -
                media.padding.vertical -
                24)
            .clamp(160.0, double.infinity);
    final maxHeight = availableHeight <= 480
        ? availableHeight
        : (availableHeight * maxHeightFactor).clamp(480.0, availableHeight);

    return Material(
      color: isDark
          ? theme.colorScheme.surfaceContainerHigh
          : theme.colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: isDark ? 8 : 10,
      shadowColor: Colors.black.withValues(alpha: isDark ? 0.5 : 0.16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: isDark
              ? theme.colorScheme.outlineVariant.withValues(alpha: 0.65)
              : theme.colorScheme.outline.withValues(alpha: 0.55),
          width: 0.8,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: double.infinity,
          maxHeight: maxHeight,
        ),
        child: child,
      ),
    );
  }
}

class ReplicaWindowAction {
  const ReplicaWindowAction({
    this.key,
    required this.label,
    required this.onPressed,
    this.foregroundColor,
  });

  final Key? key;
  final String label;
  final VoidCallback? onPressed;
  final Color? foregroundColor;
}

class ReplicaWindowActionBar extends StatelessWidget {
  const ReplicaWindowActionBar({super.key, required this.actions});

  final List<ReplicaWindowAction> actions;

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.black.withValues(alpha: 0.12);

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 12),
      child: Row(
        children: [
          for (var i = 0; i < actions.length; i++) ...[
            if (i > 0)
              Container(
                key: ValueKey('replica-window-action-divider-$i'),
                width: 1,
                height: 18,
                color: dividerColor,
              ),
            Expanded(child: _ReplicaWindowActionButton(action: actions[i])),
          ],
        ],
      ),
    );
  }
}

class _ReplicaWindowActionButton extends StatelessWidget {
  const _ReplicaWindowActionButton({required this.action});

  final ReplicaWindowAction action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = action.onPressed != null;
    final baseColor = action.foregroundColor ?? theme.colorScheme.onSurface;
    final textColor = enabled ? baseColor : baseColor.withValues(alpha: 0.35);

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: action.key,
        onTap: action.onPressed,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 46,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                action.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: ReplicaFontSize.body,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ReplicaActionWindow extends StatelessWidget {
  const ReplicaActionWindow({
    super.key,
    required this.title,
    required this.content,
    this.actions = const [],
    this.trailing,
    this.scrollable = true,
  });

  final Widget title;
  final Widget content;
  final List<ReplicaWindowAction> actions;
  final Widget? trailing;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final header = Padding(
      padding: EdgeInsets.fromLTRB(22, 20, trailing == null ? 22 : 10, 10),
      child: Row(
        children: [
          Expanded(
            child: DefaultTextStyle(
              style: theme.textTheme.titleLarge!.copyWith(
                fontSize: ReplicaFontSize.sheetTitle,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
              ),
              child: title,
            ),
          ),
          ?trailing,
        ],
      ),
    );

    final body = scrollable
        ? Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 10),
              child: content,
            ),
          )
        : Flexible(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 10),
              child: content,
            ),
          );

    return ReplicaWindowCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          body,
          if (actions.isNotEmpty) ReplicaWindowActionBar(actions: actions),
        ],
      ),
    );
  }
}
