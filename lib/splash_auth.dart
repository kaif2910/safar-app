import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'models.dart';
import 'relay_chat.dart';
import 'screens.dart';
import 'service.dart';
import 'theme_glass.dart';

class SplashScreen extends StatefulWidget {
  final VoidCallback onDone;
  const SplashScreen({super.key, required this.onDone});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;
  late final Animation<double> _fade;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));
    _scale = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack);
    _fade = CurvedAnimation(parent: _ctrl, curve: const Interval(0.25, 1.0, curve: Curves.easeOut));
    _ctrl.forward();
    _timer = Timer(const Duration(milliseconds: 1700), () {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onDone,
      child: GlassBackdrop(
        child: Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ScaleTransition(scale: _scale, child: const SafarLogoMark(size: 84)),
                const SizedBox(height: 20),
                FadeTransition(
                  opacity: _fade,
                  child: Column(
                    children: [
                      Text(
                        'SAFAR',
                        style: Theme.of(context).textTheme.displaySmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: 3.0,
                            ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Contact Any Vehicle Owner by Plate Number',
                        style: TextStyle(color: SafarColors.inkMuted, fontSize: 14),
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        width: 140,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: const LinearProgressIndicator(minHeight: 3),
                        ),
                      ),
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

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _registerMode = false;
  final _idCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _idDocCtrl = TextEditingController();
  final _idNumCtrl = TextEditingController();
  final _regPlateCtrl = TextEditingController();
  final _regMakeCtrl = TextEditingController();
  final _regColourCtrl = TextEditingController();
  final _rcFileCtrl = TextEditingController();
  Role _regRole = Role.owner;
  bool _hidePass = true;

  @override
  void dispose() {
    _idCtrl.dispose();
    _passCtrl.dispose();
    _nameCtrl.dispose();
    _idDocCtrl.dispose();
    _idNumCtrl.dispose();
    _regPlateCtrl.dispose();
    _regMakeCtrl.dispose();
    _regColourCtrl.dispose();
    _rcFileCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDoc(TextEditingController ctrl, {bool isId = false}) async {
    try {
      final res = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
      );
      if (res.isNotEmpty && mounted) {
        setState(() => ctrl.text = res.first.name);
        return;
      }
    } catch (_) {}
    if (!mounted) return;
    if (isId && ctrl.text.trim().isEmpty) {
      setState(() {
        ctrl.text = 'driving_license_${DateTime.now().year}.pdf';
        if (_idNumCtrl.text.isEmpty) _idNumCtrl.text = 'MH14-2026-00981';
      });
    }
  }

  void _submitAuth() {
    final s = context.read<SafarService>();
    try {
      if (!_registerMode) {
        s.loginWithCredentials(_idCtrl.text, _passCtrl.text);
      } else {
        final plate = _regPlateCtrl.text.trim();
        if (_regRole == Role.owner && plate.isNotEmpty) {
          if (!validReg(plate)) {
            throw 'Enter a valid vehicle number, e.g. MH 12 AB 9090.';
          }
          if (s.lookup(plate) != null) {
            throw 'This vehicle is already registered.';
          }
        }
        final accountDocs = <VehicleDoc>[
          if (_idDocCtrl.text.trim().isNotEmpty)
            VehicleDoc(
              'acc_doc_${DateTime.now().microsecondsSinceEpoch}',
              'Driving License / ID',
              _idDocCtrl.text.trim(),
              _idNumCtrl.text.trim(),
              DateTime.now(),
            ),
        ];
        s.registerAccount(
          name: _nameCtrl.text,
          email: _idCtrl.text,
          password: _passCtrl.text,
          role: _regRole,
          docs: accountDocs,
        );
        if (_regRole == Role.owner && plate.isNotEmpty) {
          final vDocs = <VehicleDoc>[
            if (_rcFileCtrl.text.trim().isNotEmpty)
              VehicleDoc(
                'veh_doc_${DateTime.now().microsecondsSinceEpoch}',
                'RC Book',
                _rcFileCtrl.text.trim(),
                '',
                DateTime.now(),
              ),
          ];
          s.addVehicle(plate, _regMakeCtrl.text, _regColourCtrl.text, '', docs: vDocs);
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Account created! Verification request & documents sent to Admin Panel.')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SafarService>();

    return GlassBackdrop(
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Row(
                    children: [
                      const SafarLogoMark(size: 46),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'SAFAR',
                              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const Text(
                              'Alert, chat, or call any vehicle owner privately using only the vehicle number.',
                              style: TextStyle(color: SafarColors.inkMuted, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      ActionChip(
                        avatar: Icon(
                          Icons.wifi_tethering,
                          size: 16,
                          color: s.isBackendReachable ? SafarColors.ok : SafarColors.inkMuted,
                        ),
                        label: const Text('Server IP', style: TextStyle(fontSize: 12)),
                        onPressed: () => showServerConfigDialog(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  GlassCard(
                    tint: SafarColors.primary,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Need to contact a parked vehicle right now?', style: TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        const Text(
                          'Enter the vehicle number to alert, chat, or call without sharing your phone number.',
                          style: TextStyle(color: SafarColors.inkMuted, fontSize: 12.5),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              icon: const Icon(Icons.directions_car_outlined, size: 18),
                              label: const Text('Find Vehicle'),
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => GlassBackdrop(
                                    child: Scaffold(
                                      appBar: AppBar(title: const Text('Find & Contact Vehicle')),
                                      body: Center(
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(maxWidth: 720),
                                          child: const ReportPage(),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              icon: const Icon(Icons.chat_bubble_outline, size: 18),
                              label: const Text('Vehicle Chat'),
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => GlassBackdrop(
                                    child: Scaffold(
                                      appBar: AppBar(title: const Text('Vehicle Chat')),
                                      body: Center(
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(maxWidth: 720),
                                          child: const RelayChatListPage(),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  GlassCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment(value: false, label: Text('Sign In'), icon: Icon(Icons.login)),
                            ButtonSegment(value: true, label: Text('Create Account'), icon: Icon(Icons.person_add)),
                          ],
                          selected: {_registerMode},
                          onSelectionChanged: (v) => setState(() => _registerMode = v.first),
                        ),
                        const SizedBox(height: 16),
                        if (_registerMode) ...[
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final compact = constraints.maxWidth < 480;
                              final nameField = TextField(
                                controller: _nameCtrl,
                                decoration: const InputDecoration(labelText: 'Full name', prefixIcon: Icon(Icons.person_outline)),
                              );
                              final roleField = DropdownButtonFormField<Role>(
                                initialValue: _regRole,
                                isExpanded: true,
                                decoration: const InputDecoration(labelText: 'Account type'),
                                items: const [
                                  DropdownMenuItem(value: Role.owner, child: Text('Vehicle Owner')),
                                  DropdownMenuItem(value: Role.reporter, child: Text('Citizen / Member')),
                                  DropdownMenuItem(value: Role.driver, child: Text('Driver')),
                                ],
                                onChanged: (r) => setState(() => _regRole = r ?? Role.owner),
                              );
                              if (compact) {
                                return Column(children: [nameField, const SizedBox(height: 10), roleField]);
                              }
                              return Row(
                                children: [
                                  Expanded(flex: 2, child: nameField),
                                  const SizedBox(width: 10),
                                  Expanded(child: roleField),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                        ],
                        TextField(
                          controller: _idCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Email address',
                            prefixIcon: Icon(Icons.mail_outline),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _passCtrl,
                          obscureText: _hidePass,
                          onSubmitted: (_) => _submitAuth(),
                          decoration: InputDecoration(
                            labelText: _registerMode ? 'Password (min 4 characters)' : 'Password',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              onPressed: () => setState(() => _hidePass = !_hidePass),
                              icon: Icon(_hidePass ? Icons.visibility_off : Icons.visibility),
                            ),
                          ),
                        ),
                        if (_registerMode) ...[
                          const SizedBox(height: 14),
                          Text('ID / Verification Document (sent to Admin)', style: Theme.of(context).textTheme.titleSmall),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _idDocCtrl,
                                  decoration: const InputDecoration(labelText: 'ID / DL file (JPG or PDF)'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                onPressed: () => _pickDoc(_idDocCtrl, isId: true),
                                icon: const Icon(Icons.upload_file, size: 18),
                                label: const Text('JPG / PDF'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _idNumCtrl,
                            decoration: const InputDecoration(labelText: 'ID / License number (optional)'),
                          ),
                          if (_regRole == Role.owner) ...[
                            const SizedBox(height: 14),
                            Text('Vehicle & RC Paper (optional, sent to Admin)', style: Theme.of(context).textTheme.titleSmall),
                            const SizedBox(height: 8),
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final compact = constraints.maxWidth < 480;
                                final plateField = TextField(
                                  controller: _regPlateCtrl,
                                  textCapitalization: TextCapitalization.characters,
                                  inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
                                  decoration: const InputDecoration(labelText: 'Plate (e.g. MH12AB9090)'),
                                );
                                final makeField = TextField(
                                  controller: _regMakeCtrl,
                                  decoration: const InputDecoration(labelText: 'Make / Model'),
                                );
                                final colourField = TextField(
                                  controller: _regColourCtrl,
                                  decoration: const InputDecoration(labelText: 'Colour'),
                                );
                                final rcRow = Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: _rcFileCtrl,
                                        decoration: const InputDecoration(labelText: 'RC file (JPG or PDF)'),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Upload RC (JPG / PDF)',
                                      onPressed: () => _pickDoc(_rcFileCtrl),
                                      icon: const Icon(Icons.upload_file),
                                    ),
                                  ],
                                );
                                if (compact) {
                                  return Column(
                                    children: [
                                      plateField,
                                      const SizedBox(height: 8),
                                      makeField,
                                      const SizedBox(height: 8),
                                      colourField,
                                      const SizedBox(height: 8),
                                      rcRow,
                                    ],
                                  );
                                }
                                return Column(
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(child: plateField),
                                        const SizedBox(width: 8),
                                        Expanded(child: makeField),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Expanded(child: colourField),
                                        const SizedBox(width: 8),
                                        Expanded(child: rcRow),
                                      ],
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ],
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _submitAuth,
                            child: Text(_registerMode ? 'Submit Account & Request Verification' : 'Sign In'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  GlassCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text('Quick Demo Switcher', style: Theme.of(context).textTheme.titleSmall),
                            const Text('Password: demo123', style: TextStyle(fontSize: 12, color: SafarColors.inkMuted)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final u in s.db.users.where((x) => x.active))
                              ActionChip(
                                avatar: Icon(_roleIcon(u.role), size: 16, color: SafarColors.primary),
                                label: Text('${u.name} (${_roleLabel(u.role)})'),
                                onPressed: () => run(context, () => s.login(u.id)),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _roleLabel(Role r) => switch (r) {
        Role.reporter => 'member',
        Role.owner => 'owner',
        Role.driver => 'driver',
        Role.admin => 'admin',
      };

  IconData _roleIcon(Role r) => switch (r) {
        Role.reporter => Icons.person_outline,
        Role.owner => Icons.directions_car_outlined,
        Role.driver => Icons.badge_outlined,
        Role.admin => Icons.admin_panel_settings_outlined,
      };
}
