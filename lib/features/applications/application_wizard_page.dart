import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:garbigo_frontend/core/config/app_config.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/geo/phone_country_button.dart';
import 'package:garbigo_frontend/core/geo/search_picker.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/features/admin/admin_data.dart';
import 'package:garbigo_frontend/features/admin/admin_widgets.dart';
import 'package:garbigo_frontend/features/applications/application_kit.dart';
import 'package:garbigo_frontend/features/applications/identity_check_card.dart';
import 'package:garbigo_frontend/features/auth/providers/auth_provider.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:garbigo_frontend/core/widgets/brand_badge.dart';

const List<String> _stepTitles = [
  'About you',
  'Your work',
  'Availability',
  'Experience',
  'Payout and trust',
  'Documents',
  'Identity check',
  'Review and send',
];

const List<IconData> _stepIcons = [
  Icons.person_outline,
  Icons.local_shipping_outlined,
  Icons.calendar_month_outlined,
  Icons.workspace_premium_outlined,
  Icons.account_balance_wallet_outlined,
  Icons.folder_open_outlined,
  Icons.badge_outlined,
  Icons.task_alt_outlined,
];

const Set<String> _docsWithDetails = {'DRIVING_LICENCE', 'INSURANCE_CERTIFICATE', 'WASTE_PERMIT', 'VEHICLE_REGISTRATION'};

