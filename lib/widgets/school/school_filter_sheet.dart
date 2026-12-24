// `components/school/SchoolFilterSheet.vue` - browse to a school instead of
// searching: district, then sub-district, then a list you can just read.
//
// The district and sub-district come back with the school on purpose: where a
// parent filters and then finds their school is genuinely missing, those two
// ids are what put a school-less child on the district board.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../services/catalog.dart';
import '../../theme/tokens.dart';
import '../ui/ui.dart';

class SchoolFilterResult {
  const SchoolFilterResult({this.school, this.districtId, this.subDistrictId});
  final School? school;
  final int? districtId;
  final int? subDistrictId;
}

/// Opens the sheet. Null when it was dismissed without a choice.
Future<SchoolFilterResult?> showSchoolFilterSheet(BuildContext context) =>
    showUiSheet<SchoolFilterResult>(context, title: 'Find your school', builder: (_) => const SchoolFilterSheet());

class SchoolFilterSheet extends StatefulWidget {
  const SchoolFilterSheet({super.key});

  @override
  State<SchoolFilterSheet> createState() => _SchoolFilterSheetState();
}

class _SchoolFilterSheetState extends State<SchoolFilterSheet> {
  late final Catalog _catalog = context.read<Catalog>();
  final _term = TextEditingController();
  Timer? _debounce;

  List<UiOption<int>> _districtOptions = [];
  List<UiOption<int>> _subDistrictOptions = [];
  int? _districtId;
  int? _subDistrictId;

  List<School> _results = [];
  bool _loading = false;
  bool _failed = false;

  /// More rows exist than were fetched - say so rather than imply a short list.
  bool _truncated = false;
  int _seq = 0;

  // English, matching the rest of the interface.
  static List<UiOption<int>> _toOptions(List<GeoOption> rows) =>
      [for (final r in rows) UiOption(r.id, r.nameEn)];

  @override
  void initState() {
    super.initState();
    _loadDistricts();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _term.dispose();
    super.dispose();
  }

  Future<void> _loadDistricts() async {
    try {
      final rows = await _catalog.districts();
      if (mounted) setState(() => _districtOptions = _toOptions(rows));
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  // Changing district invalidates the sub-district beneath it.
  Future<void> _setDistrict(int id) async {
    setState(() {
      _districtId = id;
      _subDistrictId = null;
      _subDistrictOptions = [];
    });

    try {
      final rows = await _catalog.subDistricts(id);
      if (mounted && _districtId == id) setState(() => _subDistrictOptions = _toOptions(rows));
    } catch (_) {
      // The sub-district is optional; the list still loads without it.
    }

    await _load();
  }

  /// Nothing is fetched until a district is chosen - otherwise this would ask
  /// for the first page of every school in Kerala the moment it opened.
  Future<void> _load() async {
    if (_districtId == null) {
      setState(() => _results = []);
      return;
    }

    final seq = ++_seq;
    setState(() {
      _loading = true;
      _failed = false;
    });

    try {
      final page = await _catalog.searchSchools(_term.text.trim(), districtId: _districtId, subDistrictId: _subDistrictId);
      if (!mounted || seq != _seq) return;
      setState(() {
        _results = page.items;
        _truncated = page.meta.total > page.items.length;
      });
    } catch (_) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _failed = true;
        _results = [];
      });
    } finally {
      if (mounted && seq == _seq) setState(() => _loading = false);
    }
  }

  void _close(School? school) => Navigator.of(context).pop(
        SchoolFilterResult(school: school, districtId: _districtId, subDistrictId: _subDistrictId),
      );

  @override
  Widget build(BuildContext context) {
    final muted = AppText.body(size: 14, color: AppColors.ink500);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        UiField(
          label: 'District',
          required: true,
          child: UiSelect<int>(
            options: _districtOptions,
            value: _districtId,
            placeholder: 'Choose a district',
            icon: '📍',
            artwork: 'scope-district',
            onChanged: _setDistrict,
          ),
        ),
        if (_districtId != null) ...[
          const SizedBox(height: 12),
          UiField(
            label: 'Sub district',
            hint: 'Optional — narrows the list.',
            child: UiSelect<int>(
              options: _subDistrictOptions,
              value: _subDistrictId,
              placeholder: 'All sub districts',
              icon: '🗺️',
              artwork: 'scope-sub-district',
              onChanged: (id) {
                setState(() => _subDistrictId = id);
                _load();
              },
            ),
          ),
          const SizedBox(height: 12),
          UiField(
            label: 'Search within these',
            child: UiInput(
              controller: _term,
              placeholder: 'School name or code',
              textInputAction: TextInputAction.search,
              onChanged: (_) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 300), _load);
              },
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (_districtId == null)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.brand50, borderRadius: BorderRadius.circular(16)),
            child: Text('Pick a district to see the schools in it.', style: AppText.body(size: 14, color: AppColors.ink600)),
          )
        else if (_loading)
          Text('Loading schools…', style: muted)
        else if (_failed)
          const UiAlert('We could not reach the school list just now.', tone: UiAlertTone.warning)
        else ...[
          if (_results.isNotEmpty)
            Container(
              constraints: const BoxConstraints(maxHeight: 288),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.ink200),
              ),
              clipBehavior: Clip.antiAlias,
              child: ListView.separated(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: _results.length,
                separatorBuilder: (_, _) => const Divider(height: 1, thickness: 1, color: AppColors.ink100),
                itemBuilder: (_, i) {
                  final school = _results[i];
                  return SchoolRow(
                    school: school,
                    detail: [school.code, if (school.subDistrict != null) school.subDistrict!.nameEn].join(' · '),
                    onTap: () => _close(school),
                  );
                },
              ),
            )
          else
            Text('No school here matched. Try a wider sub district, or clear the search.', style: muted),
          if (_truncated)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'Showing the first ${_results.length}. Narrow the sub district or search to see more.',
                style: AppText.body(size: AppText.sm, color: AppColors.ink400),
              ),
            ),
        ],
        const SizedBox(height: 12),
        // As prominent as the list: a child whose school is missing must never
        // be stuck here, and the filters they set are kept.
        UiButton(
          label: 'My school is not here',
          variant: UiButtonVariant.secondary,
          block: true,
          onPressed: () => _close(null),
        ),
      ],
    );
  }
}

/// One school in a result list: name, then code and place.
class SchoolRow extends StatelessWidget {
  const SchoolRow({super.key, required this.school, required this.detail, required this.onTap});
  final School school;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(school.nameEn, style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.ink800)),
            Text(detail, style: AppText.body(size: AppText.sm, color: AppColors.ink500)),
          ],
        ),
      ),
    );
  }
}
