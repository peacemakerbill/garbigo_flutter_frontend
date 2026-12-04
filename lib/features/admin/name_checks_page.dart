import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/config/app_config.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/features/auth/providers/auth_provider.dart';
import 'package:garbigo_frontend/features/admin/admin_widgets.dart' show FactRow, Pill;
import 'package:garbigo_frontend/features/wallet/widgets/phone_owner_check.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

enum _Check { phone, business, paybill }

/// Name checks for staff. Three checks, one for each way money moves through M-Pesa:
///  - Phone number (B2C Hakikisha): who a customer number is registered to, before a payout.
///  - Business (B2B Hakikisha): who a till or paybill belongs to, before a business payment.
///  - Paybill account (C2B Hakikisha): what a customer sees when paying Garbigo's paybill, and the accounts behind it.
class NameChecksPage extends ConsumerStatefulWidget {
  const NameChecksPage({super.key});

  @override
  ConsumerState<NameChecksPage> createState() => _NameChecksPageState();
}

class _NameChecksPageState extends ConsumerState<NameChecksPage> {
  _Check _check = _Check.phone;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 48),
      children: [
        const PanelTitle(
          title: 'Name checks',
          subtitle: 'Confirm who is behind an M-Pesa number, till or paybill before money moves.',
        ),
        const SizedBox(height: 14),
        SegmentedButton<_Check>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: _Check.phone, label: Text('Phone number'), icon: Icon(Icons.phone_android)),
            ButtonSegment(value: _Check.business, label: Text('Business'), icon: Icon(Icons.storefront_outlined)),
            ButtonSegment(value: _Check.paybill, label: Text('Paybill account'), icon: Icon(Icons.account_balance_outlined)),
          ],
          selected: {_check},
          onSelectionChanged: (set) => setState(() => _check = set.first),
        ),
        const SizedBox(height: 6),
        Text(
          switch (_check) {
            _Check.phone => 'B2C Hakikisha. For payouts to a customer or collector.',
            _Check.business => 'B2B Hakikisha. For payments to a business till or paybill.',
            _Check.paybill => 'C2B Hakikisha. What a payer sees when they type an account number on the Garbigo paybill.',
          },
          style: TextStyle(color: p.textMuted, fontSize: 12.5),
        ),
        const SizedBox(height: 14),
        switch (_check) {
          _Check.phone => const _PhoneTab(),
          _Check.business => const _BusinessTab(),
          _Check.paybill => const _PaybillTab(),
        },
      ],
    );
  }
}

class _PhoneTab extends StatefulWidget {
  const _PhoneTab();

  @override
  State<_PhoneTab> createState() => _PhoneTabState();
}

class _PhoneTabState extends State<_PhoneTab> {
  final _phone = TextEditingController();

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'M-Pesa phone number',
              hintText: '07XXXXXXXX or 2547XXXXXXXX',
              prefixIcon: Icon(Icons.phone_android),
            ),
          ),
          PhoneOwnerCheck(controller: _phone, ownerIs: OwnerIs.other),
        ],
      ),
    );
  }
}

class _BusinessTab extends ConsumerStatefulWidget {
  const _BusinessTab();

  @override
  ConsumerState<_BusinessTab> createState() => _BusinessTabState();
}

class _BusinessTabState extends ConsumerState<_BusinessTab> {
  final _identifier = TextEditingController();
  final _expected = TextEditingController();
  String _type = '4';
  bool _busy = false;
  Json? _answer;
  String? _problem;

