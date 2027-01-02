import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../l10n/l10n.dart';
import '../log/training_log.dart';
import '../models/shoe.dart';
import '../state/fit_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/dialogs.dart';
import '../widgets/sheet_page.dart';
import '../widgets/ui_kit.dart';

class ShoesScreen extends StatelessWidget {
  const ShoesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return AnimatedBuilder(
      animation: Listenable.merge([fit, TrainingLog.instance]),
      builder: (context, _) => SheetPage(
        title: t.shoesTitle,
        eyebrow: t.runsTitle,
        onBack: fit.backFromShoes,
        actions: [
          RoundAction(
            onTap: () => _add(context),
            label: t.shoeNew,
            child: Icon(PhosphorIconsRegular.plus, size: 17, color: gc.text),
          ),
        ],
        children: [
          Text(
            t.shoesHint,
            style: AppTheme.s(13, color: gc.textSecondary, height: 1.5),
          ),
          const SizedBox(height: 18),
          if (fit.shoes.isEmpty)
            _empty(gc)
          else
            for (final shoe in fit.shoes) ...[
              _card(context, gc, shoe),
              const SizedBox(height: 12),
            ],
          const SizedBox(height: 4),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _add(context),
            child: Container(
              height: 50,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border.all(color: gc.border),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(PhosphorIconsRegular.plus, size: 16, color: gc.ember),
                  const SizedBox(width: 8),
                  Text(
                    t.shoeNew,
                    style: AppTheme.d(
                      13,
                      weight: FontWeight.w600,
                      color: gc.text,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty(GymColors gc) => Container(
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
    decoration: BoxDecoration(
      color: gc.bgRaised,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(PhosphorIconsRegular.sneaker, size: 26, color: gc.textTertiary),
        const SizedBox(height: 10),
        Text(
          t.shoeEmptyTitle,
          style: AppTheme.d(17, weight: FontWeight.w700, color: gc.text),
        ),
        const SizedBox(height: 6),
        Text(
          t.shoeEmptyBody,
          style: AppTheme.s(13, color: gc.textSecondary, height: 1.5),
        ),
      ],
    ),
  );

  Widget _card(BuildContext context, GymColors gc, RunningShoe shoe) {
    final mileage = fit.shoeMileageOf(shoe.id);
    final past = !shoe.retired && fit.shoePastRetirement(shoe);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: gc.bgRaised,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                PhosphorIconsRegular.sneaker,
                size: 20,
                color: shoe.retired ? gc.textTertiary : gc.accent,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  shoe.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.f(
                    16,
                    weight: FontWeight.w700,
                    color: shoe.retired ? gc.textTertiary : gc.text,
                  ),
                ),
              ),
              if (shoe.retired)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: gc.bgRaised2,
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Text(
                    t.shoeRetired,
                    style: AppTheme.s(
                      11,
                      weight: FontWeight.w700,
                      color: gc.textSecondary,
                    ),
                  ),
                ),
              Semantics(
                button: true,
                label: t.editEntry,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _rename(context, shoe),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(
                      PhosphorIconsRegular.pencilSimple,
                      size: 16,
                      color: gc.textSecondary,
                    ),
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: t.delete,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _confirmDelete(context, shoe),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(
                      PhosphorIconsRegular.trash,
                      size: 16,
                      color: gc.textTertiary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${fit.distanceLabel(mileage.distanceM / 1000)} · ${t.shoeRuns(mileage.runs)}',
            style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text),
          ),
          if (mileage.lastRun != null) ...[
            const SizedBox(height: 4),
            Text(
              t.shoeLastUsed(t.longDate(mileage.lastRun!.toLocal())),
              style: AppTheme.s(12, color: gc.textTertiary),
            ),
          ],
          const SizedBox(height: 10),
          Semantics(
            button: true,
            label: t.shoeRetireDistanceTitle,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _editRetirement(context, shoe),
              child: Row(
                children: [
                  Icon(
                    PhosphorIconsRegular.flag,
                    size: 14,
                    color: gc.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      shoe.retireM == null
                          ? t.shoeRetireDistanceHint(fit.distanceUnit)
                          : t.shoeRetireAt(
                              fit.distanceLabel(shoe.retireM! / 1000),
                            ),
                      style: AppTheme.s(13, color: gc.textSecondary),
                    ),
                  ),
                  Icon(
                    PhosphorIconsRegular.caretRight,
                    size: 14,
                    color: gc.textTertiary,
                  ),
                ],
              ),
            ),
          ),
          if (past) ...[
            const SizedBox(height: 8),
            Text(
              t.shoePastRetirement,
              style: AppTheme.s(12.5, weight: FontWeight.w700, color: gc.warn),
            ),
          ],
          const SizedBox(height: 12),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => fit.setShoeRetired(shoe.id, !shoe.retired),
            child: Text(
              shoe.retired ? t.shoeUnretire : t.shoeRetire,
              style: AppTheme.s(13, weight: FontWeight.w700, color: gc.accent),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _add(BuildContext context) async {
    final name = await askText(
      context,
      title: t.shoeNew,
      hint: t.shoeNamePlaceholder,
    );
    if (name != null) fit.addShoe(name);
  }

  Future<void> _rename(BuildContext context, RunningShoe shoe) async {
    final name = await askText(context, title: t.editEntry, initial: shoe.name);
    if (name != null) fit.renameShoe(shoe.id, name);
  }

  Future<void> _editRetirement(BuildContext context, RunningShoe shoe) async {
    final shown = shoe.retireM == null
        ? ''
        : fit.distanceValue(shoe.retireM! / 1000);
    final value = await askNumber(
      context,
      title: '${t.shoeRetireDistanceTitle} (${fit.distanceUnit})',
      initial: shown,
      decimal: true,
    );
    if (value != null)
      fit.setShoeRetireKm(
        shoe.id,
        value <= 0 ? null : fit.fromDisplayKm(value),
      );
  }

  Future<void> _confirmDelete(BuildContext context, RunningShoe shoe) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await askConfirm(
      context,
      title: t.shoeDeleteTitle,
      body: t.shoeDeleteBody,
      confirmLabel: t.delete,
      danger: true,
    );
    if (!ok) return;
    final undo = fit.removeShoe(shoe.id);
    if (undo == null) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(t.shoeDeleted),
        duration: const Duration(seconds: 5),
        action: SnackBarAction(label: t.undo, onPressed: undo),
      ),
    );
  }
}
