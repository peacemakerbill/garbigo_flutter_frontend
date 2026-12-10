import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/widgets/brand_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/core/widgets/theme_picker.dart';
import 'package:garbigo_frontend/features/wallet/currency/currency_rates.dart';
import 'package:garbigo_frontend/features/wallet/models/wallet_models.dart';
import 'package:garbigo_frontend/features/wallet/providers/wallet_provider.dart';
import 'package:garbigo_frontend/features/wallet/widgets/deposit_panel.dart';
import 'package:garbigo_frontend/features/wallet/widgets/history_panel.dart';
import 'package:garbigo_frontend/features/wallet/widgets/linked_accounts_panel.dart';
import 'package:garbigo_frontend/features/wallet/widgets/rates_panel.dart';
import 'package:garbigo_frontend/features/wallet/widgets/transfer_panel.dart';
import 'package:garbigo_frontend/features/wallet/widgets/wallet_balance_card.dart';
import 'package:garbigo_frontend/features/wallet/widgets/wallet_ui.dart';
import 'package:garbigo_frontend/features/wallet/widgets/withdraw_panel.dart';

enum _Tab { deposit, withdraw, transfer, history, linked, rates }

class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key, this.embedded = false, this.asPage = false});

  /// True when the wallet is shown inside a dashboard, which already has the theme picker and the brand badge.
  final bool embedded;

  /// True when the wallet is a menu page of the dashboard. The page already has its own heading and the menu is the
  /// way back, so the title row with the back arrow is left out.
  final bool asPage;

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  _Tab _tab = _Tab.deposit;

  void _openLinked() => setState(() => _tab = _Tab.linked);

  void _goBack() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final state = ref.watch(walletProvider);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
              children: [
                if (!widget.asPage) Row(
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      onPressed: _goBack,
                      icon: Icon(Icons.arrow_back, color: p.textStrong),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'Wallet',
                        style: TextStyle(
                          color: p.textStrong,
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (!widget.embedded) ...[
                      const ThemePickerButton(),
                      const SizedBox(width: 6),
                      const BrandBadge(),
                    ],
                  ],
                ),
                if (!widget.asPage) const SizedBox(height: 14),
                if (state.loading && state.wallet == null)
                  Padding(
                    padding: const EdgeInsets.all(60),
                    child: Center(child: CircularProgressIndicator(color: p.primary)),
                  )
                else if (state.missingWallet)
                  _buildCreate(context, state.busy)
                else if (state.wallet == null)
                  _buildError(context, state.error)
                else
                  ..._buildWallet(context, state),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildError(BuildContext context, String? error) {
    final p = context.palette;
    return Reveal(
      child: Panel(
        child: Column(
          children: [
            Icon(Icons.cloud_off_outlined, size: 44, color: p.danger),
            const SizedBox(height: 12),
            Text(
              error ?? 'The wallet could not be loaded.',
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textStrong),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => ref.read(walletProvider.notifier).load(),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCreate(BuildContext context, bool busy) {
    final p = context.palette;
    return Reveal(
      child: Panel(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            Icon(Icons.account_balance_wallet_outlined, size: 56, color: p.primary),
            const SizedBox(height: 14),
            Text(
              'Open your wallet',
              style: TextStyle(
                color: p.textStrong,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Add money, pay for pickups and send funds to other Garbigo users.',
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textMuted, height: 1.4),
            ),
            const SizedBox(height: 22),
            SizedBox(
              height: 42,
              child: ElevatedButton(
                onPressed: busy
                    ? null
                    : () async {
                        final error =
                            await ref.read(walletProvider.notifier).createWallet();
                        if (error != null) Helpers.showToast(error, isError: true);
                      },
                child: busy
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: p.onPrimary,
                        ),
                      )
                    : const Text('Create wallet'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickCurrency(WalletInfo wallet, CurrencyRates rates) async {
    final picked = await showCurrencyPicker(context, current: wallet.preferredCurrency, rates: rates);
    if (picked == null || picked == wallet.preferredCurrency || !mounted) return;
    final error = await ref.read(walletProvider.notifier).setPreferredCurrency(picked);
    if (!mounted) return;
    if (error != null) {
      Helpers.showToast(error, isError: true);
      return;
    }
    ref.invalidate(preferredCurrencyProvider);
    Helpers.showToast('Default currency is now $picked');
  }

  List<Widget> _buildWallet(BuildContext context, WalletState state) {
    final wallet = state.wallet!;
    final rates = ref.watch(currencyRatesProvider).value ?? CurrencyRates.fallback;

    final balance = Reveal(
      child: WalletBalanceCard(
        wallet: wallet,
        rates: rates,
        onRefresh: () {
          ref.invalidate(currencyRatesProvider);
          ref.read(walletProvider.notifier).load();
        },
        onPickCurrency: () => _pickCurrency(wallet, rates),
      ),
    );

    return [
      LayoutBuilder(
        builder: (context, box) {
          // The menu goes down the side only when there is room for it beside a comfortable form.
          final wide = box.maxWidth >= 860;
          final content = Reveal(
            delay: const Duration(milliseconds: 160),
            child: Panel(
              padding: EdgeInsets.all(wide ? 26 : 18),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: KeyedSubtree(
                  key: ValueKey<_Tab>(_tab),
                  child: _panelFor(wallet),
                ),
              ),
            ),
          );
          if (wide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 300,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      balance,
                      const SizedBox(height: 14),
                      _SideNav(selected: _tab, onChanged: (tab) => setState(() => _tab = tab)),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(child: content),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              balance,
              const SizedBox(height: 12),
              _PillNav(selected: _tab, onChanged: (tab) => setState(() => _tab = tab)),
              const SizedBox(height: 12),
              content,
            ],
          );
        },
      ),
    ];
  }

  Widget _panelFor(WalletInfo wallet) {
    final currency = wallet.currency;
    final frozen = wallet.isFrozen;
    final phone = wallet.mpesaPhone;
    switch (_tab) {
      case _Tab.deposit:
        if (frozen) {
          return const InfoBanner(
            message: 'Your wallet is frozen, so deposits are switched off until it is unfrozen.',
            icon: Icons.lock_outline,
          );
        }
        String? card;
        if (wallet.hasSavedCard) {
          final brand = wallet.cardBrand ?? '';
          final name = brand.isEmpty ? 'Card' : brand[0].toUpperCase() + brand.substring(1);
          card = wallet.cardLast4 == null ? name : '$name ending ${wallet.cardLast4}';
        }
        return DepositPanel(
          defaultPhone: phone,
          savedCard: card,
          paypalLinked: wallet.hasPaypalConnected,
          onOpenLinked: _openLinked,
        );
      case _Tab.withdraw:
        return WithdrawPanel(wallet: wallet, onOpenLinked: _openLinked);
      case _Tab.linked:
        return LinkedAccountsPanel(wallet: wallet);
      case _Tab.transfer:
        return TransferPanel(currency: currency, frozen: frozen, preferredCurrency: wallet.preferredCurrency);
      case _Tab.history:
        return const HistoryPanel();
      case _Tab.rates:
        return const RatesPanel(embedded: true);
    }
  }
}

const _tabLabels = {
  _Tab.deposit: ('Deposit', Icons.south_west),
  _Tab.withdraw: ('Withdraw', Icons.north_east),
  _Tab.transfer: ('Send', Icons.send_outlined),
  _Tab.history: ('Activity', Icons.history),
  _Tab.linked: ('Accounts', Icons.link),
  _Tab.rates: ('Rates', Icons.swap_horiz),
};

/// The wallet menu down the left side on a wide screen: money actions first, then records, then settings.
class _SideNav extends StatelessWidget {
  const _SideNav({required this.selected, required this.onChanged});

  final _Tab selected;
  final ValueChanged<_Tab> onChanged;

  static const _groups = <(String, List<_Tab>)>[
    ('Money', [_Tab.deposit, _Tab.withdraw, _Tab.transfer]),
    ('Records', [_Tab.history]),
    ('Manage', [_Tab.linked, _Tab.rates]),
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Reveal(
      delay: const Duration(milliseconds: 100),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: tint(p.surface, 0.7),
          borderRadius: BorderRadius.circular(p.radius),
          border: Border.all(color: p.outline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final group in _groups) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                child: Text(
                  group.$1.toUpperCase(),
                  style: TextStyle(color: p.textMuted, fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.9),
                ),
              ),
              for (final tab in group.$2) _SideNavItem(tab: tab, selected: tab == selected, onTap: () => onChanged(tab)),
            ],
          ],
        ),
      ),
    );
  }
}

class _SideNavItem extends StatelessWidget {
  const _SideNavItem({required this.tab, required this.selected, required this.onTap});

  final _Tab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final label = _tabLabels[tab]!;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 1),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? tint(p.primary, 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(label.$2, size: 18, color: selected ? p.primary : p.textMuted),
            const SizedBox(width: 10),
            Text(
              label.$1,
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? p.textStrong : p.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The same menu as a row of pills that scrolls sideways, for a phone or a narrow window.
class _PillNav extends StatelessWidget {
  const _PillNav({required this.selected, required this.onChanged});

  final _Tab selected;
  final ValueChanged<_Tab> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final tab in _Tab.values) ...[
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => onChanged(tab),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: tab == selected ? p.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: tab == selected ? p.primary : p.outline),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_tabLabels[tab]!.$2, size: 16, color: tab == selected ? p.onPrimary : p.textMuted),
                    const SizedBox(width: 6),
                    Text(
                      _tabLabels[tab]!.$1,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: tab == selected ? p.onPrimary : p.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}
