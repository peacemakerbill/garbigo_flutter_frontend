import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/geo/countries.dart';
import 'package:garbigo_frontend/features/auth/providers/user_provider.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';

/// Whose number a box is for, which decides what the answer is compared with.
enum OwnerIs {
  /// The person's own number: the answer is compared with the name on their account.
  you,

  /// Someone else's number, such as a payee: the person may type the name they expect.
  other,
}

/// Asks the wallet service (B2C Hakikisha) for the name registered on an M-Pesa number. Used by the check button under a
/// number box and by the Name checks page.
class PhoneOwnerAnswer {
  const PhoneOwnerAnswer({
    required this.found,
    required this.message,
    this.phoneNumber = '',
    this.displayName = '',
    this.nameMatch,
    this.fromStore = false,
  });

  final bool found;
  final String message;
  final String phoneNumber;
  final String displayName;

  /// MATCH or NO_MATCH when a name was expected and found, otherwise null.
  final String? nameMatch;
  final bool fromStore;

  factory PhoneOwnerAnswer.from(Json json) {
    return PhoneOwnerAnswer(
      found: json['found'] == true,
      message: (json['message'] ?? '').toString(),
      phoneNumber: (json['phoneNumber'] ?? '').toString(),
      displayName: (json['displayName'] ?? '').toString(),
      nameMatch: json['nameMatch']?.toString(),
      fromStore: json['fromStore'] == true,
    );
  }
}

Future<PhoneOwnerAnswer> checkPhoneOwner(WidgetRef ref, String phone, {String expectedName = ''}) async {
  final body = await sendRequest(
    ref.read(walletDioProvider),
    'POST',
    '/wallet/phone-owner/check',
    body: {
      'phoneNumber': phone,
      if (expectedName.trim().isNotEmpty) 'expectedName': expectedName.trim(),
    },
  );
  return PhoneOwnerAnswer.from(asJson(body));
}

/// A "Verify name" button for a box where someone types an M-Pesa number. It shows the name M-Pesa has for the number,
/// partly hidden by Safaricom for the owner's privacy, and says whether it fits the name the person knows: their own
/// account name for [OwnerIs.you], or a name they type for [OwnerIs.other]. It reads the box through [controller], so it
/// works under any text box, and it forgets the answer as soon as the number changes.
class PhoneOwnerCheck extends ConsumerStatefulWidget {
  const PhoneOwnerCheck({super.key, required this.controller, this.ownerIs = OwnerIs.other});

  final TextEditingController controller;
  final OwnerIs ownerIs;

  @override
  ConsumerState<PhoneOwnerCheck> createState() => _PhoneOwnerCheckState();
}

class _PhoneOwnerCheckState extends ConsumerState<PhoneOwnerCheck> {
  final TextEditingController _expected = TextEditingController();
  bool _busy = false;
  PhoneOwnerAnswer? _answer;
  String? _problem;
  String _checked = '';

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(PhoneOwnerCheck old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _expected.dispose();
    super.dispose();
  }

  void _changed() {
    if ((_answer != null || _problem != null) && widget.controller.text.trim() != _checked) {
      setState(() {
        _answer = null;
        _problem = null;
      });
    }
  }

  String _accountName() {
    final u = ref.read(userProvider).user;
    if (u == null) return '';
    return [u.firstName, u.middleName, u.lastName].where((p) => p.trim().isNotEmpty).join(' ');
  }

