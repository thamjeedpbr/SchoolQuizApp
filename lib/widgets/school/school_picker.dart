// `components/school/SchoolPicker.vue` - find a school by name or official code.
//
// The master list runs to thousands of rows, so this searches the server rather
// than loading a dropdown. Typing is debounced and a short term is ignored.
// School is optional: "my school is not listed" is as prominent as the search,
// because a child whose school is missing must never be stuck on a form.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../services/catalog.dart';
import '../../theme/tokens.dart';
import '../app/app_shell.dart';
import '../ui/english_input.dart';
import '../ui/ui.dart';
import 'school_filter_sheet.dart';

class SchoolPicker extends StatefulWidget {
  const SchoolPicker({
    super.key,
    required this.value,
    required this.otherName,
    this.selected,
    required this.onChanged,
    required this.onOtherNameChanged,
    this.onDistrictChanged,
    this.onSubDistrictChanged,
    this.invalid = false,
    this.capitals = false,
  });

  final int? value;
  final String? otherName;

  /// The school already on the record, when editing. Without it the picker
  /// shows an empty search for a child who has a school, and saving would
  /// silently drop it - removing them from four leaderboards.
  final School? selected;

  final ValueChanged<int?> onChanged;
  final ValueChanged<String?> onOtherNameChanged;

  /// Where the parent browsed to - reported even when no school was picked.
  final ValueChanged<int?>? onDistrictChanged;
  final ValueChanged<int?>? onSubDistrictChanged;
  final bool invalid;

  /// Sign-up only: what is typed here is kept to English capitals.
  final bool capitals;

  @override
  State<SchoolPicker> createState() => _SchoolPickerState();
}

class _SchoolPickerState extends State<SchoolPicker> {
  late final Catalog _catalog = context.read<Catalog>();
  final _term = TextEditingController();
  late final _other = TextEditingController(text: widget.otherName ?? '');
  Timer? _debounce;

  String _debounced = '';
  List<School> _results = [];
  late School? _selected = widget.selected;

  // Typing a name is only the starting mode when neither is set.
  late bool _manual = widget.otherName != null && widget.value == null;
  bool _searching = false;
  bool _failed = false;
  int _seq = 0;

  @override
  void didUpdateWidget(SchoolPicker old) {
    super.didUpdateWidget(old);
    // The parent may load the student after this mounts.
    if (widget.selected != null && _selected == null && old.selected == null) {
      setState(() => _selected = widget.selected);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _term.dispose();
    _other.dispose();
    super.dispose();
  }

  void _onTerm(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(value));
  }

  Future<void> _search(String value) async {
    final seq = ++_seq;
    setState(() => _debounced = value);

    if (value.trim().length < 3) {
      setState(() {
        _results = [];
        _searching = false;
      });
      return;
    }

    setState(() {
      _searching = true;
      _failed = false;
    });

    try {
      final page = await _catalog.searchSchools(value.trim());
      if (!mounted || seq != _seq) return;
      setState(() => _results = page.items);
    } catch (_) {
      // Optional field: a failed lookup offers the manual box, never blocks.
      if (!mounted || seq != _seq) return;
      setState(() {
        _failed = true;
        _results = [];
      });
    } finally {
      if (mounted && seq == _seq) setState(() => _searching = false);
    }
  }

  void _choose(School school) {
    _debounce?.cancel();
    _seq++;
    setState(() {
      _selected = school;
      _term.clear();
      _debounced = '';
      _results = [];
      _searching = false;
    });
    widget.onChanged(school.id);
    widget.onOtherNameChanged(null);
  }

  void _clearChoice() {
    setState(() => _selected = null);
    widget.onChanged(null);
  }

  void _toggleManual() {
    setState(() => _manual = !_manual);
    if (_manual) {
      _clearChoice();
    } else {
      _other.clear();
      widget.onOtherNameChanged(null);
    }
  }

  Future<void> _openSheet() async {
    FocusScope.of(context).unfocus();
    final result = await showSchoolFilterSheet(context);
    if (result == null || !mounted) return;

    widget.onDistrictChanged?.call(result.districtId);
    widget.onSubDistrictChanged?.call(result.subDistrictId);

    if (result.school != null) {
      _choose(result.school!);
      setState(() => _manual = false);
      return;
    }

    // No school in that district: fall through to typing the name, with the
    // district already recorded.
    _clearChoice();
    setState(() => _manual = true);
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppText.body(size: 14, color: AppColors.ink500);
    final selected = _selected;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (selected != null)
          _SelectedSchool(school: selected, onChange: _clearChoice)
        else if (_manual)
          UiInput(
            controller: _other,
            english: widget.capitals ? const EnglishFormatter(capitals: true) : null,
            invalid: widget.invalid,
            placeholder: "Type your school's name",
            textInputAction: TextInputAction.done,
            onChanged: (v) => widget.onOtherNameChanged(v.isEmpty ? null : v),
          )
        else ...[
          Row(
            children: [
              Expanded(
                child: UiInput(
                  controller: _term,
                  english: widget.capitals ? const EnglishFormatter(capitals: true) : null,
                  invalid: widget.invalid,
                  placeholder: 'Search by school name or code',
                  textInputAction: TextInputAction.search,
                  onChanged: _onTerm,
                ),
              ),
              const SizedBox(width: 8),
              // Browse instead of search, for a parent who only knows the district.
              Semantics(
                button: true,
                label: 'Find your school by district',
                child: Material(
                  color: AppColors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: AppColors.ink200),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: _openSheet,
                    child: const SizedBox(
                      width: 48,
                      height: 48,
                      child: Center(
                        child: PathIcon('M3 5h18M6 12h12M10 19h4', size: 20, strokeWidth: 2.2, color: AppColors.brand600),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_searching)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text('Searching…', style: muted))
          else if (_failed)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: UiAlert('We could not reach the school list. You can type the name instead.', tone: UiAlertTone.warning),
            )
          else if (_results.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 8),
              constraints: const BoxConstraints(maxHeight: 224),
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
                    detail: [school.code, if (school.district != null) school.district!.nameEn].join(' · '),
                    onTap: () => _choose(school),
                  );
                },
              ),
            )
          else if (_debounced.trim().length >= 3)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('No school matched “$_debounced”.', style: muted),
            ),
        ],
        const SizedBox(height: 4),
        Wrap(
          spacing: 16,
          children: [
            _TextAction(_manual ? 'Search the school list instead' : 'My school is not in the list', _toggleManual),
            _TextAction('Browse by district', _openSheet),
          ],
        ),
      ],
    );
  }
}

class _SelectedSchool extends StatelessWidget {
  const _SelectedSchool({required this.school, required this.onChange});
  final School school;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
        color: AppColors.brand50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.brand200),
      ),
      child: Row(
        children: [
          const UiIcon('scope-school', size: 36, fallback: Emoji('🏫', size: 20)),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    school.nameEn,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.ink800),
                  ),
                  Text(
                    [school.code, if (school.district != null) school.district!.nameEn].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(size: AppText.sm, color: AppColors.ink500),
                  ),
                ],
              ),
            ),
          ),
          _TextAction('Change', onChange, bold: true),
        ],
      ),
    );
  }
}

class _TextAction extends StatelessWidget {
  const _TextAction(this.label, this.onTap, {this.bold = false});
  final String label;
  final VoidCallback onTap;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          child: Text(
            label,
            style: AppText.body(size: 14, weight: bold ? FontWeight.w700 : FontWeight.w600, color: AppColors.brand700),
          ),
        ),
      ),
    );
  }
}
