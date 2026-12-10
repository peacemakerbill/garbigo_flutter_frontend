import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:garbigo_frontend/core/network/service_clients.dart';
import 'package:garbigo_frontend/core/theme/garbigo_palette.dart';
import 'package:garbigo_frontend/core/utils/helpers.dart';
import 'package:garbigo_frontend/core/geo/search_picker.dart';
import 'package:garbigo_frontend/core/widgets/panel.dart';
import 'package:garbigo_frontend/features/maps/map_models.dart';
import 'package:garbigo_frontend/features/maps/place_search_field.dart';
import 'package:garbigo_frontend/features/wallet/currency/currency_rates.dart';
import 'package:garbigo_frontend/features/workspace/data/workspace_api.dart';
import 'package:garbigo_frontend/features/workspace/pages/request_specs.dart';
import 'package:garbigo_frontend/features/workspace/widgets/resource_view.dart';
import 'package:garbigo_frontend/features/workspace/widgets/workspace_ui.dart';

const double _defaultLatitude = -1.2921;
const double _defaultLongitude = 36.8219;

/// The place fields every request, schedule and saved place shares.
class LocationDraft {
  LocationDraft()
      : name = TextEditingController(),
        address = TextEditingController(),
        landmark = TextEditingController(),
        city = TextEditingController(text: 'Nairobi'),
        latitude = TextEditingController(text: _defaultLatitude.toString()),
        longitude = TextEditingController(text: _defaultLongitude.toString());

  final TextEditingController name;
  final TextEditingController address;
  final TextEditingController landmark;
  final TextEditingController city;
  final TextEditingController latitude;
  final TextEditingController longitude;

  void dispose() {
    name.dispose();
    address.dispose();
    landmark.dispose();
    city.dispose();
    latitude.dispose();
    longitude.dispose();
  }

  /// Null when everything is fine, otherwise what to tell the person.
  String? validate() {
    if (name.text.trim().isEmpty) return 'Give the place a name, like "Home".';
    if (address.text.trim().isEmpty) return 'Enter the address.';
    final lat = double.tryParse(latitude.text.trim());
    final lng = double.tryParse(longitude.text.trim());
    if (lat == null || lat < -90 || lat > 90) return 'Latitude must be between -90 and 90.';
    if (lng == null || lng < -180 || lng > 180) return 'Longitude must be between -180 and 180.';
    return null;
  }

  Json toJson() => {
        'locationName': name.text.trim(),
        'address': address.text.trim(),
        if (landmark.text.trim().isNotEmpty) 'landmark': landmark.text.trim(),
        if (city.text.trim().isNotEmpty) 'city': city.text.trim(),
        'latitude': double.parse(latitude.text.trim()),
        'longitude': double.parse(longitude.text.trim()),
      };
}

Future<void> fillFromDevice(LocationDraft draft) async {
  var enabled = await Geolocator.isLocationServiceEnabled();
  if (!enabled) {
    Helpers.showToast('Turn on location services to use your position.', isError: true);
    return;
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied ||
      permission == LocationPermission.deniedForever) {
    Helpers.showToast('Location permission was not granted.', isError: true);
    return;
  }
  final position = await Geolocator.getCurrentPosition();
  draft.latitude.text = position.latitude.toStringAsFixed(6);
  draft.longitude.text = position.longitude.toStringAsFixed(6);
}

class LocationFields extends StatefulWidget {
  const LocationFields({super.key, required this.draft});

  final LocationDraft draft;

  @override
  State<LocationFields> createState() => _LocationFieldsState();
}

class _LocationFieldsState extends State<LocationFields> {
  bool _locating = false;

  Future<void> _useDevice() async {
    setState(() => _locating = true);
    try {
      await fillFromDevice(widget.draft);
    } catch (e) {
      Helpers.showToast('Could not read your position.', isError: true);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  /// Fills the address, city and coordinates from a place found by searching.
  void _usePlace(PlaceInfo place) {
    final d = widget.draft;
    if (d.name.text.trim().isEmpty && place.name.isNotEmpty) d.name.text = place.name;
    d.address.text = place.address.isNotEmpty ? place.address : place.name;
    if (place.city.isNotEmpty) d.city.text = place.city;
    d.latitude.text = place.point.latitude.toStringAsFixed(6);
    d.longitude.text = place.point.longitude.toStringAsFixed(6);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    return Column(
      children: [
        PlaceSearchField(hint: 'Search for the address or place', onPicked: _usePlace),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: d.name,
                decoration: const InputDecoration(labelText: 'Place name'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: d.city,
                decoration: const InputDecoration(labelText: 'City'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: d.address,
          decoration: const InputDecoration(labelText: 'Address'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: d.landmark,
          decoration: const InputDecoration(labelText: 'Landmark (optional)'),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: d.latitude,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(labelText: 'Latitude'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: d.longitude,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(labelText: 'Longitude'),
              ),
            ),
          ],
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _locating ? null : _useDevice,
            icon: _locating
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location),
            label: const Text('Use my current position'),
          ),
        ),
      ],
    );
  }
}

