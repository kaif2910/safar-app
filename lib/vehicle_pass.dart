import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'models.dart';
import 'service.dart';
import 'theme_glass.dart';

void showVehicleRegistrationSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _VehicleRegistrationSheet(),
  );
}

class _VehicleRegistrationSheet extends StatefulWidget {
  const _VehicleRegistrationSheet();

  @override
  State<_VehicleRegistrationSheet> createState() => _VehicleRegistrationSheetState();
}

class _VehicleRegistrationSheetState extends State<_VehicleRegistrationSheet> {
  final _reg = TextEditingController();
  final _make = TextEditingController();
  final _colour = TextEditingController();
  final _nick = TextEditingController();
  final _docFile = TextEditingController();
  final _docNum = TextEditingController();
  final _docExp = TextEditingController();
  String _docType = docTypes.first;
  final List<VehicleDoc> _stagedDocs = [];

  @override
  void dispose() {
    _reg.dispose();
    _make.dispose();
    _colour.dispose();
    _nick.dispose();
    _docFile.dispose();
    _docNum.dispose();
    _docExp.dispose();
    super.dispose();
  }

  void _addStagedDoc() {
    final file = _docFile.text.trim();
    if (file.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter or attach a document file name first.')),
      );
      return;
    }
    setState(() {
      _stagedDocs.add(
        VehicleDoc(
          'tmp_${_stagedDocs.length}_${DateTime.now().microsecondsSinceEpoch}',
          _docType,
          file,
          _docNum.text.trim(),
          DateTime.now(),
          expiry: _docExp.text.trim(),
        ),
      );
      _docFile.clear();
      _docNum.clear();
      _docExp.clear();
    });
  }

  Future<void> _pickSampleFile() async {
    try {
      final res = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
      );
      if (res.isNotEmpty && mounted) {
        setState(() => _docFile.text = res.first.name);
        return;
      }
    } catch (_) {}
    if (!mounted) return;
    final norm = normalizeReg(_reg.text).isEmpty ? 'vehicle' : normalizeReg(_reg.text).toLowerCase();
    final prefix = _docType.split(' ').first.toLowerCase();
    setState(() {
      _docFile.text = '${prefix}_$norm.pdf';
      if (_docNum.text.trim().isEmpty) {
        _docNum.text = '${prefix.toUpperCase()}-${DateTime.now().year}-${1000 + _stagedDocs.length}';
      }
      if (_docExp.text.trim().isEmpty) {
        _docExp.text = '2028-12-31';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<SafarService>();
    final norm = normalizeReg(_reg.text);
    final valid = validReg(_reg.text);

    return Padding(
      padding: EdgeInsets.only(
        left: 18,
        right: 18,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.directions_car, color: SafarColors.primary),
                const SizedBox(width: 8),
                Expanded(child: Text('Register Vehicle & Papers', style: Theme.of(context).textTheme.titleLarge)),
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Uploads RC / Insurance / PUC to the Admin verification queue and generates your masked SAFAR Pass.',
              style: TextStyle(color: SafarColors.inkMuted, fontSize: 13),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _reg,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Registration number (e.g. MH12PQ7788)',
                suffixIcon: norm.isEmpty
                    ? null
                    : Icon(
                        valid ? Icons.verified : Icons.error_outline,
                        color: valid ? SafarColors.ok : SafarColors.danger,
                      ),
              ),
            ),
            if (valid) ...[
              const SizedBox(height: 8),
              GlassPill('Public relay displays: ${maskReg(norm)}', icon: Icons.visibility_off),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: TextField(controller: _make, decoration: const InputDecoration(labelText: 'Make / Model'))),
                const SizedBox(width: 10),
                Expanded(child: TextField(controller: _colour, decoration: const InputDecoration(labelText: 'Colour'))),
              ],
            ),
            const SizedBox(height: 10),
            TextField(controller: _nick, decoration: const InputDecoration(labelText: 'Nickname (optional)')),
            const SizedBox(height: 16),
            Text('Vehicle Papers (RC, Insurance, PUC)', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            GlassCard(
              padding: const EdgeInsets.all(12),
              radius: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _docType,
                    decoration: const InputDecoration(labelText: 'Paper type'),
                    items: [for (final t in docTypes) DropdownMenuItem(value: t, child: Text(t))],
                    onChanged: (v) => setState(() => _docType = v ?? docTypes.first),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _docFile,
                          decoration: const InputDecoration(labelText: 'File name (JPG or PDF)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _pickSampleFile,
                        icon: const Icon(Icons.upload_file, size: 18),
                        label: const Text('JPG / PDF'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: _docNum, decoration: const InputDecoration(labelText: 'Document No.'))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: _docExp, decoration: const InputDecoration(labelText: 'Expiry (YYYY-MM-DD)'))),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _addStagedDoc,
                      icon: const Icon(Icons.add_circle_outline),
                      label: const Text('Add paper'),
                    ),
                  ),
                ],
              ),
            ),
            if (_stagedDocs.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final d in _stagedDocs)
                    Chip(
                      avatar: const Icon(Icons.description, size: 16, color: SafarColors.primary),
                      label: Text('${d.docType}: ${d.fileName}'),
                      onDeleted: () => setState(() => _stagedDocs.remove(d)),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(Icons.qr_code_2),
                label: const Text('Submit for Admin Review & Create Pass'),
                onPressed: () {
                  try {
                    final v = s.addVehicle(
                      _reg.text,
                      _make.text,
                      _colour.text,
                      _nick.text,
                      docs: _stagedDocs,
                    );
                    Navigator.pop(context);
                    showVehiclePassDialog(context, v);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Vehicle submitted to Admin Panel with attached papers for review.')),
                    );
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void showAttachDocDialog(BuildContext context, Vehicle v) {
  final fileCtrl = TextEditingController();
  final numCtrl = TextEditingController();
  final expCtrl = TextEditingController();
  var docType = docTypes.first;
  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: Text('Upload paper • ${v.reg}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: docType,
                decoration: const InputDecoration(labelText: 'Document type'),
                items: [for (final t in docTypes) DropdownMenuItem(value: t, child: Text(t))],
                onChanged: (x) => set(() => docType = x ?? docTypes.first),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: TextField(controller: fileCtrl, decoration: const InputDecoration(labelText: 'File name'))),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'Attach file',
                    icon: const Icon(Icons.attach_file),
                    onPressed: () => set(() {
                      final p = docType.split(' ').first.toLowerCase();
                      fileCtrl.text = '${p}_${v.reg.toLowerCase()}.pdf';
                      if (numCtrl.text.isEmpty) numCtrl.text = '${p.toUpperCase()}-2026-881';
                      if (expCtrl.text.isEmpty) expCtrl.text = '2028-12-31';
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(controller: numCtrl, decoration: const InputDecoration(labelText: 'Document number')),
              const SizedBox(height: 8),
              TextField(controller: expCtrl, decoration: const InputDecoration(labelText: 'Expiry date (optional)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              try {
                context.read<SafarService>().attachVehicleDoc(
                      v,
                      docType,
                      fileCtrl.text,
                      numCtrl.text,
                      expiry: expCtrl.text,
                    );
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Document uploaded and queued for Admin review.')),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
              }
            },
            child: const Text('Upload & Submit'),
          ),
        ],
      ),
    ),
  );
}

