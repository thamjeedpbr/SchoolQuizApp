// `components/SchoolCascade.vue` - sign-up's school question, asked in the
// order a parent knows the answer: district, then sub district, then the
// schools in it as a list to read.
//
// Nothing is typed until the list has been seen. Only when the school is
// genuinely missing may its name be typed - and the district and sub district
// chosen on the way are kept, which is what still puts the child on those two
// leaderboards.
//
// The page owns the four values (it validates and sends them); this widget only
// keeps them consistent - a new district clears the sub district and school
// beneath it.

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../services/catalog.dart';
import '../../theme/tokens.dart';
import '../ui/english_input.dart';
import '../ui/ui.dart';

/// What the cascade has chosen. [otherName] is non-null exactly when "My
/// school is not in this list" was picked ('' until a name is typed).
class SchoolChoice {
  const SchoolChoice({this.districtId, this.subDistrictId, this.schoolId, this.otherName});

  final int? districtId;
  final int? subDistrictId;
  final int? schoolId;
  final String? otherName;

  bool get notListed => schoolId == null && otherName != null;
}

/// A list longer than this gets a box to narrow it.
const _filterFrom = 8;

class SchoolCascade extends StatefulWidget {
  const SchoolCascade({
    super.key,
    required this.value,
    required this.onChanged,
    this.errors = const {},
    this.fieldKeys = const {},
    this.otherFocus,
  });

  final SchoolChoice value;
  final ValueChanged<SchoolChoice> onChanged;

  /// Keyed `district_id`, `sub_district_id`, `school_id`, `school_name_other`.
  final Map<String, String> errors;

  /// The page's keys for the same four fields, so it can scroll to a problem.
  final Map<String, GlobalKey> fieldKeys;
  final FocusNode? otherFocus;

  @override
  State<SchoolCascade> createState() => _SchoolCascadeState();
}

class _SchoolCascadeState extends State<SchoolCascade> {
  late final Catalog _catalog = context.read<Catalog>();
  late final _other = TextEditingController(text: widget.value.otherName ?? '');
  final _filter = TextEditingController();

  List<UiOption<int>> _districtOptions = [];
  List<UiOption<int>> _subDistrictOptions = [];
  List<School> _schools = [];

  bool _loadingSubDistricts = false;
  bool _loadingSchools = false;
  bool _failed = false;

  /// The latest ids asked for. A lookup is compared against these, not against
  /// [widget.value]: a cached answer can arrive before the page has rebuilt
  /// with the new choice, and would otherwise be thrown away.
  int? _wantDistrict;
  int? _wantSubDistrict;

  /// Whether the list is open. It closes once a choice is made, so the choice
  /// is what the parent sees - a ticked row far down a scrolling box is easy to
  /// lose, and so is the "not in this list" row at its very bottom.
  late bool _browsing = widget.value.schoolId == null && widget.value.otherName == null;

  SchoolChoice get _v => widget.value;

  static List<UiOption<int>> _toOptions(List<GeoOption> rows) => [for (final r in rows) UiOption(r.id, r.nameEn)];

  @override
  void initState() {
    super.initState();
    _loadDistricts();
    if (_v.districtId != null) _loadSubDistricts(_v.districtId!);
    if (_v.subDistrictId != null) _loadSchools(_v.subDistrictId!);
  }

  @override
  void dispose() {
    _other.dispose();
    _filter.dispose();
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

  Future<void> _loadSubDistricts(int districtId) async {
    _wantDistrict = districtId;
    setState(() {
      _subDistrictOptions = [];
      _loadingSubDistricts = true;
    });
    try {
      final rows = await _catalog.subDistricts(districtId);
      if (mounted && _wantDistrict == districtId) setState(() => _subDistrictOptions = _toOptions(rows));
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted && _wantDistrict == districtId) setState(() => _loadingSubDistricts = false);
    }
  }