Future<DateTime?> pickDateTime(BuildContext context, DateTime initial) async {
  final date = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime.now(),
    lastDate: DateTime.now().add(const Duration(days: 365)),
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

DateTime _tomorrowMorning() {
  final t = DateTime.now().add(const Duration(days: 1));
  return DateTime(t.year, t.month, t.day, 9);
}

/// Form for asking for a pickup or a septic service.
class NewRequestPage extends ConsumerStatefulWidget {
  const NewRequestPage({super.key, required this.kind, required this.onCreated});

  final RequestKind kind;
  final VoidCallback onCreated;

  @override
  ConsumerState<NewRequestPage> createState() => _NewRequestPageState();
}

class _NewRequestPageState extends ConsumerState<NewRequestPage> {
  final LocationDraft _draft = LocationDraft();
  final TextEditingController _notes = TextEditingController();
  final TextEditingController _access = TextEditingController();
  final TextEditingController _price = TextEditingController();
  final TextEditingController _volume = TextEditingController(text: '3000');
  final TextEditingController _placeLabel = TextEditingController();

  String _waste = 'GENERAL';
  String _urgency = 'STANDARD';

  /// The currency the offered price is typed in. Starts as the person's default currency.
  String? _priceCurrency;
  DateTime _when = _tomorrowMorning();
  bool _useSaved = false;
  bool _savePlace = false;
  bool _submitting = false;
  String? _savedId;
  List<Json> _saved = const [];
  String? _problem;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  @override
  void dispose() {
    _draft.dispose();
    _notes.dispose();
    _access.dispose();
    _price.dispose();
    _volume.dispose();
    _placeLabel.dispose();
    super.dispose();
  }

  Future<void> _loadSaved() async {
    try {
      final body = await sendRequest(
        ref.read(collectionDioProvider),
        'GET',
        '/saved-locations/mine',
      );
      if (!mounted) return;
      setState(() => _saved = extractItems(body));
    } catch (_) {
      // Saved places are a convenience; the form still works without them.
    }
  }

  Future<void> _pickWhen() async {
    final picked = await pickDateTime(context, _when);
    if (picked != null) setState(() => _when = picked);
  }

  Future<void> _submit() async {
    final kind = widget.kind;
    String? problem;
    if (!_useSaved) problem = _draft.validate();
    if (_useSaved && (_savedId == null || _savedId!.isEmpty)) {
      problem = 'Choose one of your saved places.';
    }
    if (problem == null && !_when.isAfter(DateTime.now())) {
      problem = 'Pick a time in the future.';
    }
    final volume = int.tryParse(_volume.text.trim());
    if (problem == null && kind.isSewage && (volume == null || volume <= 0)) {
      problem = 'Enter the tank size in litres.';
    }
    final typedPrice = _price.text.trim().isEmpty ? null : num.tryParse(_price.text.trim());
    if (problem == null && _price.text.trim().isNotEmpty && (typedPrice == null || typedPrice <= 0)) {
      problem = 'Price must be a positive number.';
    }
    // Requests are priced and saved in US dollars, so a price typed in another currency is converted first.
    num? price = typedPrice;
    if (problem == null && typedPrice != null) {
      final currency = _priceCurrency ?? ref.read(preferredCurrencyProvider).value ?? 'USD';
      if (currency != 'USD') {
        final rates = ref.read(currencyRatesProvider).value ?? CurrencyRates.fallback;
        final usd = rates.toUsd(typedPrice.toDouble(), currency);
        if (usd == null) {
          problem = 'There is no exchange rate for $currency right now. Pick US dollars or try again shortly.';
        } else if (usd < 0.01) {
          problem = 'That price is below one US cent.';
        } else {
          price = double.parse(usd.toStringAsFixed(2));
        }
      }
    }
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }

    setState(() {
      _problem = null;
      _submitting = true;
    });
    final dio = ref.read(collectionDioProvider);
    try {
      if (!_useSaved && _savePlace) {
        try {
          await sendRequest(dio, 'POST', '/saved-locations', body: {
            'label': _placeLabel.text.trim().isEmpty
                ? _draft.name.text.trim()
                : _placeLabel.text.trim(),
            'location': _draft.toJson(),
          });
        } catch (_) {
          Helpers.showToast('The request goes ahead, but the place was not saved.', isError: true);
        }
      }
      final body = <String, dynamic>{
        'scheduledAt': _when.toUtc().toIso8601String(),
        if (_useSaved) 'savedLocationId': _savedId else 'location': _draft.toJson(),
        if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
        if (price != null) 'quotedPrice': price,
        if (kind.isSewage) ...{
          'tankVolumeLiters': volume,
          'urgency': _urgency,
          if (_access.text.trim().isNotEmpty) 'accessNotes': _access.text.trim(),
        } else
          'wasteType': _waste,
      };
      await sendRequest(dio, 'POST', '/${kind.path}', body: body);
      Helpers.showToast('${kind.label} requested');
      if (mounted) widget.onCreated();
    } catch (e) {
      if (mounted) setState(() => _problem = failureMessage(e));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final kind = widget.kind;
    final rates = ref.watch(currencyRatesProvider).value ?? CurrencyRates.fallback;
    final priceCurrency = _priceCurrency ?? ref.watch(preferredCurrencyProvider).value ?? 'USD';
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
      children: [
        PanelTitle(
          title: 'Request a ${kind.label.toLowerCase()}',
          subtitle: 'Tell us what and where. You can pick the collector and agree a price afterwards.',
        ),
        const SizedBox(height: 14),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (kind.isSewage) ...[
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _volume,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Tank size (litres)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _urgency,
                        decoration: const InputDecoration(labelText: 'Urgency'),
                        items: const [
                          DropdownMenuItem(value: 'STANDARD', child: Text('Standard')),
                          DropdownMenuItem(value: 'URGENT', child: Text('Urgent')),
                        ],
                        onChanged: (v) => setState(() => _urgency = v ?? 'STANDARD'),
                      ),
                    ),
                  ],
                ),
              ] else
                DropdownButtonFormField<String>(
                  initialValue: _waste,
                  decoration: const InputDecoration(labelText: 'Type of waste'),
                  items: [
                    for (final choice in wasteChoices)
                      DropdownMenuItem(value: choice.value, child: Text(choice.label)),
                  ],
                  onChanged: (v) => setState(() => _waste = v ?? 'GENERAL'),
                ),
              const SizedBox(height: 14),
              InkWell(
                onTap: _pickWhen,
                borderRadius: BorderRadius.circular(p.radius),
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'When'),
                  child: Row(
                    children: [
                      Icon(Icons.event_outlined, color: p.primary, size: 20),
                      const SizedBox(width: 10),
                      Text(
                        formatWhen(_when),
                        style: TextStyle(
                          color: p.textStrong,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SectionLabel(
                'Where',
                trailing: _saved.isEmpty
                    ? null
                    : SegmentedButton<bool>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: false, label: Text('New place')),
                          ButtonSegment(value: true, label: Text('Saved place')),
                        ],
                        selected: {_useSaved},
                        onSelectionChanged: (s) =>
                            setState(() => _useSaved = s.first),
                      ),
              ),
              if (_useSaved)
                PickerField<String>(
                  label: 'Saved place',
                  value: _savedId,
                  items: [
                    for (final place in _saved)
                      PickerItem<String>(
                        value: (place['id'] ?? '').toString(),
                        title: '${place['label'] ?? 'Place'}',
                        subtitle: displayValue(place['location']),
                      ),
                  ],
                  onChanged: (v) => setState(() => _savedId = v),
                )
              else ...[
                LocationFields(draft: _draft),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _savePlace,
                  onChanged: (v) => setState(() => _savePlace = v ?? false),
                  title: const Text('Save this place for next time'),
                ),
                if (_savePlace)
                  TextField(
                    controller: _placeLabel,
                    decoration: const InputDecoration(
                      labelText: 'Label for this place (optional)',
                    ),
                  ),
              ],
              const SizedBox(height: 14),
              if (kind.isSewage) ...[
                TextField(
                  controller: _access,
                  decoration: const InputDecoration(
                    labelText: 'How to get to the tank (optional)',
                  ),
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: _notes,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Notes (optional)'),
              ),
              const SizedBox(height: 10),
              CurrencyAmountField(
                controller: _price,
                currency: priceCurrency,
                rates: rates,
                label: 'Offer a price',
                helper: 'Optional. Requests are priced in US dollars, so the amount is converted when you send it.',
                lead: 'The request will be priced at about',
                onCurrencyChanged: (code) => setState(() => _priceCurrency = code),
              ),
              if (_problem != null) ...[
                const SizedBox(height: 12),
                InfoBanner(
                  message: _problem!,
                  icon: Icons.error_outline,
                  tone: p.danger,
                ),
              ],
              const SizedBox(height: 18),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: _submitting ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: p.primary,
                    foregroundColor: p.onPrimary,
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                  ),
                  icon: _submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send_rounded),
                  label: Text('Request ${kind.label.toLowerCase()}'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

const List<String> _days = [
  'MONDAY',
  'TUESDAY',
  'WEDNESDAY',
  'THURSDAY',
  'FRIDAY',
  'SATURDAY',
  'SUNDAY',
];

/// Dialog for a repeating pickup. Returns true when one was created.
Future<bool> showScheduleDialog(BuildContext context, WidgetRef ref) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (_) => _ScheduleDialog(ref: ref),
  );
  return result ?? false;
}

