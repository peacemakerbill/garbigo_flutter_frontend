import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/hero_art.dart';
import 'package:garbigo_frontend/features/wallet/models/wallet_models.dart';
import 'package:garbigo_frontend/features/wallet/widgets/wallet_ui.dart';

class WalletBalanceCard extends StatelessWidget {
  const WalletBalanceCard({
    super.key,
    required this.wallet,
    required this.onRefresh,
  });

  final WalletInfo wallet;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final on = p.onHero;
    return HeroPanel(
      padding: const EdgeInsets.all(26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.account_balance_wallet_outlined, color: on, size: 22),
              const SizedBox(width: 10),
              Text(
                'Available balance',
                style: TextStyle(
                  color: tint(on, 0.9),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              if (wallet.isFrozen)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: p.danger,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'Frozen',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: onRefresh,
                icon: Icon(Icons.refresh, color: on),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TweenAnimationBuilder<double>(
            key: ValueKey<double>(wallet.balance),
            tween: Tween<double>(begin: 0, end: wallet.balance),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) {
              return FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatMoney(value, wallet.currency),
                  style: TextStyle(
                    color: on,
                    fontFamily: p.displayFont,
                    fontSize: 44,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -1,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          Text(
            wallet.accountNumber,
            style: TextStyle(color: tint(on, 0.85), fontSize: 14),
          ),
          if (wallet.mpesaPhone != null ||
              wallet.hasSavedCard ||
              wallet.hasPaypalConnected) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (wallet.mpesaPhone != null)
                  _LinkedChip(icon: Icons.phone_android, label: wallet.mpesaPhone!),
                if (wallet.hasSavedCard)
                  _LinkedChip(
                    icon: Icons.credit_card,
                    label:
                        '${wallet.cardBrand ?? 'Card'} ending ${wallet.cardLast4 ?? ''}',
                  ),
                if (wallet.hasPaypalConnected)
                  _LinkedChip(
                    icon: Icons.paypal,
                    label: wallet.paypalEmail ?? 'PayPal linked',
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _LinkedChip extends StatelessWidget {
  const _LinkedChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final on = context.palette.onHero;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: tint(on, 0.14),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: tint(on, 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: on, size: 16),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(color: on, fontSize: 12.5)),
        ],
      ),
    );
  }
}