String _two(int n) => n.toString().padLeft(2, '0');
String _iso(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

/// The guided application: eight short steps, saved as the person goes, so they can stop and come back any time.
/// It pops with the latest application answer so the page behind it can show it.
class ApplicationWizardPage extends ConsumerStatefulWidget {
  const ApplicationWizardPage({super.key, required this.options, this.initial});

  final Json options;
  final Json? initial;

  @override
  ConsumerState<ApplicationWizardPage> createState() => _ApplicationWizardPageState();
}

class _ApplicationWizardPageState extends ConsumerState<ApplicationWizardPage> {
  final Map<String, TextEditingController> _text = {};
  final Map<String, TextEditingController> _tagInput = {};
  Json? _app;
  int _step = 0;
  bool _busy = false;
  String? _uploading;

  String? _idType;
  String? _country;
  String? _vehicle;
  String? _capacityUnit;
  String? _payoutMethod;
  DateTime? _dob;
  String _shiftStart = '';
  String _shiftEnd = '';
  bool _emergency = false;
  bool _terms = false;
  bool _background = false;
  bool _truth = false;
  final Set<String> _services = {};
  final Set<String> _days = {};
  final List<String> _areas = [];
  final List<String> _languages = [];

  @override
  void initState() {
    super.initState();
    _app = widget.initial;
    _fill(obj(_app?['details']));
    if (_app != null) _step = _resumeStep(_app!);
  }

  /// The first step that still has something open, so a returning applicant lands where the work is.
  int _resumeStep(Json app) {
    const byName = {
      'Personal details': 0,
      'Where you live': 0,
      'Services and vehicle': 1,
      'Availability': 2,
      'Payout': 4,
      'Emergency contact': 4,
      'Documents': 5,
      'Agreements': 7,
    };
    final open = objs(obj(app['progress'])['sections']).where((s) => s['done'] != true).map((s) => byName[text(s['name'])] ?? 0);
    if (open.isNotEmpty) return open.reduce((a, b) => a < b ? a : b);
    final identity = obj(app['identity']);
    final ok = identity['autoCheckAvailable'] != true || const ['CHECK_PASSED', 'MANUAL', 'CONFIRMED'].contains(text(identity['state']));
    return ok ? 7 : 6;
  }

  @override
  void dispose() {
    for (final c in [..._text.values, ..._tagInput.values]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(Json d) {
    _idType = _nonEmpty(d['idType']);
    _country = _nonEmpty(d['countryCode']);
    _vehicle = _nonEmpty(d['vehicleType']);
    _capacityUnit = _nonEmpty(d['capacityUnit']);
    _payoutMethod = _nonEmpty(d['payoutMethod']);
    _dob = DateTime.tryParse(text(d['dateOfBirth']));
    _shiftStart = text(d['shiftStart']);
    _shiftEnd = text(d['shiftEnd']);
    _emergency = d['availableForEmergency'] == true;
    _terms = d['acceptedTerms'] == true;
    _background = d['consentToBackgroundCheck'] == true;
    _truth = d['confirmsInfoIsTrue'] == true;
    _services
      ..clear()
      ..addAll(_strings(d['serviceTypes']));
    _days
      ..clear()
      ..addAll(_strings(d['availableDays']));
    _areas
      ..clear()
      ..addAll(_strings(d['serviceAreas']));
    _languages
      ..clear()
      ..addAll(_strings(d['languages']));
    for (final key in const [
      'idNumber', 'taxId', 'alternatePhone', 'region', 'city', 'postalCode', 'physicalAddress',
      'vehicleRegistration', 'capacityValue', 'maxTravelDistanceKm', 'helpersCount',
      'yearsOfExperience', 'experienceSummary', 'motivation',
      'payoutProvider', 'payoutAccountNumber', 'payoutAccountName',
    ]) {
      final value = d[key];
      _ctl(key).text = value == null ? '' : (value is num && value == value.roundToDouble() ? value.toInt().toString() : value.toString());
    }
    final contact = obj(d['emergencyContact']);
    _ctl('contactName').text = text(contact['name']);
    _ctl('contactRelationship').text = text(contact['relationship']);
    _ctl('contactPhone').text = text(contact['phone']);
    final refs = objs(d['references']);
    for (var i = 0; i < 3; i++) {
      final r = i < refs.length ? refs[i] : <String, dynamic>{};
      _ctl('ref${i}Name').text = text(r['name']);
      _ctl('ref${i}Relationship').text = text(r['relationship']);
      _ctl('ref${i}Phone').text = text(r['phone']);
    }
  }

  String? _nonEmpty(dynamic v) => text(v).isEmpty ? null : text(v);

  List<String> _strings(dynamic v) => v is List ? v.map(text).where((s) => s.isNotEmpty).toList() : <String>[];

  TextEditingController _ctl(String key) => _text.putIfAbsent(key, TextEditingController.new);

  String _val(String key) => _ctl(key).text.trim();

  List<Json> _opts(String key) => objs(widget.options[key]);

  bool get _motorized {
    final v = _opts('vehicleTypes').where((o) => text(o['code']) == _vehicle);
    return v.isNotEmpty && v.first['motorized'] == true;
  }

  Dio _uploadClient() {
    final dio = Dio(BaseOptions(
      baseUrl: AppConfig.baseUrl,
      connectTimeout: AppConfig.connectTimeout,
      receiveTimeout: const Duration(seconds: 90),
      sendTimeout: const Duration(seconds: 90),
    ));
    final token = ref.read(authProvider).token;
    if (token != null && token.isNotEmpty) {
      dio.options.headers['Authorization'] = 'Bearer $token';
    }
    return dio;
  }

  /// The values of the step on screen, ready to send. Empty text is sent as empty so a cleared field is cleared.
  Map<String, dynamic> _bodyForStep(int step) {
    switch (step) {
      case 0:
        return {
          if (_idType != null) 'idType': _idType,
          'idNumber': _val('idNumber'),
          'taxId': _val('taxId'),
          if (_dob != null) 'dateOfBirth': _iso(_dob!),
          'alternatePhone': _val('alternatePhone'),
          if (_country != null) 'countryCode': _country,
          'region': _val('region'),
          'city': _val('city'),
          'postalCode': _val('postalCode'),
          'physicalAddress': _val('physicalAddress'),
        };
      case 1:
        return {
          'serviceTypes': _services.toList(),
          if (_vehicle != null) 'vehicleType': _vehicle,
          'vehicleRegistration': _motorized ? _val('vehicleRegistration') : '',
          if (_val('capacityValue').isNotEmpty) 'capacityValue': double.tryParse(_val('capacityValue')),
          if (_capacityUnit != null) 'capacityUnit': _capacityUnit,
          'serviceAreas': _areas,
          if (_val('maxTravelDistanceKm').isNotEmpty) 'maxTravelDistanceKm': int.tryParse(_val('maxTravelDistanceKm')),
          if (_val('helpersCount').isNotEmpty) 'helpersCount': int.tryParse(_val('helpersCount')),
        };
      case 2:
        return {
          'availableDays': _days.toList(),
          'shiftStart': _shiftStart,
          'shiftEnd': _shiftEnd,
          'availableForEmergency': _emergency,
        };
      case 3:
        return {
          if (_val('yearsOfExperience').isNotEmpty) 'yearsOfExperience': int.tryParse(_val('yearsOfExperience')),
          'experienceSummary': _val('experienceSummary'),
          'languages': _languages,
          'motivation': _val('motivation'),
        };
      case 4:
        return {
          if (_payoutMethod != null) 'payoutMethod': _payoutMethod,
          'payoutProvider': _val('payoutProvider'),
          'payoutAccountNumber': _val('payoutAccountNumber'),
          'payoutAccountName': _val('payoutAccountName'),
          'emergencyContact': {
            'name': _val('contactName'),
            'relationship': _val('contactRelationship'),
            'phone': _val('contactPhone'),
          },
          'references': [
            for (var i = 0; i < 3; i++)
              if (_val('ref${i}Name').isNotEmpty || _val('ref${i}Phone').isNotEmpty)
                {
                  'name': _val('ref${i}Name'),
                  'relationship': _val('ref${i}Relationship'),
                  'phone': _val('ref${i}Phone'),
                },
          ],
        };
      case 7:
        return {'acceptedTerms': _terms, 'consentToBackgroundCheck': _background, 'confirmsInfoIsTrue': _truth};
      default:
        return <String, dynamic>{};
    }
  }

  String? _problemOnStep(int step) {
    switch (step) {
      case 0:
        if (_idType == null) return 'Choose the type of ID you will use.';
        if (_val('idNumber').isEmpty) return 'Add your ID number.';
        if (_dob == null) return 'Add your date of birth.';
        if (_country == null) return 'Choose your country.';
        if (_val('city').isEmpty) return 'Add your city or town.';
        if (_val('physicalAddress').isEmpty) return 'Add your physical address.';
        return null;
      case 1:
        if (_services.isEmpty) return 'Choose at least one service.';
        if (_vehicle == null) return 'Choose the vehicle or equipment you will use.';
        if (_motorized && _val('vehicleRegistration').isEmpty) return 'Add your vehicle registration number.';
        if (_areas.isEmpty) return 'Add at least one area you will serve.';
        return null;
      case 2:
        if (_days.isEmpty) return 'Choose the days you can work.';
        if (_shiftStart.isEmpty || _shiftEnd.isEmpty) return 'Add your start and end time.';
        return null;
      case 3:
        if (_val('yearsOfExperience').isEmpty) return 'Add your years of experience. Enter 0 if you are new.';
        return null;
      case 4:
        if (_payoutMethod == null) return 'Choose how you want to be paid.';
        if (_val('payoutProvider').isEmpty || _val('payoutAccountNumber').isEmpty || _val('payoutAccountName').isEmpty) {
          return 'Fill in the provider, the account number and the name on the account.';
        }
        if (_val('contactName').isEmpty || _val('contactRelationship').isEmpty || _val('contactPhone').isEmpty) {
          return 'Add an emergency contact with name, relationship and phone.';
        }
        return null;
      default:
        return null;
    }
  }

  Future<bool> _save(int step) async {
    final body = _bodyForStep(step);
    if (body.isEmpty) return true;
    setState(() => _busy = true);
    try {
      final reply = await sendRequest(ref.read(rootDioProvider), 'PUT', '/collector-applications/me', body: body);
      if (!mounted) return false;
      setState(() => _app = asJson(reply));
      return true;
    } catch (e) {
      if (mounted) Helpers.showToast(failureMessage(e), isError: true);
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _next() async {
    final problem = _problemOnStep(_step);
    if (problem != null) {
      Helpers.showToast(problem, isError: true);
      return;
    }
    if (_step <= 4 && !await _save(_step)) return;
    if (_step < _stepTitles.length - 1) setState(() => _step += 1);
  }

  void _back() {
    if (_step > 0) setState(() => _step -= 1);
  }

  Future<void> _goTo(int target) async {
    if (target == _step) return;
    if (target > 0 && _app == null && target > _step) {
      Helpers.showToast('Finish this step first. Your answers are saved as you go.', isError: true);
      return;
    }
    if (target > _step && _step <= 4) {
      final problem = _problemOnStep(_step);
      if (problem != null) {
        Helpers.showToast(problem, isError: true);
        return;
      }
      if (!await _save(_step)) return;
    } else if (_step <= 4 && _app != null) {
      await _save(_step);
    }
    if (mounted) setState(() => _step = target);
  }

  Future<void> _exit() async {
    if (_step <= 4 && _problemOnStep(_step) == null) await _save(_step);
    if (mounted) Navigator.of(context).pop(_app);
  }

  Future<void> _submit() async {
    if (!(_terms && _background && _truth)) {
      Helpers.showToast('Please tick all three confirmations first.', isError: true);
      return;
    }
    if (!await _save(7)) return;
    setState(() => _busy = true);
    try {
      final reply = await sendRequest(ref.read(rootDioProvider), 'POST', '/collector-applications/me/submit', body: <String, dynamic>{});
      if (!mounted) return;
      Helpers.showToast('Application sent. We will email you at each step.');
      Navigator.of(context).pop(asJson(reply));
    } catch (e) {
      if (mounted) Helpers.showToast(failureMessage(e), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exit();
      },
      child: Scaffold(
        backgroundColor: p.background,
        appBar: AppBar(
          backgroundColor: p.surface,
          surfaceTintColor: Colors.transparent,
          foregroundColor: p.textStrong,
          elevation: 0,
          leading: IconButton(tooltip: 'Save and close', icon: const Icon(Icons.close), onPressed: _busy ? null : _exit),
          title: Text(
            'Collector application',
            style: TextStyle(fontFamily: p.displayFont, fontWeight: FontWeight.w700, color: p.textStrong),
          ),
          actions: const [
            BrandBadge.appBar(size: 32),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(3),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: (_step + 1) / _stepTitles.length),
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => LinearProgressIndicator(value: v, minHeight: 3, color: p.primary, backgroundColor: p.outline),
            ),
          ),
        ),
        body: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 900;
            final content = Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: KeyedSubtree(key: ValueKey<int>(_step), child: _stepBody(context)),
                        ),
                      ),
                    ),
                  ),
                ),
                _bar(context),
              ],
            );
            if (!wide) {
              return Column(children: [_chips(context), Expanded(child: content)]);
            }
            return Row(
              children: [
                SizedBox(width: 250, child: _rail(context)),
                VerticalDivider(width: 1, color: p.outline),
                Expanded(child: content),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _rail(BuildContext context) {
    final p = context.palette;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        for (var i = 0; i < _stepTitles.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Material(
              color: i == _step ? p.primarySoft : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: _busy ? null : () => _goTo(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  child: Row(
                    children: [
                      Icon(i < _step ? Icons.check_circle : _stepIcons[i], size: 20, color: i <= _step ? p.primary : p.textMuted),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _stepTitles[i],
                          style: TextStyle(
                            color: i == _step ? p.textStrong : p.textMuted,
                            fontWeight: i == _step ? FontWeight.w800 : FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _chips(BuildContext context) {
    final p = context.palette;
    return Container(
      height: 52,
      color: p.surface,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: _stepTitles.length,
        separatorBuilder: (context, index) => const SizedBox(width: 6),
        itemBuilder: (context, i) => ChoiceChip(
          avatar: Icon(i < _step ? Icons.check_circle : _stepIcons[i], size: 16, color: i == _step ? p.primary : p.textMuted),
          label: Text('${i + 1}. ${_stepTitles[i]}'),
          selected: i == _step,
          showCheckmark: false,
          onSelected: _busy ? null : (_) => _goTo(i),
          selectedColor: p.primarySoft,
          backgroundColor: p.surface,
          side: BorderSide(color: i == _step ? p.primary : p.outline),
          labelStyle: TextStyle(color: i == _step ? p.primary : p.textMuted, fontWeight: i == _step ? FontWeight.w700 : FontWeight.w500, fontSize: 12.5),
        ),
      ),
    );
  }

  Widget _bar(BuildContext context) {
    final p = context.palette;
    final last = _step == _stepTitles.length - 1;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(color: p.surface, border: Border(top: BorderSide(color: p.outline))),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Row(
              children: [
                if (_step > 0) OutlinedButton(onPressed: _busy ? null : _back, child: const Text('Back')),
                const Spacer(),
                Text('Step ${_step + 1} of ${_stepTitles.length}', style: TextStyle(color: p.textMuted, fontSize: 12.5)),
                const Spacer(),
                if (last)
                  FilledButton.icon(
                    onPressed: _busy ? null : _submit,
                    icon: _busy
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.send_outlined, size: 18),
                    label: const Text('Send application'),
                  )
                else
                  FilledButton(
                    onPressed: _busy ? null : _next,
                    child: _busy
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(_step >= 4 ? 'Continue' : 'Save and continue'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _stepBody(BuildContext context) {
    final p = context.palette;
    final children = switch (_step) {
      0 => _aboutYou(context),
      1 => _work(context),
      2 => _availability(context),
      3 => _experience(context),
      4 => _payout(context),
      5 => _documents(context),
      6 => _identity(context),
      _ => _review(context),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(_stepIcons[_step], color: p.primary, size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _stepTitles[_step],
                style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.4),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ...children,
      ],
    );
  }

  Widget _gap([double h = 14]) => SizedBox(height: h);

  Widget _field(
    String key,
    String label, {
    String? helper,
    int maxLines = 1,
    int? maxLength,
    TextInputType? keyboard,
    TextCapitalization caps = TextCapitalization.none,
    bool compactPhone = false,
  }) {
    final controller = _ctl(key);
    return TextField(
      controller: controller,
      maxLines: maxLines,
      maxLength: maxLength,
      keyboardType: keyboard,
      textCapitalization: caps,
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        helperMaxLines: 3,
        prefixIcon: keyboard == TextInputType.phone ? PhoneCountryButton(controller: controller, compact: compactPhone) : null,
      ),
    );
  }

  Widget _drop({
    required String label,
    required String? value,
    required List<Json> items,
    required ValueChanged<String?> onChanged,
    String? helper,
    bool flags = false,
  }) {
    final safe = items.any((o) => text(o['code']) == value) ? value : null;
    if (flags || items.length > 8) {
      return PickerField<String>(
        label: label,
        value: safe,
        helper: helper,
        items: [
          for (final o in items)
            flags
                ? flaggedCountryItem(text(o['code']), text(o['label']))
                : PickerItem<String>(value: text(o['code']), title: text(o['label'])),
        ],
        onChanged: (v) => onChanged(v),
      );
    }
    return DropdownButtonFormField<String>(
      key: ValueKey('$label-$safe'),
      initialValue: safe,
      isExpanded: true,
      decoration: InputDecoration(labelText: label, helperText: helper, helperMaxLines: 3),
      items: [
        for (final o in items) DropdownMenuItem(value: text(o['code']), child: Text(text(o['label']), overflow: TextOverflow.ellipsis)),
      ],
      onChanged: onChanged,
    );
  }

  Widget _multi(String label, List<Json> items, Set<String> selected, {int? max, String? helper}) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700)),
        if (helper != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(helper, style: TextStyle(color: p.textMuted, fontSize: 12.5))),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in items)
              FilterChip(
                label: Text(text(o['label'])),
                selected: selected.contains(text(o['code'])),
                showCheckmark: true,
                onSelected: (on) => setState(() {
                  final code = text(o['code']);
                  if (on) {
                    if (max != null && selected.length >= max) {
                      Helpers.showToast('You can choose up to $max.', isError: true);
                      return;
                    }
                    selected.add(code);
                  } else {
                    selected.remove(code);
                  }
                }),
              ),
          ],
        ),
      ],
    );
  }

  Widget _tags(String key, String label, List<String> values, {required int max, String? hint}) {
    final p = context.palette;
    final input = _tagInput.putIfAbsent(key, TextEditingController.new);
    void add() {
      final v = input.text.trim();
      if (v.isEmpty) return;
      if (values.length >= max) {
        Helpers.showToast('You can add up to $max.', isError: true);
        return;
      }
      if (!values.any((e) => e.toLowerCase() == v.toLowerCase())) setState(() => values.add(v));
      input.clear();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        if (values.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final v in values) InputChip(label: Text(v), onDeleted: () => setState(() => values.remove(v))),
              ],
            ),
          ),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: input,
                maxLength: 60,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => add(),
                decoration: InputDecoration(hintText: hint, counterText: ''),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(onPressed: add, child: const Text('Add')),
          ],
        ),
      ],
    );
  }

  Widget _hint(String message, {IconData icon = Icons.info_outline, Color? tone}) => InfoBanner(message: message, icon: icon, tone: tone);

  List<Widget> _aboutYou(BuildContext context) {
    final p = context.palette;
    final countries = [
      for (final c in _opts('countries')) {'code': c['code'], 'label': c['name']},
    ];
    return [
      _hint('Use the details on your ID document. We match them with your profile name, so make sure your first and last name there are correct.'),
      _gap(),
      _drop(
        label: 'Type of ID you will use',
        value: _idType,
        items: _opts('idTypes'),
        onChanged: (v) => setState(() => _idType = v),
        helper: 'National ID, passport, driving licence or residence permit all work.',
      ),
      _gap(),
      _field('idNumber', 'ID number', helper: 'Exactly as printed on the document.', maxLength: 40, caps: TextCapitalization.characters),
      _gap(4),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () async {
                final now = DateTime.now();
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _dob ?? DateTime(now.year - 30, now.month, now.day),
                  firstDate: DateTime(1920),
                  lastDate: DateTime(now.year - 16, now.month, now.day),
                  helpText: 'Date of birth',
                );
                if (picked != null) setState(() => _dob = picked);
              },
              icon: const Icon(Icons.cake_outlined, size: 18),
              label: Text(_dob == null ? 'Date of birth' : 'Born ${_iso(_dob!)}'),
            ),
          ),
        ],
      ),
      _gap(),
      _field('taxId', 'Tax ID (optional)', maxLength: 30),
      _gap(4),
      _field('alternatePhone', 'Another phone number (optional)', keyboard: TextInputType.phone, helper: 'Pick the country code, then type the number.'),
      _gap(18),
      Text('Where you live', style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 17, fontWeight: FontWeight.w700)),
      _gap(10),
      _drop(label: 'Country', value: _country, items: countries, flags: true, onChanged: (v) => setState(() => _country = v)),
      _gap(),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _field('region', 'State, province or region', maxLength: 80)),
          const SizedBox(width: 12),
          Expanded(child: _field('city', 'City or town', maxLength: 80)),
        ],
      ),
      _gap(4),
      _field('postalCode', 'Postal code (optional)', maxLength: 20),
      _gap(4),
      _field('physicalAddress', 'Physical address', maxLines: 2, maxLength: 200),
    ];
  }

  List<Widget> _work(BuildContext context) {
    return [
      _multi('Services you will offer', _opts('serviceTypes'), _services, max: 5, helper: 'Choose up to five.'),
      _gap(18),
      _drop(
        label: 'Vehicle or equipment',
        value: _vehicle,
        items: [for (final v in _opts('vehicleTypes')) {'code': v['code'], 'label': v['label']}],
        onChanged: (v) => setState(() => _vehicle = v),
      ),
      if (_motorized) ...[
        _gap(),
        _field('vehicleRegistration', 'Vehicle registration number', helper: 'Exactly as on the number plate.', maxLength: 16, caps: TextCapitalization.characters),
      ],
      _gap(4),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _field('capacityValue', 'Capacity (optional)', keyboard: const TextInputType.numberWithOptions(decimal: true))),
          const SizedBox(width: 12),
          Expanded(child: _drop(label: 'Unit', value: _capacityUnit, items: _opts('capacityUnits'), onChanged: (v) => setState(() => _capacityUnit = v))),
        ],
      ),
      _gap(18),
      _tags('areas', 'Areas you will serve', _areas, max: 10, hint: 'A neighbourhood, district or town. Press Add.'),
      _gap(),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _field('maxTravelDistanceKm', 'Farthest you will travel (km)', keyboard: TextInputType.number)),
          const SizedBox(width: 12),
          Expanded(child: _field('helpersCount', 'Helpers with you', keyboard: TextInputType.number)),
        ],
      ),
    ];
  }

  Future<void> _pickTime(bool start) async {
    final current = start ? _shiftStart : _shiftEnd;
    final parts = current.split(':');
    final initial = parts.length == 2
        ? TimeOfDay(hour: int.tryParse(parts[0]) ?? 8, minute: int.tryParse(parts[1]) ?? 0)
        : TimeOfDay(hour: start ? 7 : 17, minute: 0);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    setState(() {
      final value = '${_two(picked.hour)}:${_two(picked.minute)}';
      if (start) {
        _shiftStart = value;
      } else {
        _shiftEnd = value;
      }
    });
  }

  List<Widget> _availability(BuildContext context) {
    final p = context.palette;
    return [
      _multi('Days you can work', _opts('daysOfWeek'), _days),
      _gap(18),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _pickTime(true),
              icon: const Icon(Icons.wb_twilight, size: 18),
              label: Text(_shiftStart.isEmpty ? 'Start time' : 'From $_shiftStart'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _pickTime(false),
              icon: const Icon(Icons.nights_stay_outlined, size: 18),
              label: Text(_shiftEnd.isEmpty ? 'End time' : 'Until $_shiftEnd'),
            ),
          ),
        ],
      ),
      _gap(8),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: _emergency,
        onChanged: (v) => setState(() => _emergency = v),
        title: Text('Available for urgent requests', style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w700)),
        subtitle: Text('We may offer you jobs outside your usual hours.', style: TextStyle(color: p.textMuted)),
      ),
    ];
  }

  List<Widget> _experience(BuildContext context) {
    return [
      _field('yearsOfExperience', 'Years of experience', keyboard: TextInputType.number, helper: 'Enter 0 if you are new. Everyone is welcome to apply.'),
      _gap(4),
      _field('experienceSummary', 'Tell us about your experience (optional)', maxLines: 4, maxLength: 1000),
      _gap(8),
      _tags('languages', 'Languages you speak', _languages, max: 8, hint: 'For example English. Press Add.'),
      _gap(),
      _field('motivation', 'Why do you want to be a collector? (optional)', maxLines: 4, maxLength: 1000),
    ];
  }

  List<Widget> _payout(BuildContext context) {
    final p = context.palette;
    return [
      _hint('Your payout details stay private. Only the finance team can see them.', icon: Icons.lock_outline),
      _gap(),
      _drop(label: 'How do you want to be paid?', value: _payoutMethod, items: _opts('payoutMethods'), onChanged: (v) => setState(() => _payoutMethod = v)),
      _gap(),
      _field('payoutProvider', 'Bank, wallet or mobile money provider', maxLength: 80),
      _gap(4),
      _field('payoutAccountNumber', 'Account or mobile money number', maxLength: 40, keyboard: TextInputType.text),
      _gap(4),
      _field('payoutAccountName', 'Name on the account', maxLength: 80),
      _gap(18),
      Text('Emergency contact', style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 17, fontWeight: FontWeight.w700)),
      _gap(10),
      _field('contactName', 'Full name', maxLength: 80),
      _gap(4),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _field('contactRelationship', 'Relationship', maxLength: 40)),
          const SizedBox(width: 12),
          Expanded(child: _field('contactPhone', 'Phone', keyboard: TextInputType.phone, compactPhone: true)),
        ],
      ),
      _gap(18),
      Text('References (optional)', style: TextStyle(color: p.textStrong, fontFamily: p.displayFont, fontSize: 17, fontWeight: FontWeight.w700)),
      Text('People who can speak about your work. Up to three.', style: TextStyle(color: p.textMuted, fontSize: 12.5)),
      _gap(10),
      for (var i = 0; i < 3; i++) ...[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: _field('ref${i}Name', 'Name', maxLength: 80)),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: _field('ref${i}Relationship', 'Relationship', maxLength: 60)),
            const SizedBox(width: 8),
            Expanded(flex: 3, child: _field('ref${i}Phone', 'Phone', keyboard: TextInputType.phone, compactPhone: true)),
          ],
        ),
        _gap(4),
      ],
    ];
  }

  Future<({String? number, DateTime? expiry})?> _askDocDetails(String label) async {
    final number = TextEditingController();
    DateTime? expiry;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setInner) => AlertDialog(
          backgroundColor: ctx.palette.surface,
          surfaceTintColor: Colors.transparent,
          title: Text(label),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: number, maxLength: 40, decoration: const InputDecoration(labelText: 'Document number (optional)')),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: DateTime.now().add(const Duration(days: 365)),
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365 * 30)),
                    helpText: 'Expiry date',
                  );
                  if (picked != null) setInner(() => expiry = picked);
                },
                icon: const Icon(Icons.event_outlined, size: 18),
                label: Text(expiry == null ? 'Expiry date (optional)' : 'Expires ${_iso(expiry!)}'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Choose file')),
          ],
        ),
      ),
    );
    final typed = number.text.trim();
    number.dispose();
    if (ok != true) return null;
    return (number: typed.isEmpty ? null : typed, expiry: expiry);
  }

  Future<void> _upload(Json requirement, {required bool camera}) async {
    final type = text(requirement['type']);
    final label = text(requirement['label']);
    final imagesOnly = type == 'ID_FRONT' || type == 'ID_BACK' || type == 'PASSPORT_PHOTO';
    String? number;
    DateTime? expiry;
    if (_docsWithDetails.contains(type)) {
      final details = await _askDocDetails(label);
      if (details == null) return;
      number = details.number;
      expiry = details.expiry;
    }
    final picked = camera ? await pickFromCamera() : await pickFromFiles(imagesOnly: imagesOnly);
    if (picked == null || !mounted) return;
    setState(() => _uploading = type);
    try {
      final form = FormData.fromMap({
        'type': type,
        if (number != null) 'documentNumber': number,
        if (expiry != null) 'expiryDate': _iso(expiry),
        'file': MultipartFile.fromBytes(picked.bytes, filename: picked.name),
      });
      final reply = await _uploadClient().post<dynamic>('/collector-applications/me/documents', data: form);
      if (!mounted) return;
      setState(() => _app = asJson(reply.data));
      Helpers.showToast('$label added.');
    } catch (e) {
      if (mounted) Helpers.showToast(failureMessage(e), isError: true);
    } finally {
      if (mounted) setState(() => _uploading = null);
    }
  }

  Future<void> _removeDoc(Json doc) async {
    setState(() => _busy = true);
    try {
      final reply = await sendRequest(ref.read(rootDioProvider), 'DELETE', '/collector-applications/me/documents/${doc['id']}');
      if (!mounted) return;
      setState(() => _app = asJson(reply));
    } catch (e) {
      if (mounted) Helpers.showToast(failureMessage(e), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<Widget> _documents(BuildContext context) {
    final p = context.palette;
    if (_app == null) {
      return [_hint('Finish the first steps and your answers are saved. Then you can add your documents here.', tone: p.warning)];
    }
    final requirements = objs(_app!['requirements']);
    final docs = objs(_app!['documents']);
    final limit = obj(widget.options['uploadLimits']);
    return [
      _hint('Pictures must be sharp, show all four corners and be easy to read. ${text(limit['acceptedFormats']).isEmpty ? '' : 'Accepted: ${text(limit['acceptedFormats'])}.'}'),
      _gap(),
      for (final r in requirements) ...[
        _requirementCard(context, r, docs.where((d) => text(d['type']) == text(r['type'])).toList()),
        _gap(10),
      ],
    ];
  }

  Widget _requirementCard(BuildContext context, Json r, List<Json> have) {
    final p = context.palette;
    final type = text(r['type']);
    final imagesOnly = type == 'ID_FRONT' || type == 'ID_BACK' || type == 'PASSPORT_PHOTO';
    final busy = _uploading == type;
    final canAdd = r['multiple'] == true || have.isEmpty || have.every((d) => text(d['reviewStatus']) != 'VERIFIED');
    return Panel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(text(r['label']), style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w800, fontSize: 15))),
              Pill(r['required'] == true ? 'Required' : 'Optional', color: r['required'] == true ? p.primary : p.textMuted),
            ],
          ),
          const SizedBox(height: 4),
          Text(text(r['description']), style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.4)),
          if (text(r['tip']).isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lightbulb_outline, size: 15, color: p.tertiary),
                  const SizedBox(width: 6),
                  Expanded(child: Text(text(r['tip']), style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.4))),
                ],
              ),
            ),
          for (final d in have) ...[
            const SizedBox(height: 10),
            _uploaded(context, d),
          ],
          if (canAdd) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (cameraAvailable)
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => _upload(r, camera: true),
                    icon: const Icon(Icons.photo_camera_outlined, size: 18),
                    label: const Text('Take a photo'),
                  ),
                OutlinedButton.icon(
                  onPressed: busy ? null : () => _upload(r, camera: false),
                  icon: busy
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.upload_file_outlined, size: 18),
                  label: Text(have.isEmpty ? (imagesOnly ? 'Choose a picture' : 'Choose a file') : 'Replace'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _uploaded(BuildContext context, Json d) {
    final p = context.palette;
    final review = text(d['reviewStatus']);
    final tone = review == 'VERIFIED' ? p.success : (review == 'REJECTED' ? p.danger : p.warning);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isImageDoc(d)) AuthImage(path: text(d['fileUrl']), height: 150, title: text(d['typeLabel'])),
        const SizedBox(height: 6),
        Row(
          children: [
            Icon(isImageDoc(d) ? Icons.image_outlined : Icons.picture_as_pdf_outlined, size: 18, color: p.textMuted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '${text(d['fileName'])}, ${text(d['sizeLabel'])}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: p.textMuted, fontSize: 12.5),
              ),
            ),
            Pill(text(d['reviewStatusLabel']), color: tone),
            if (review != 'VERIFIED')
              IconButton(
                tooltip: 'Remove',
                visualDensity: VisualDensity.compact,
                onPressed: _busy ? null : () => _removeDoc(d),
                icon: Icon(Icons.delete_outline, size: 20, color: p.textMuted),
              ),
          ],
        ),
        if (text(d['reviewNote']).isNotEmpty) Text(text(d['reviewNote']), style: TextStyle(color: p.danger, fontSize: 12.5)),
      ],
    );
  }

  List<Widget> _identity(BuildContext context) {
    final p = context.palette;
    if (_app == null) {
      return [_hint('Finish the first steps and add your ID pictures, then come back here.', tone: p.warning)];
    }
    return [
      _hint('This checks that your ID pictures are clear, not edited, not expired, and match your profile name. The pictures are not kept by the check. A team member still confirms your identity after you send.'),
      _gap(),
      IdentityCheckCard(app: _app!, editable: true, onChanged: (a) => setState(() => _app = a)),
    ];
  }

  List<Widget> _review(BuildContext context) {
    final p = context.palette;
    final app = _app;
    if (app == null) {
      return [_hint('Finish the earlier steps first.', tone: p.warning)];
    }
    final progress = obj(app['progress']);
    final missing = (progress['missing'] is List) ? (progress['missing'] as List).map(text).where((s) => s.isNotEmpty).toList() : <String>[];
    final identityOk = !(obj(app['identity'])['autoCheckAvailable'] == true) ||
        const ['CHECK_PASSED', 'MANUAL', 'CONFIRMED'].contains(text(obj(app['identity'])['state']));
    return [
      Panel(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            ProgressRing(percent: asInt(progress['percent']), label: 'ready'),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    missing.isEmpty && identityOk ? 'Everything is in place.' : 'A few things are still open.',
                    style: TextStyle(color: p.textStrong, fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                  const SizedBox(height: 6),
                  for (final m in missing.take(6))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 1),
                      child: Text('- $m', style: TextStyle(color: p.textMuted, fontSize: 12.5)),
                    ),
                  if (!identityOk)
                    Text('- Check your identity document', style: TextStyle(color: p.textMuted, fontSize: 12.5)),
                ],
              ),
            ),
          ],
        ),
      ),
      _gap(),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final s in objs(progress['sections'])) Pill(text(s['name']), color: s['done'] == true ? p.success : p.warning),
        ],
      ),
      _gap(18),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _terms,
        onChanged: (v) => setState(() => _terms = v ?? false),
        title: const Text('I accept the terms and conditions for collectors.'),
      ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _background,
        onChanged: (v) => setState(() => _background = v ?? false),
        title: const Text('I agree to a background check.'),
      ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _truth,
        onChanged: (v) => setState(() => _truth = v ?? false),
        title: const Text('Everything I wrote and uploaded is true.'),
      ),
      _gap(8),
      Text(
        'After you send, you cannot change the application until a team member asks you to. You can follow every step on the Become a collector page.',
        style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.4),
      ),
    ];
  }
}