class _ScheduleDialog extends StatefulWidget {
  const _ScheduleDialog({required this.ref});
  final WidgetRef ref;

  @override
  State<_ScheduleDialog> createState() => _ScheduleDialogState();
}

class _ScheduleDialogState extends State<_ScheduleDialog> {
  final LocationDraft _draft = LocationDraft();
  String _frequency = 'WEEKLY';
  String _day = 'MONDAY';
  TimeOfDay _time = const TimeOfDay(hour: 8, minute: 0);
  final Set<String> _types = {'GENERAL'};
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  String _formatTime() {
    final h = _time.hour.toString().padLeft(2, '0');
    final m = _time.minute.toString().padLeft(2, '0');
    return '$h:$m:00';
  }

  Future<void> _save() async {
    final problem = _types.isEmpty ? 'Pick at least one type of waste.' : _draft.validate();
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await sendRequest(
        widget.ref.read(collectionDioProvider),
        'POST',
        '/schedules',
        body: {
          'frequency': _frequency,
          'dayOfWeek': _day,
          'preferredTime': _formatTime(),
          'wasteTypes': _types.toList(),
          'location': _draft.toJson(),
        },
      );
      Helpers.showToast('Schedule created');
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = failureMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AlertDialog(
      title: const Text('New repeating pickup'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _frequency,
                      decoration: const InputDecoration(labelText: 'How often'),
                      items: const [
                        DropdownMenuItem(value: 'DAILY', child: Text('Daily')),
                        DropdownMenuItem(value: 'WEEKLY', child: Text('Weekly')),
                        DropdownMenuItem(value: 'BIWEEKLY', child: Text('Every two weeks')),
                        DropdownMenuItem(value: 'MONTHLY', child: Text('Monthly')),
                      ],
                      onChanged: (v) => setState(() => _frequency = v ?? 'WEEKLY'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _day,
                      decoration: const InputDecoration(labelText: 'Day'),
                      items: [
                        for (final day in _days)
                          DropdownMenuItem(value: day, child: Text(prettyEnum(day))),
                      ],
                      onChanged: (v) => setState(() => _day = v ?? 'MONDAY'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showTimePicker(context: context, initialTime: _time);
                  if (picked != null) setState(() => _time = picked);
                },
                icon: const Icon(Icons.schedule),
                label: Text('Around ${_time.format(context)}'),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final choice in wasteChoices)
                    FilterChip(
                      label: Text(choice.label),
                      selected: _types.contains(choice.value),
                      onSelected: (on) => setState(() {
                        if (on) {
                          _types.add(choice.value);
                        } else {
                          _types.remove(choice.value);
                        }
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              LocationFields(draft: _draft),
              if (_problem != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_problem!, style: TextStyle(color: p.danger)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          style: FilledButton.styleFrom(
            backgroundColor: p.primary,
            foregroundColor: p.onPrimary,
          ),
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Create'),
        ),
      ],
    );
  }
}

/// Dialog for filing a complaint without starting from a request card.
Future<bool> showComplaintDialog(BuildContext context, WidgetRef ref) async {
  final values = await showPromptDialog(
    context,
    ref,
    title: 'File a complaint',
    fields: const [
      PromptField(
        name: 'collectionRequestId',
        label: 'Which request is this about?',
        kind: PromptKind.choice,
        loader: loadMyRequestChoices,
        inBody: true,
        hint: 'Your requests are listed. Search by date, address, collector name, username or email.',
      ),
      PromptField(
        name: 'category',
        label: 'Category',
        kind: PromptKind.choice,
        inBody: true,
        options: complaintCategoryChoices,
      ),
      PromptField(
        name: 'description',
        label: 'What happened?',
        kind: PromptKind.multiline,
        inBody: true,
      ),
    ],
  );
  if (values == null) return false;
  try {
    await sendRequest(
      ref.read(collectionDioProvider),
      'POST',
      '/complaints',
      body: values,
    );
    Helpers.showToast('Complaint filed');
    return true;
  } catch (e) {
    Helpers.showToast(failureMessage(e), isError: true);
    return false;
  }
}