  Future<void> _check() async {
    final number = widget.controller.text.trim();
    final digits = number.replaceAll(RegExp(r'[\s+]'), '');
    if (digits.isEmpty) {
      setState(() => _problem = 'Type the number first, then verify it.');
      return;
    }
    if (!RegExp(r'^[0-9]{9,15}$').hasMatch(digits)) {
      setState(() => _problem = 'That does not look like a phone number. Use a format such as 07XXXXXXXX or 2547XXXXXXXX.');
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
      _answer = null;
      _checked = number;
    });
    try {
      final known = widget.ownerIs == OwnerIs.you ? _accountName() : _expected.text;
      final answer = await checkPhoneOwner(ref, internationalPhone(number), expectedName: known);
      if (!mounted) return;
      setState(() {
        if (answer.found) {
          _answer = answer;
        } else {
          _problem = answer.message.isEmpty ? 'The name for this number could not be confirmed.' : answer.message;
        }
      });
    } catch (e) {
      if (mounted) setState(() => _problem = failureMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final answer = _answer;
    final problem = _problem;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (answer == null)
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _busy ? null : _check,
                  icon: _busy
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.verified_user_outlined, size: 18),
                  label: Text(_busy ? 'Checking' : 'Verify name'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('Shows the name M-Pesa has for this number.', style: TextStyle(fontSize: 12, color: p.textMuted)),
                ),
              ],
            ),
          if (widget.ownerIs == OwnerIs.other)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: TextField(
                controller: _expected,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Name of the owner (optional)',
                  helperText: 'Type who you expect it to be and you will be told if it fits.',
                  isDense: true,
                ),
              ),
            ),
          if (answer != null)
            Padding(
              padding: EdgeInsets.only(top: widget.ownerIs == OwnerIs.other ? 10 : 0),
              child: PhoneOwnerResult(
                answer: answer,
                ownerIs: widget.ownerIs,
                knownName: widget.ownerIs == OwnerIs.you ? _accountName() : _expected.text.trim(),
                onAgain: _busy ? null : _check,
              ),
            ),
          if (problem != null) _Note(text: problem, color: p.warning, icon: Icons.info_outline),
        ],
      ),
    );
  }
}

/// The B2C Hakikisha name check for any box that holds a phone number. It appears once the box holds a complete Kenyan
/// mobile number, the numbers Safaricom M-Pesa can name, and disappears for any other number, so it can sit under every
/// phone box without cluttering the ones typed with another country's code.
class SafaricomNameCheck extends StatelessWidget {
  const SafaricomNameCheck({super.key, required this.controller, this.ownerIs = OwnerIs.other});

  final TextEditingController controller;
  final OwnerIs ownerIs;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        if (!isKenyanMobile(value.text)) return const SizedBox.shrink();
        return PhoneOwnerCheck(controller: controller, ownerIs: ownerIs);
      },
    );
  }
}

/// The name found, with the verdict on whether it fits the name the person knows.
class PhoneOwnerResult extends StatelessWidget {
  const PhoneOwnerResult({
    super.key,
    required this.answer,
    required this.ownerIs,
    required this.knownName,
    this.onAgain,
  });

  final PhoneOwnerAnswer answer;
  final OwnerIs ownerIs;
  final String knownName;
  final VoidCallback? onAgain;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final verdict = answer.nameMatch;
    final String? text;
    if (verdict == null) {
      text = null;
    } else if (ownerIs == OwnerIs.you) {
      text = verdict == 'MATCH'
          ? 'Matches the name on your account.'
          : 'Does not match the name on your account ($knownName). Check that this number is yours.';
    } else {
      text = verdict == 'MATCH'
          ? 'Fits the name you typed.'
          : 'Does not fit the name you typed. Check the number before you continue.';
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
          decoration: BoxDecoration(
            color: tint(p.success, 0.10),
            borderRadius: BorderRadius.circular((p.radius * 0.7).clamp(3.0, 14.0).toDouble()),
            border: Border.all(color: tint(p.success, 0.4)),
          ),
          child: Row(
            children: [
              Icon(Icons.verified, color: p.success),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Registered to', style: TextStyle(fontSize: 11.5, color: p.textMuted, fontWeight: FontWeight.w600)),
                    Text(
                      answer.displayName,
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.textStrong),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      answer.fromStore
                          ? 'M-Pesa hides part of the name to protect its owner. Checked a moment ago.'
                          : 'M-Pesa hides part of the name to protect its owner.',
                      style: TextStyle(fontSize: 11.5, color: p.textMuted),
                    ),
                  ],
                ),
              ),
              if (onAgain != null) IconButton(tooltip: 'Check again', onPressed: onAgain, icon: const Icon(Icons.refresh, size: 20)),
            ],
          ),
        ),
        if (text != null)
          _Note(
            text: text,
            color: verdict == 'MATCH' ? p.success : p.warning,
            icon: verdict == 'MATCH' ? Icons.check_circle_outline : Icons.warning_amber_rounded,
          ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text, required this.color, required this.icon});

  final String text;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tint(color, 0.12),
        borderRadius: BorderRadius.circular((p.radius * 0.7).clamp(3.0, 14.0).toDouble()),
        border: Border.all(color: tint(color, 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(fontSize: 13, height: 1.35, color: p.textStrong))),
        ],
      ),
    );
  }
}