  @override
  void dispose() {
    _identifier.dispose();
    _expected.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final id = _identifier.text.trim();
    if (!RegExp(r'^[0-9]{4,10}$').hasMatch(id)) {
      setState(() {
        _problem = 'Enter the till number or paybill number, digits only.';
        _answer = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
      _answer = null;
    });
    try {
      final body = await sendRequest(
        ref.read(walletDioProvider),
        'POST',
        '/admin/wallet/b2b/query-org-info',
        body: {'identifierType': _type, 'identifier': id},
      );
      if (!mounted) return;
      final row = asJson(body);
      setState(() {
        if (row['success'] == true) {
          _answer = row;
        } else {
          _problem = (row['responseMessage'] ?? 'The business could not be confirmed.').toString();
        }
      });
    } catch (e) {
      if (mounted) setState(() => _problem = failureMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// A business name fits when every word typed appears in the registered name.
  bool _fits(String registered) {
    final typed = _expected.text.toLowerCase().split(RegExp(r"[^a-z0-9']+")).where((w) => w.isNotEmpty);
    final real = registered.toLowerCase();
    return typed.isNotEmpty && typed.every(real.contains);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final answer = _answer;
    final name = (answer?['organizationName'] ?? '').toString();
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _type,
            decoration: const InputDecoration(labelText: 'What kind of number is it'),
            items: const [
              DropdownMenuItem(value: '4', child: Text('Paybill or other business number')),
              DropdownMenuItem(value: '2', child: Text('Till number')),
            ],
            onChanged: (v) => setState(() => _type = v ?? '4'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _identifier,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Till or paybill number', prefixIcon: Icon(Icons.tag)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _expected,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Business name you expect (optional)',
              helperText: 'You will be told if it fits what M-Pesa has registered.',
            ),
            onChanged: (_) {
              if (_answer != null) setState(() {});
            },
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: _busy ? null : _run,
              icon: _busy
                  ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: p.onPrimary))
                  : const Icon(Icons.verified_user_outlined, size: 18),
              label: Text(_busy ? 'Checking' : 'Verify business'),
            ),
          ),
          if (_problem != null) ...[
            const SizedBox(height: 12),
            InfoBanner(message: _problem!, icon: Icons.info_outline, tone: p.warning),
          ],
          if (answer != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: tint(p.success, 0.10),
                borderRadius: BorderRadius.circular((p.radius * 0.7).clamp(3.0, 14.0).toDouble()),
                border: Border.all(color: tint(p.success, 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.verified, color: p.success),
                      const SizedBox(width: 8),
                      Text('Registered to', style: TextStyle(color: p.textMuted, fontSize: 12, fontWeight: FontWeight.w600)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    name.isEmpty ? 'Name not returned' : name,
                    style: TextStyle(color: p.textStrong, fontSize: 18, fontWeight: FontWeight.w800, fontFamily: p.displayFont),
                  ),
                  const SizedBox(height: 8),
                  FactRow(label: 'Number', value: (answer['organizationShortCode'] ?? _identifier.text).toString()),
                  if ((answer['chargeProfileId'] ?? '').toString().isNotEmpty)
                    FactRow(label: 'Charge profile', value: answer['chargeProfileId'].toString()),
                ],
              ),
            ),
            if (_expected.text.trim().isNotEmpty && name.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: InfoBanner(
                  message: _fits(name)
                      ? 'Fits the name you typed.'
                      : 'Does not fit the name you typed. Check the number before you pay.',
                  icon: _fits(name) ? Icons.check_circle_outline : Icons.warning_amber_rounded,
                  tone: _fits(name) ? p.success : p.warning,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// The C2B Hakikisha service has its own sign in. Staff do not type its username and password: the service asks the auth
/// service who the signed in person is and hands back a short lived access token.
final _c2bRootDioProvider = Provider<Dio>((ref) {
  return Dio(BaseOptions(
    baseUrl: AppConfig.c2bUrl,
    connectTimeout: AppConfig.connectTimeout,
    receiveTimeout: AppConfig.receiveTimeout,
    contentType: 'application/json',
  ));
});

String _c2bFailure(Object e) {
  if (e is DioException) {
    final data = e.response?.data;
    if (data is Map) {
      final text = data['errorMessage'] ?? data['message'] ?? data['error'];
      if (text is String && text.isNotEmpty) return text;
    }
    if (e.type == DioExceptionType.connectionError) {
      return 'The name lookup service could not be reached. Check that it is running.';
    }
  }
  return failureMessage(e);
}

class _PaybillTab extends ConsumerStatefulWidget {
  const _PaybillTab();

  @override
  ConsumerState<_PaybillTab> createState() => _PaybillTabState();
}

class _PaybillTabState extends ConsumerState<_PaybillTab> {
  final _account = TextEditingController();
  String? _token;
  String _shortcode = '';
  DateTime? _expires;
  bool _connecting = false;
  bool _busy = false;
  String? _problem;
  Json? _found;
  List<Json> _accounts = const [];
  bool _loadingAccounts = false;
  bool _frozenOnly = false;

  bool get _live => _token != null && (_expires == null || DateTime.now().isBefore(_expires!));

  @override
  void dispose() {
    _account.dispose();
    super.dispose();
  }

  Future<bool> _connect() async {
    setState(() {
      _connecting = true;
      _problem = null;
    });
    try {
      final mine = ref.read(authProvider).token ?? '';
      final res = await ref.read(_c2bRootDioProvider).get<dynamic>(
            '/console/v1/session',
            options: Options(headers: {'Authorization': 'Bearer $mine'}),
          );
      final data = res.data is Map ? Json.from(res.data as Map) : <String, dynamic>{};
      final seconds = int.tryParse('${data['expires_in'] ?? 3600}') ?? 3600;
      if (!mounted) return false;
      setState(() {
        _token = (data['access_token'] ?? '').toString();
        _shortcode = (data['shortcode'] ?? '').toString();
        _expires = DateTime.now().add(Duration(seconds: seconds > 60 ? seconds - 30 : seconds));
      });
      return _token!.isNotEmpty;
    } catch (e) {
      if (mounted) setState(() => _problem = _c2bFailure(e));
      return false;
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  Future<void> _lookup() async {
    final number = _account.text.trim();
    if (number.isEmpty) {
      setState(() => _problem = 'Type the account number the payer would type. It is the customer phone number.');
      return;
    }
    if (!_live && !await _connect()) return;
    setState(() {
      _busy = true;
      _problem = null;
      _found = null;
    });
    try {
      final now = DateTime.now().toUtc();
      final res = await ref.read(_c2bRootDioProvider).post<dynamic>(
            '/api/v1/c2b/hakikisha/name-lookup',
            data: {
              'requestId': 'app-${now.millisecondsSinceEpoch}',
              'timestamp': now.toIso8601String(),
              'accountNumber': number,
              'shortcode': _shortcode,
            },
            options: Options(headers: {'Authorization': 'Bearer $_token'}),
          );
      if (!mounted) return;
      setState(() => _found = res.data is Map ? Json.from(res.data as Map) : null);
    } catch (e) {
      if (!mounted) return;
      final text = _c2bFailure(e);
      setState(() => _problem = text.toLowerCase().contains('invalid account')
          ? 'No active account has this number, so a payer would see an error. The number may be new, frozen or shared by two accounts.'
          : text);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadAccounts() async {
    if (!_live && !await _connect()) return;
    setState(() => _loadingAccounts = true);
    try {
      final res = await ref.read(_c2bRootDioProvider).get<dynamic>(
            '/internal/accounts',
            queryParameters: {'page': 0, 'size': 50, if (_frozenOnly) 'frozen': true},
            options: Options(headers: {'Authorization': 'Bearer $_token'}),
          );
      if (!mounted) return;
      setState(() => _accounts = extractItems(res.data));
    } catch (e) {
      if (mounted) setState(() => _problem = _c2bFailure(e));
    } finally {
      if (mounted) setState(() => _loadingAccounts = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(_live ? Icons.link : Icons.link_off, color: _live ? p.success : p.textMuted, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _live ? 'Connected. Paybill $_shortcode' : 'Not connected yet. It connects when you run a check.',
                      style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (_connecting) const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _account,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Account number',
                  hintText: '07XXXXXXXX or 2547XXXXXXXX',
                  prefixIcon: Icon(Icons.dialpad),
                ),
                onSubmitted: (_) => _lookup(),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _lookup,
                  icon: _busy
                      ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: p.onPrimary))
                      : const Icon(Icons.search, size: 18),
                  label: Text(_busy ? 'Looking up' : 'Look up name'),
                ),
              ),
              if (_problem != null) ...[
                const SizedBox(height: 12),
                InfoBanner(message: _problem!, icon: Icons.info_outline, tone: p.warning),
              ],
              if (_found != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: tint(p.success, 0.10),
                    borderRadius: BorderRadius.circular((p.radius * 0.7).clamp(3.0, 14.0).toDouble()),
                    border: Border.all(color: tint(p.success, 0.4)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('The payer sees', style: TextStyle(color: p.textMuted, fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(
                        (_found!['accountName'] ?? '').toString(),
                        style: TextStyle(color: p.textStrong, fontSize: 18, fontWeight: FontWeight.w800, fontFamily: p.displayFont),
                      ),
                      const SizedBox(height: 4),
                      Text('Account ${_found!['accountNumber'] ?? ''}', style: TextStyle(color: p.textMuted, fontSize: 12.5)),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionLabel(
          'Accounts a payer can reach',
          trailing: TextButton.icon(
            onPressed: _loadingAccounts ? null : _loadAccounts,
            icon: _loadingAccounts
                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh, size: 17),
            label: Text(_accounts.isEmpty ? 'Load accounts' : 'Refresh'),
          ),
        ),
        Row(
          children: [
            FilterChip(
              label: const Text('Frozen only'),
              selected: _frozenOnly,
              onSelected: (v) {
                setState(() => _frozenOnly = v);
                _loadAccounts();
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_accounts.isEmpty)
          const EmptyPane(
            title: 'No accounts loaded',
            message: 'These are the accounts the lookup service holds. Load them to see who a payer can reach.',
            icon: Icons.people_outline,
          )
        else
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < _accounts.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: p.outline),
                  ListTile(
                    dense: true,
                    title: Text(
                      (_accounts[i]['fullName'] ?? 'No name').toString(),
                      style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      (_accounts[i]['mpesaPhoneNumber'] ?? 'No M-Pesa number').toString(),
                      style: TextStyle(color: p.textMuted),
                    ),
                    trailing: _accounts[i]['frozen'] == true
                        ? Pill('Frozen', color: p.danger)
                        : Pill('Active', color: p.success),
                    onTap: () {
                      final phone = (_accounts[i]['mpesaPhoneNumber'] ?? '').toString();
                      if (phone.isNotEmpty) {
                        _account.text = phone;
                        _lookup();
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