  Future<void> _loadSchools(int subDistrictId) async {
    _wantSubDistrict = subDistrictId;
    setState(() {
      _schools = [];
      _loadingSchools = true;
      _failed = false;
    });
    try {
      final rows = await _catalog.schoolsIn(subDistrictId);
      if (mounted && _wantSubDistrict == subDistrictId) setState(() => _schools = rows);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted && _wantSubDistrict == subDistrictId) setState(() => _loadingSchools = false);
    }
  }

  void _resetBelow() {
    _other.clear();
    _filter.clear();
    _browsing = true;
  }

  void _setDistrict(int id) {
    if (id == _v.districtId) return;
    setState(_resetBelow);
    _wantSubDistrict = null;
    setState(() => _schools = []);
    widget.onChanged(SchoolChoice(districtId: id));
    _loadSubDistricts(id);
  }

  void _setSubDistrict(int id) {
    if (id == _v.subDistrictId) return;
    setState(_resetBelow);
    widget.onChanged(SchoolChoice(districtId: _v.districtId, subDistrictId: id));
    _loadSchools(id);
  }

  void _pick(School school) {
    setState(() => _browsing = false);
    _other.clear();
    widget.onChanged(SchoolChoice(districtId: _v.districtId, subDistrictId: _v.subDistrictId, schoolId: school.id));
  }

  void _chooseNotListed() {
    setState(() => _browsing = false);
    widget.onChanged(
      SchoolChoice(districtId: _v.districtId, subDistrictId: _v.subDistrictId, otherName: _v.otherName ?? _other.text),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.otherFocus?.requestFocus());
  }

  void _reopen() => setState(() {
    _browsing = true;
    _filter.clear();
  });

  List<School> get _visible {
    final term = _filter.text.trim().toLowerCase();
    if (term.isEmpty) return _schools;
    return _schools
        .where(
          (s) =>
              s.nameEn.toLowerCase().contains(term) ||
              s.code.toLowerCase().contains(term) ||
              (s.place ?? '').toLowerCase().contains(term),
        )
        .toList();
  }

  Widget _keyed(String field, Widget child) => KeyedSubtree(key: widget.fieldKeys[field], child: child);

  @override
  Widget build(BuildContext context) {
    final errors = widget.errors;
    final chosen = _schools.where((s) => s.id == _v.schoolId).firstOrNull;
    const gap = SizedBox(height: 16);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_failed) ...[
          const UiAlert(
            'We could not load the school list. Check your connection and try again.',
            tone: UiAlertTone.warning,
          ),
          gap,
        ],
        _keyed(
          'district_id',
          UiField(
            label: 'District',
            error: errors['district_id'],
            required: true,
            child: UiSelect<int>(
              options: _districtOptions,
              value: _v.districtId,
              invalid: errors['district_id'] != null,
              placeholder: 'Choose a district',
              title: 'District',
              icon: '📍',
              artwork: 'scope-district',
              onChanged: _setDistrict,
            ),
          ),
        ),
        gap,
        _keyed(
          'sub_district_id',
          UiField(
            label: 'Sub district',
            error: errors['sub_district_id'],
            required: true,
            child: UiSelect<int>(
              options: _subDistrictOptions,
              value: _v.subDistrictId,
              invalid: errors['sub_district_id'] != null,
              disabled: _v.districtId == null || _loadingSubDistricts,
              placeholder: _v.districtId == null
                  ? 'Choose a district first'
                  : _loadingSubDistricts
                  ? 'Loading…'
                  : 'Choose a sub district',
              title: 'Sub district',
              icon: '🗺️',
              artwork: 'scope-sub-district',
              onChanged: _setSubDistrict,
            ),
          ),
        ),
        gap,
        _keyed(
          'school_id',
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(text: 'School'),
                      TextSpan(
                        text: ' *',
                        style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.wrong600),
                      ),
                    ],
                  ),
                  style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.ink700),
                ),
              ),
              ..._schoolBody(chosen, errors['school_id']),
            ],
          ),
        ),
        if (_v.subDistrictId != null && _v.notListed) ...[
          gap,
          _keyed(
            'school_name_other',
            UiField(
              label: 'School name',
              error: errors['school_name_other'],
              hint: 'English capital letters. We change small letters for you.',
              required: true,
              child: UiInput(
                controller: _other,
                focusNode: widget.otherFocus,
                english: const EnglishFormatter(capitals: true),
                invalid: errors['school_name_other'] != null,
                placeholder: "Type your school's name",
                textInputAction: TextInputAction.done,
                onChanged: (v) => widget.onChanged(
                  SchoolChoice(districtId: _v.districtId, subDistrictId: _v.subDistrictId, otherName: v),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  List<Widget> _schoolBody(School? chosen, String? error) {
    if (_v.subDistrictId == null) {
      return [
        _note('Choose the district and sub district to see the schools there.', dashed: true),
        if (error != null) _error(error),
      ];
    }
    if (_loadingSchools) return [_note('Loading schools…')];

    if (chosen != null && !_browsing) {
      return [
        _Summary(
          icon: 'scope-school',
          emoji: '🏫',
          title: chosen.nameEn,
          detail: [chosen.code, if (chosen.place != null && chosen.place!.isNotEmpty) chosen.place!].join(' · '),
          action: 'Change',
          onAction: _reopen,
        ),
        // The server can still refuse the choice (a school outside the sub district).
        if (error != null) _error(error),
      ];
    }
    if (_v.notListed && !_browsing) {
      return [
        _Summary(
          emoji: '✏️',
          title: 'Not in the list - type the name below.',
          action: 'Show the list',
          onAction: _reopen,
          pink: true,
        ),
      ];
    }

    final visible = _visible;
    final muted = AppText.body(size: 14, color: AppColors.ink500);
    final showError = error != null && !_v.notListed;

    return [
      if (_schools.length > _filterFrom)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: UiInput(
            controller: _filter,
            english: const EnglishFormatter(),
            placeholder: 'Search this list by name, code or place',
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() {}),
          ),
        ),
      Container(
        constraints: const BoxConstraints(maxHeight: 288),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: showError ? AppColors.wrong500 : AppColors.ink200),
        ),
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          label: 'School',
          child: ListView(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            children: [
              for (final school in visible)
                _ChoiceRow(
                  selected: _v.schoolId == school.id,
                  title: school.nameEn,
                  detail: [
                    school.code,
                    if (school.place != null && school.place!.isNotEmpty) school.place!,
                  ].join(' · '),
                  onTap: () => _pick(school),
                ),
              if (visible.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: AppColors.ink100)),
                  ),
                  child: Text(
                    _schools.isNotEmpty
                        ? 'No school here matches “${_filter.text.trim()}”.'
                        : 'We have no schools listed in this sub district yet.',
                    style: muted,
                  ),
                ),
              // Always last, always there: a missing school must never strand a child here.
              _ChoiceRow(
                selected: _v.notListed,
                title: 'My school is not in this list',
                pink: true,
                last: true,
                onTap: _chooseNotListed,
              ),
            ],
          ),
        ),
      ),
      if (showError) _error(error),
    ];
  }

  Widget _error(String text) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(
      text,
      style: AppText.body(size: 14, weight: FontWeight.w500, color: AppColors.wrong600),
    ),
  );

  Widget _note(String text, {bool dashed = false}) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: dashed ? AppColors.ink50 : AppColors.brand50,
      borderRadius: BorderRadius.circular(16),
      border: dashed ? Border.all(color: AppColors.ink200) : null,
    ),
    child: Text(text, style: AppText.body(size: 14, color: dashed ? AppColors.ink500 : AppColors.ink600)),
  );
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.selected,
    required this.title,
    required this.onTap,
    this.detail,
    this.pink = false,
    this.last = false,
  });

  final bool selected;
  final String title;
  final String? detail;
  final VoidCallback onTap;
  final bool pink;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final accent = pink ? AppColors.pink500 : AppColors.brand600;

    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      child: Material(
        color: selected ? (pink ? AppColors.pink50 : AppColors.brand50) : AppColors.white,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: last
                ? null
                : const BoxDecoration(
                    border: Border(bottom: BorderSide(color: AppColors.ink100)),
                  ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                    size: 20,
                    color: selected ? accent : AppColors.ink400,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.ink800),
                      ),
                      if (detail != null && detail!.isNotEmpty)
                        Text(detail!, style: AppText.body(size: AppText.sm, color: AppColors.ink500)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    this.icon,
    required this.emoji,
    required this.title,
    required this.action,
    required this.onAction,
    this.detail,
    this.pink = false,
  });

  /// Artwork in `assets/icons/`; [emoji] shows if there is none.
  final String? icon;
  final String emoji;
  final String title;
  final String? detail;
  final String action;
  final VoidCallback onAction;
  final bool pink;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
        color: pink ? AppColors.pink50 : AppColors.brand50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: pink ? AppColors.pink200 : AppColors.brand200),
      ),
      child: Row(
        children: [
          icon != null ? UiIcon(icon!, size: 36, fallback: Emoji(emoji, size: 20)) : Emoji(emoji, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.ink800),
                  ),
                  if (detail != null && detail!.isNotEmpty)
                    Text(
                      detail!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.body(size: AppText.sm, color: AppColors.ink500),
                    ),
                ],
              ),
            ),
          ),
          Semantics(
            button: true,
            child: InkWell(
              onTap: onAction,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                child: Text(
                  action,
                  style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.brand700),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