void showVehiclePassDialog(BuildContext context, Vehicle v) {
  showDialog(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Consumer<SafarService>(
          builder: (context, s, _) {
            final statusColor = switch (v.verification) {
              VerificationStatus.verified => SafarColors.ok,
              VerificationStatus.pending => SafarColors.warn,
              VerificationStatus.rejected => SafarColors.danger,
            };
            return GlassCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const SafarLogoMark(size: 36),
                      const SizedBox(width: 10),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('SAFAR VEHICLE PASS', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.0)),
                          Text('Windshield Relay QR', style: TextStyle(fontSize: 11, color: SafarColors.inkMuted)),
                        ],
                      ),
                      const Spacer(),
                      IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: SafarColors.border),
                    ),
                    child: CustomPaint(size: const Size(148, 148), painter: _PassQrPainter(v.passCode)),
                  ),
                  const SizedBox(height: 14),
                  Text(v.passCode, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: 1.0)),
                  const SizedBox(height: 4),
                  Text('${v.reg}  •  Public mask: ${maskReg(v.reg)}', style: const TextStyle(color: SafarColors.inkMuted, fontSize: 13)),
                  if (v.make.isNotEmpty || v.colour.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text([v.make, v.colour].where((e) => e.isNotEmpty).join(' • '), style: const TextStyle(fontSize: 13)),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      GlassPill(verificationLabel[v.verification]!, icon: Icons.verified_user, color: statusColor),
                      GlassPill('${v.docs.length} Paper(s)', icon: Icons.folder_copy_outlined),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.refresh, size: 18),
                          label: const Text('Rotate Pass'),
                          onPressed: () => s.regeneratePass(v),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          icon: const Icon(Icons.copy, size: 18),
                          label: const Text('Copy ID'),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: v.passCode));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Copied ${v.passCode} for windshield/relay sharing.')),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    ),
  );
}

class _PassQrPainter extends CustomPainter {
  final String seed;
  _PassQrPainter(this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    const n = 21;
    final cell = size.width / n;
    final paint = Paint()..color = SafarColors.ink;
    var hash = 2166136261;
    for (final c in seed.codeUnits) {
      hash = ((hash ^ c) * 16777619) & 0x7fffffff;
    }

    void drawFinder(int ox, int oy) {
      for (var y = 0; y < 7; y++) {
        for (var x = 0; x < 7; x++) {
          final border = x == 0 || x == 6 || y == 0 || y == 6;
          final inner = x >= 2 && x <= 4 && y >= 2 && y <= 4;
          if (border || inner) {
            canvas.drawRect(Rect.fromLTWH((ox + x) * cell, (oy + y) * cell, cell, cell), paint);
          }
        }
      }
    }

    drawFinder(0, 0);
    drawFinder(n - 7, 0);
    drawFinder(0, n - 7);

    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final inFinder = (x < 8 && y < 8) || (x >= n - 8 && y < 8) || (x < 8 && y >= n - 8);
        if (inFinder) continue;
        hash = ((hash * 1103515245 + 12345) & 0x7fffffff);
        if ((hash >> 16) & 1 == 1) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(x * cell + 0.4, y * cell + 0.4, cell - 0.8, cell - 0.8), const Radius.circular(1.2)),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PassQrPainter oldDelegate) => oldDelegate.seed != seed;
}
