import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../l10n/strings.dart';
import '../services/backup_service.dart';
import '../services/local_store.dart';
import '../services/money_format.dart';
import '../theme.dart';
import '../widgets/flux.dart';

class SettingsScreen extends StatefulWidget {
  final Map<String, dynamic> userData;
  final VoidCallback onProfileUpdated;

  const SettingsScreen({
    super.key,
    required this.userData,
    required this.onProfileUpdated,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _salaryController;
  late TextEditingController _symbolController;
  late TextEditingController _budgetController;

  Uint8List? _newImageBytes;
  Uint8List? _currentImageBytes;
  CurrencyPosition _position = MoneyFormat.position;
  bool _isLoading = false;
  bool _hasPin = false;
  bool _backupBusy = false;

  @override
  void initState() {
    super.initState();
    _currentImageBytes = LocalStore.decodeImage(
      widget.userData['profilePicture'] as String?,
    );
    _nameController = TextEditingController(
      text: widget.userData['username'] ?? '',
    );
    _salaryController = TextEditingController(
      text: _trimNumber(widget.userData['salary']),
    );
    _symbolController = TextEditingController(text: MoneyFormat.symbol);
    _budgetController = TextEditingController();

    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final budget = await LocalStore.loadStoredBudget();
    final hasPin = await LocalStore.hasPin();
    if (!mounted) return;
    setState(() {
      _budgetController.text = budget > 0 ? _trimNumber(budget) : '';
      _hasPin = hasPin;
      _position = MoneyFormat.position;
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _salaryController.dispose();
    _symbolController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  static String _trimNumber(Object? value) {
    final number = double.tryParse(value?.toString() ?? '');
    if (number == null) return '';
    if (number == number.roundToDouble()) return number.toInt().toString();
    return number.toString();
  }

  Future<void> _pickImage() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked != null) {
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() => _newImageBytes = bytes);
    }
  }

  Future<void> _saveChanges() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    final newName = _nameController.text.trim();
    final newSalary = MoneyFormat.parse(_salaryController.text);
    if (newSalary == null) {
      _showSnackBar(S.t('Invalid number'), AppColors.danger);
      setState(() => _isLoading = false);
      return;
    }

    final budgetText = _budgetController.text.trim();
    final budget = budgetText.isEmpty
        ? 0.0
        : MoneyFormat.parse(budgetText) ?? 0;

    await LocalStore.saveProfile(username: newName, salary: newSalary);
    await LocalStore.saveCurrency(
      symbol: _symbolController.text,
      position: _position,
    );
    await LocalStore.saveBudget(budget);

    if (_newImageBytes != null) {
      await LocalStore.saveProfileImage(_newImageBytes!);
    }

    if (!mounted) return;
    setState(() => _isLoading = false);
    widget.onProfileUpdated();
    Navigator.pop(context);
  }

  Future<void> _changeLanguage(AppLang language) async {
    await LocalStore.saveLanguage(language);
    if (!mounted) return;
    setState(() {});
  }

  // --- PIN ----------------------------------------------------------------

  /// Closes a dialog safely: dismisses the keyboard while the fields are still
  /// mounted and ignores taps that arrive after the dialog started closing.
  void _closeDialog(BuildContext dialogContext, [bool? result]) {
    if (!dialogContext.mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(dialogContext).pop(result);
  }

  Future<void> _editPin() async {
    var pinText = '';
    final pinFormKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => FluxDialog(
        title: S.t(_hasPin ? 'Change PIN' : 'Set a PIN'),
        content: Form(
          key: pinFormKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 8,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (value) => pinText = value,
                style: const TextStyle(color: AppColors.text, fontSize: 14),
                decoration: InputDecoration(
                  labelText: S.t('PIN'),
                  counterText: '',
                  prefixIcon: const Icon(Icons.lock_outline, size: 18),
                ),
                validator: (v) {
                  if (v == null || !RegExp(r'^\d{4,8}$').hasMatch(v.trim())) {
                    return S.t('Enter a PIN of 4 to 8 digits');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 8,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(color: AppColors.text, fontSize: 14),
                decoration: InputDecoration(
                  labelText: S.t('Confirm PIN'),
                  counterText: '',
                  prefixIcon: const Icon(Icons.lock_outline, size: 18),
                ),
                validator: (v) {
                  if (v == null || v.trim() != pinText.trim()) {
                    return S.t('PINs do not match');
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => _closeDialog(dialogContext, false),
            child: Text(S.t('Cancel')),
          ),
          NeonButton(
            label: S.t('Save'),
            compact: true,
            onPressed: () {
              if (pinFormKey.currentState?.validate() != true) return;
              _closeDialog(dialogContext, true);
            },
          ),
        ],
      ),
    );

    if (saved == true) {
      await LocalStore.setPin(pinText.trim());
      if (!mounted) return;
      setState(() => _hasPin = true);
      _showSnackBar(S.t('PIN updated'), AppColors.primarySoft);
    }
  }

  Future<void> _removePin() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => FluxDialog(
        title: S.t('Remove PIN'),
        content: Text(
          S.t('You will no longer be asked for a PIN when opening the app.'),
          style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(S.t('Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              S.t('Remove PIN'),
              style: const TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    await LocalStore.removePin();
    if (!mounted) return;
    setState(() => _hasPin = false);
    _showSnackBar(S.t('PIN removed'), AppColors.primarySoft);
  }

  // --- backup -------------------------------------------------------------

  Future<void> _exportBackup() async {
    if (_backupBusy) return;
    setState(() => _backupBusy = true);
    final result = await BackupService.export();
    if (!mounted) return;
    setState(() => _backupBusy = false);

    if (result == BackupResult.success) {
      _showSnackBar(S.t('Ready to share'), AppColors.primarySoft);
    }
  }

  Future<void> _importBackup() async {
    if (_backupBusy) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => FluxDialog(
        title: S.t('Import backup'),
        content: Text(
          S.t('This will replace the data on this device. Continue?'),
          style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(S.t('Cancel')),
          ),
          NeonButton(
            label: S.t('Import backup'),
            compact: true,
            onPressed: () => Navigator.pop(dialogContext, true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _backupBusy = true);
    final result = await BackupService.import();
    if (!mounted) return;
    setState(() => _backupBusy = false);

    switch (result) {
      case BackupResult.success:
        widget.onProfileUpdated();
        _showSnackBar(S.t('Backup imported'), AppColors.primarySoft);
        await _reloadFromStore();
      case BackupResult.invalid:
        _showSnackBar(S.t('That file is not a valid backup'), AppColors.danger);
      case BackupResult.cancelled:
        break;
    }
  }

  Future<void> _reloadFromStore() async {
    final profile = await LocalStore.loadProfile();
    if (!mounted) return;
    setState(() {
      _nameController.text = profile['username']?.toString() ?? '';
      _salaryController.text = _trimNumber(profile['salary']);
      _currentImageBytes = LocalStore.decodeImage(
        profile['profilePicture'] as String?,
      );
      _newImageBytes = null;
      _symbolController.text = MoneyFormat.symbol;
      _position = MoneyFormat.position;
    });
    await _loadPreferences();
  }

  // --- clear --------------------------------------------------------------

  Future<void> _confirmClearData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => FluxDialog(
        title: S.t('Clear all data'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              S.t(
                'This permanently deletes your salary, expenses and savings from this device.',
              ),
              style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
            ),
            const SizedBox(height: 6),
            Text(
              S.t('Your PIN and language stay as they are.'),
              style: const TextStyle(fontSize: 11, color: AppColors.textFaint),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(S.t('Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              S.t('Clear'),
              style: const TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) await _clearData();
  }

  Future<void> _clearData() async {
    setState(() => _isLoading = true);
    await LocalStore.clearAll();
    if (!mounted) return;
    setState(() => _isLoading = false);
    widget.onProfileUpdated();
    Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
  }

  void _showSnackBar(String message, [Color color = AppColors.primarySoft]) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.circle, size: 8, color: color),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }

  // --- UI -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final imageBytes = _newImageBytes ?? _currentImageBytes;

    return Scaffold(
      appBar: AppBar(title: Text(S.t('Settings'))),
      body: FluxBackground(
        child: SafeArea(
          top: false,
          bottom: false,
          child: FluxCanvas(
            maxWidth: 560,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                0,
                8,
                0,
                MediaQuery.paddingOf(context).bottom + 36,
              ),
              children: [
                FluxReveal(index: 0, child: _buildAvatar(imageBytes)),
                const SizedBox(height: 22),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FluxReveal(
                          index: 1,
                          child: FluxSectionLabel(S.t('PROFILE')),
                        ),
                        const SizedBox(height: 10),
                        FluxReveal(
                          index: 2,
                          child: Column(
                            children: [
                              TextFormField(
                                controller: _nameController,
                                textInputAction: TextInputAction.next,
                                style: const TextStyle(
                                  color: AppColors.text,
                                  fontSize: 14,
                                ),
                                decoration: InputDecoration(
                                  labelText: S.t('Username'),
                                  prefixIcon: const Icon(
                                    Icons.person_outline,
                                    size: 18,
                                  ),
                                ),
                                validator: (v) =>
                                    v == null || v.trim().length < 3
                                    ? S.t('At least 3 characters')
                                    : null,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _salaryController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                style: const TextStyle(
                                  color: AppColors.text,
                                  fontSize: 14,
                                ),
                                decoration: InputDecoration(
                                  labelText: S.t('Monthly salary'),
                                  prefixIcon: const Icon(
                                    Icons.payments_outlined,
                                    size: 18,
                                  ),
                                ),
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) {
                                    return S.t('Required');
                                  }
                                  if (MoneyFormat.parse(v) == null) {
                                    return S.t('Enter a valid number');
                                  }
                                  return null;
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        FluxReveal(
                          index: 3,
                          child: FluxSectionLabel(S.t('PREFERENCES')),
                        ),
                        const SizedBox(height: 10),
                        FluxReveal(
                          index: 4,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 4,
                                    child: TextFormField(
                                      controller: _symbolController,
                                      onChanged: (_) => setState(() {}),
                                      style: const TextStyle(
                                        color: AppColors.text,
                                        fontSize: 14,
                                      ),
                                      decoration: InputDecoration(
                                        labelText: S.t('Symbol'),
                                        prefixIcon: const Icon(
                                          Icons.attach_money_rounded,
                                          size: 18,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    flex: 5,
                                    child: _buildPositionPicker(),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _budgetController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                style: const TextStyle(
                                  color: AppColors.text,
                                  fontSize: 14,
                                ),
                                decoration: InputDecoration(
                                  labelText: S.t('Monthly budget'),
                                  helperText: S.t('Leave 0 to use your salary'),
                                  helperStyle: const TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.textFaint,
                                  ),
                                  prefixIcon: const Icon(
                                    Icons.speed_rounded,
                                    size: 18,
                                  ),
                                ),
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) {
                                    return null;
                                  }
                                  if (MoneyFormat.parse(v) == null) {
                                    return S.t('Invalid number');
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 14),
                              Text(
                                S.t('Language'),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                ),
                              ),
                              const SizedBox(height: 8),
                              _buildLanguagePicker(),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        FluxReveal(
                          index: 5,
                          child: NeonButton(
                            label: S.t('Save changes'),
                            icon: Icons.check_rounded,
                            loading: _isLoading,
                            onPressed: _saveChanges,
                          ),
                        ),
                        const SizedBox(height: 28),
                        FluxReveal(
                          index: 6,
                          child: FluxSectionLabel(S.t('SECURITY')),
                        ),
                        const SizedBox(height: 10),
                        FluxReveal(index: 7, child: _buildSecurityCard()),
                        const SizedBox(height: 24),
                        FluxReveal(
                          index: 8,
                          child: FluxSectionLabel(S.t('BACKUP')),
                        ),
                        const SizedBox(height: 10),
                        FluxReveal(index: 9, child: _buildBackupCard()),
                        const SizedBox(height: 24),
                        FluxReveal(
                          index: 10,
                          child: FluxSectionLabel(S.t('DATA')),
                        ),
                        const SizedBox(height: 10),
                        FluxReveal(
                          index: 11,
                          child: OutlinedButton.icon(
                            onPressed: _isLoading ? null : _confirmClearData,
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: AppColors.danger,
                            ),
                            label: Text(
                              S.t('Clear all data'),
                              style: const TextStyle(color: AppColors.danger),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                color: AppColors.danger.withValues(alpha: 0.45),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Center(
                          child: Text(
                            S.t(
                              'Everything stays on this device. No account needed.',
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textFaint,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Center(
                          child: Text(
                            'v1.0.0',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.textFaint,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPositionPicker() {
    final typed = _symbolController.text.trim();
    final symbol = typed.isEmpty ? MoneyFormat.defaultSymbol : typed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 49,
          decoration: BoxDecoration(
            color: AppColors.surfaceAlt,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          padding: const EdgeInsets.all(4),
          child: Row(
            children: [
              _positionOption(
                CurrencyPosition.before,
                S.t('Before amount'),
                '${symbol}1.50',
              ),
              _positionOption(
                CurrencyPosition.after,
                S.t('After amount'),
                '1.50 $symbol',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _positionOption(
    CurrencyPosition position,
    String label,
    String preview,
  ) {
    final selected = _position == position;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: GestureDetector(
          onTap: () {
            setState(() => _position = position);
            HapticFeedback.selectionClick();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: selected ? AppGradients.neon : null,
              borderRadius: BorderRadius.circular(10),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.35),
                        blurRadius: 14,
                        spreadRadius: -4,
                      ),
                    ]
                  : null,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  preview,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : AppColors.textMuted,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLanguagePicker() {
    return Row(
      children: [
        for (final lang in AppLang.values) ...[
          Expanded(
            child: Semantics(
              button: true,
              selected: S.lang == lang,
              label: lang == AppLang.ar ? S.t('Arabic') : S.t('English'),
              child: GestureDetector(
                onTap: () => _changeLanguage(lang),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: S.lang == lang ? AppGradients.neon : null,
                    color: S.lang == lang ? null : AppColors.surfaceAlt,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: S.lang == lang
                          ? Colors.transparent
                          : AppColors.border,
                    ),
                  ),
                  child: Text(
                    lang == AppLang.ar ? S.t('Arabic') : S.t('English'),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: S.lang == lang
                          ? Colors.white
                          : AppColors.textMuted,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (lang != AppLang.values.last) const SizedBox(width: 10),
        ],
      ],
    );
  }

  Widget _buildSecurityCard() {
    return _card(
      children: [
        FluxSettingTile(
          icon: Icons.lock_outline_rounded,
          label: S.t('PIN lock'),
          value: _hasPin ? S.t('Change PIN') : S.t('Set a PIN'),
          onTap: _isLoading ? null : _editPin,
        ),
        if (_hasPin) ...[
          const Divider(height: 1),
          FluxSettingTile(
            icon: Icons.lock_open_rounded,
            label: S.t('Remove PIN'),
            color: AppColors.danger,
            onTap: _isLoading ? null : _removePin,
          ),
        ],
      ],
    );
  }

  Widget _buildBackupCard() {
    return _card(
      children: [
        FluxSettingTile(
          icon: Icons.upload_rounded,
          label: S.t('Export backup'),
          value: S.t('Saves profile, expenses and savings as a JSON file.'),
          onTap: _backupBusy ? null : _exportBackup,
          trailing: _backupBusy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : null,
        ),
        const Divider(height: 1),
        FluxSettingTile(
          icon: Icons.download_rounded,
          label: S.t('Import backup'),
          value: S.t(
            'Restores a backup file and replaces the data on this device.',
          ),
          onTap: _backupBusy ? null : _importBackup,
        ),
      ],
    );
  }

  Widget _card({required List<Widget> children}) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildAvatar(Uint8List? imageBytes) {
    return Center(
      child: Column(
        children: [
          GestureDetector(
            onTap: _isLoading ? null : _pickImage,
            child: Stack(
              children: [
                Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: AppGradients.neon,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.4),
                        blurRadius: 26,
                        spreadRadius: -2,
                      ),
                    ],
                  ),
                  child: CircleAvatar(
                    radius: 42,
                    backgroundColor: AppColors.surface,
                    backgroundImage: imageBytes != null
                        ? MemoryImage(imageBytes)
                        : null,
                    child: imageBytes == null
                        ? const Icon(
                            Icons.person_outline,
                            size: 34,
                            color: AppColors.textMuted,
                          )
                        : null,
                  ),
                ),
                Positioned(
                  right: 2,
                  bottom: 2,
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.primary,
                      border: Border.all(color: AppColors.bg, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.5),
                          blurRadius: 12,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.camera_alt_outlined,
                      size: 15,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            S.t('Tap to change photo'),
            style: const TextStyle(fontSize: 11, color: AppColors.textFaint),
          ),
        ],
      ),
    );
  }
}
