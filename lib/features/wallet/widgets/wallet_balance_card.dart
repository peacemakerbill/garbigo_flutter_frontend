import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/core/widgets/hero_art.dart';
import 'package:garbigo_frontend/features/wallet/currency/currency_rates.dart';
import 'package:garbigo_frontend/features/wallet/models/wallet_models.dart';
import 'package:garbigo_frontend/features/wallet/widgets/wallet_ui.dart';

/// The balance at the top of the wallet: the amount, what it is worth in the default currency, and the wallet number.
class WalletBalanceCard extends StatelessWidget {
  const WalletBalanceCard({
    super.key,
    required this.wallet,
    required this.onRefresh,
    required this.rates,
    required this.onPickCurrency,
  });

  final WalletInfo wallet;
  final VoidCallback onRefresh;

  /// Used to show the balance in the default currency too.
  final CurrencyRates rates;

  /// Opens the default currency picker.
  final VoidCallback onPickCurrency;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final on = p.onHero;
    final preferred = wallet.preferredCurrency;
    final equivalent = preferred == wallet.currency ? null : rates.convert(wallet.balance, wallet.currency, preferred);
    return HeroPanel(
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'AVAILABLE BALANCE',
                style: TextStyle(color: tint(on, 0.8), fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.9),
              ),
              if (wallet.isFrozen) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(color: p.danger, borderRadius: BorderRadius.circular(4)),
                  child: const Text(
                    'Frozen',
                    style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
              const Spacer(),
              IconButton(
                tooltip: 'Refresh',
                visualDensity: VisualDensity.compact,
                iconSize: 18,
                onPressed: onRefresh,
                icon: Icon(Icons.refresh, color: on),
              ),
            ],
          ),
          const SizedBox(height: 2),
          TweenAnimationBuilder<double>(
            key: ValueKey<double>(wallet.balance),
            tween: Tween<double>(begin: 0, end: wallet.balance),
            duration: const Duration(milliseconds: 800),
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
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.8,
                  ),
                ),
              );
            },
          ),
          if (equivalent != null) ...[
            const SizedBox(height: 2),
            Text(
              'About ${formatMoney(equivalent, preferred)}',
              style: TextStyle(color: tint(on, 0.88), fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ],
          const SizedBox(height: 12),
          Divider(height: 1, color: tint(on, 0.2)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(4),
                  onTap: () async {
                    await Clipboard.setData(ClipboardData(text: wallet.accountNumber));
                    Helpers.showToast('Wallet number copied');
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            wallet.accountNumber,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: tint(on, 0.9), fontSize: 12.5),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(Icons.copy, size: 13, color: tint(on, 0.75)),
                      ],
                    ),
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onPickCurrency,
                style: TextButton.styleFrom(
                  foregroundColor: on,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(Icons.currency_exchange, size: 14, color: on),
                label: Text(preferred, style: TextStyle(color: on, fontSize: 12.5, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
