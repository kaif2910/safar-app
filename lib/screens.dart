import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'call_audio.dart';
import 'models.dart';
import 'relay_chat.dart';
import 'service.dart';
import 'theme_glass.dart';
import 'vehicle_pass.dart';

void toast(BuildContext c, String m) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));
void run(BuildContext c, VoidCallback f) {
  try {
    f();
  } catch (e) {
    toast(c, '$e');
  }
}

Future<bool> confirm(BuildContext c, String t) async =>
    await showDialog<bool>(
      context: c,
      builder: (ctx) => AlertDialog(
        title: Text(t),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm')),
        ],
      ),
    ) ??
    false;

Widget empty(String m) => Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: GlassCard(child: Text(m, textAlign: TextAlign.center, style: const TextStyle(color: SafarColors.inkMuted))),
      ),
    );

Widget wrap(Widget w) => Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 780), child: w));

Future<void> showServerConfigDialog(BuildContext context) async {
  final s = context.read<SafarService>();
  final ctrl = TextEditingController(text: s.serverSyncUrl);
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Python + MySQL Server IP'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Status: ${s.isBackendReachable ? "Connected" : "Checking / Offline"}',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: s.isBackendReachable ? SafarColors.ok : SafarColors.warn,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Enter your PC Wi-Fi IP (e.g. 192.168.1.9) or http://127.0.0.1:8787 for USB adb reverse.',
              style: TextStyle(fontSize: 12.5, color: SafarColors.inkMuted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(
                labelText: 'Server IP or URL',
                hintText: '192.168.1.9 or http://192.168.1.9:8787',
                prefixIcon: Icon(Icons.dns_outlined, size: 18),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () async {
            final ok = await s.setServerSyncUrl(null);
            if (!ctx.mounted) return;
            Navigator.pop(ctx);
            toast(context, ok ? 'Reset to default (${s.serverSyncUrl})' : 'Saved default (${s.serverSyncUrl})');
          },
          child: const Text('Reset Default'),
        ),
        FilledButton(
          onPressed: () async {
            final ok = await s.setServerSyncUrl(ctrl.text);
            if (!ctx.mounted) return;
            Navigator.pop(ctx);
            toast(
              context,
              ok ? 'Connected to ${s.serverSyncUrl}' : 'Saved ${s.serverSyncUrl} (server unreachable right now)',
            );
          },
          child: const Text('Connect'),
        ),
      ],
    ),
  );
  ctrl.dispose();
}

class GlobalCallOverlay extends StatefulWidget {
  final GlobalKey<NavigatorState> navKey;
  final Widget child;
  const GlobalCallOverlay({super.key, required this.navKey, required this.child});

  @override
  State<GlobalCallOverlay> createState() => _GlobalCallOverlayState();
}

class _GlobalCallOverlayState extends State<GlobalCallOverlay> {
  String _lastRingId = '';
  String _dismissedNotifId = '';

  @override
  Widget build(BuildContext c) {
    final s = c.watch<SafarService>();
    final loggedIn = s.me != null;
    final ringingCalls = loggedIn ? s.incomingRingingCalls() : const <ActiveCall>[];
    final outgoingCalls = loggedIn ? s.outgoingActiveCalls() : const <ActiveCall>[];

    if (ringingCalls.isNotEmpty && ringingCalls.first.id != _lastRingId) {
      _lastRingId = ringingCalls.first.id;
      playRingBeep();
    } else if (ringingCalls.isEmpty) {
      _lastRingId = '';
    }

    Widget? banner;
    if (ringingCalls.isNotEmpty) {
      final call = ringingCalls.first;
      banner = wrap(
        _IncomingCallBanner(
          call: call,
          vehicle: s.vehicle(call.vehicleId),
          onAnswer: () {
            s.answerCall(call);
            final navCtx = widget.navKey.currentContext;
            if (navCtx != null) openActiveCallDialog(navCtx, call.id);
          },
          onDecline: () {
            playEndTone();
            s.declineCall(call);
          },
        ),
      );
    } else if (outgoingCalls.isNotEmpty) {
      final out = outgoingCalls.first;
      banner = wrap(
        GlassCard(
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          tint: SafarColors.primary,
          child: Row(
            children: [
              const Icon(Icons.phone_in_talk, color: SafarColors.primary, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${out.status == CallStatus.connected ? "Active Call" : "Ringing"} • ${out.calleeLabel}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              TextButton(
                onPressed: () {
                  final navCtx = widget.navKey.currentContext;
                  if (navCtx != null) openActiveCallDialog(navCtx, out.id);
                },
                child: const Text('Open'),
              ),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: SafarColors.danger),
                onPressed: () {
                  playEndTone();
                  s.endCall(out);
                },
                child: const Text('End'),
              ),
            ],
          ),
        ),
      );
    } else if (loggedIn) {
      final unreadNotifs = s.myNotifs().where((n) => !n.read).toList();
      if (unreadNotifs.isNotEmpty && unreadNotifs.first.id != _dismissedNotifId) {
        final latest = unreadNotifs.first;
        banner = wrap(
          GlassCard(
            margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            tint: SafarColors.primary,
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: const BoxDecoration(
                    color: Color(0x220EA5E9),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.notifications_active, color: SafarColors.primary, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Incoming Alert',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: SafarColors.primary),
                      ),
                      Text(
                        latest.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () {
                    s.markRead(latest);
                    final navCtx = widget.navKey.currentContext;
                    if (navCtx != null) {
                      final call = s.activeCallById(latest.reportId);
                      if (call != null) {
                        openActiveCallDialog(navCtx, call.id);
                        return;
                      }
                      final chat = s.db.chats.where((t) => t.id == latest.reportId || t.reportId == latest.reportId).firstOrNull;
                      if (chat != null) {
                        Navigator.push(navCtx, MaterialPageRoute(builder: (_) => RelayChatScreen(threadId: chat.id)));
                        return;
                      }
                      final r = s.db.reports.where((r) => r.id == latest.reportId);
                      if (r.isNotEmpty) showReport(navCtx, r.first);
                    }
                  },
                  child: const Text('View'),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 16),
                  tooltip: 'Dismiss',
                  onPressed: () => setState(() => _dismissedNotifId = latest.id),
                ),
              ],
            ),
          ),
        );
      }
    }

    if (banner == null) return widget.child;
    return Material(
      type: MaterialType.transparency,
      child: Column(
        children: [
          SafeArea(bottom: false, child: banner),
          Expanded(child: widget.child),
        ],
      ),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int i = 0;

  @override
  Widget build(BuildContext c) {
    final s = c.watch<SafarService>();
    final role = s.me!.role;
    final pendingVerifyCount = s.db.verifications.where((v) => v.status == VerificationStatus.pending).length;
    final unreadNotifs = s.myNotifs().where((n) => !n.read).length;

    Widget navIcon(String label, IconData icon) {
      if (label == 'Inbox' && unreadNotifs > 0) {
        return Badge.count(count: unreadNotifs, child: Icon(icon));
      }
      return Icon(icon);
    }

    final tabs = <(String, IconData, Widget)>[
      if (role == Role.reporter) ...[
        ('Contact', Icons.search, const ReportPage()),
        ('Chats', Icons.chat_bubble_outline, const RelayChatListPage()),
        ('Vehicles', Icons.directions_car_outlined, const VehiclesPage()),
        ('Inbox', Icons.notifications_none, const NotifPage()),
      ],
      if (role == Role.owner) ...[
        ('Home', Icons.dashboard_outlined, const Dashboard()),
        ('Contact', Icons.search, const ReportPage()),
        ('Vehicles', Icons.directions_car_outlined, const VehiclesPage()),
        ('Chats', Icons.chat_bubble_outline, const RelayChatListPage()),
        ('Inbox', Icons.notifications_none, const NotifPage()),
      ],
      if (role == Role.driver) ...[
        ('Alerts', Icons.warning_amber_rounded, const AlertsPage()),
        ('Contact', Icons.search, const ReportPage()),
        ('Chats', Icons.chat_bubble_outline, const RelayChatListPage()),
        ('Inbox', Icons.notifications_none, const NotifPage()),
      ],
      if (role == Role.admin) ...[
        ('Verify ($pendingVerifyCount)', Icons.verified_user_outlined, const AdminVerificationPage()),
        ('Reports', Icons.gavel_outlined, const AlertsPage()),
        ('Chats', Icons.chat_bubble_outline, const RelayChatListPage()),
        ('Users', Icons.people_outline, const AdminUsers()),
      ],
    ];
    if (i >= tabs.length) i = 0;
    final wide = MediaQuery.of(c).size.width >= 780;
    final mainContent = wrap(tabs[i].$3);

    return GlassBackdrop(
      child: Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              const SafarLogoMark(size: 30),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  'SAFAR • ${tabs[i].$1}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                ),
              ),
            ],
          ),
          actions: [
            if (wide)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: GlassPill(s.me!.name, icon: Icons.person_outline),
              ),
            IconButton(
              tooltip: s.isDarkMode ? 'Light mode' : 'Dark mode',
              icon: Icon(s.isDarkMode ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
              onPressed: s.toggleTheme,
            ),
            if (wide) ...[
              IconButton(
                tooltip: 'How SAFAR works',
                icon: const Icon(Icons.help_outline),
                onPressed: () => Navigator.push(
                  c,
                  MaterialPageRoute(
                    builder: (_) => GlassBackdrop(
                      child: Scaffold(appBar: AppBar(title: const Text('Help & Privacy')), body: wrap(const HelpPage())),
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Reset demo data',
                icon: const Icon(Icons.restart_alt),
                onPressed: () async {
                  if (await confirm(c, 'Reset all demo data?')) await s.reset();
                },
              ),
            ] else
              PopupMenuButton<String>(
                tooltip: 'More options',
                onSelected: (val) async {
                  if (val == 'help') {
                    Navigator.push(
                      c,
                      MaterialPageRoute(
                        builder: (_) => GlassBackdrop(
                          child: Scaffold(appBar: AppBar(title: const Text('Help & Privacy')), body: wrap(const HelpPage())),
                        ),
                      ),
                    );
                  } else if (val == 'reset') {
                    if (await confirm(c, 'Reset all demo data?')) await s.reset();
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(enabled: false, child: Text('${s.me!.name} (${s.me!.role.name})', style: const TextStyle(fontWeight: FontWeight.w600))),
                  const PopupMenuDivider(),
                  const PopupMenuItem(value: 'help', child: Text('Help & Privacy')),
                  const PopupMenuItem(value: 'reset', child: Text('Reset demo data')),
                ],
              ),
            IconButton(tooltip: 'Log out', icon: const Icon(Icons.logout), onPressed: s.logout),
          ],
        ),
        body: wide
            ? Row(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Theme.of(c).brightness == Brightness.dark
                          ? const Color(0x880F172A)
                          : const Color(0x88FFFFFF),
                      border: Border(
                        right: BorderSide(
                          color: Theme.of(c).brightness == Brightness.dark
                              ? SafarColors.darkBorder
                              : SafarColors.border,
                        ),
                      ),
                    ),
                    child: NavigationRail(
                      backgroundColor: Colors.transparent,
                      selectedIndex: i,
                      onDestinationSelected: (v) => setState(() => i = v),
                      labelType: NavigationRailLabelType.all,
                      destinations: [
                        for (final t in tabs) NavigationRailDestination(icon: navIcon(t.$1, t.$2), label: Text(t.$1)),
                      ],
                    ),
                  ),
                  Expanded(child: mainContent),
                ],
              )
            : mainContent,
        bottomNavigationBar: wide
            ? null
            : NavigationBar(
                backgroundColor: Theme.of(c).brightness == Brightness.dark
                    ? const Color(0xE00F172A)
                    : Colors.white.withValues(alpha: 0.88),
                selectedIndex: i,
                onDestinationSelected: (v) => setState(() => i = v),
                destinations: [for (final t in tabs) NavigationDestination(icon: navIcon(t.$1, t.$2), label: t.$1)],
              ),
      ),
    );
  }
}

class _IncomingCallBanner extends StatelessWidget {
  final ActiveCall call;
  final Vehicle? vehicle;
  final VoidCallback onAnswer;
  final VoidCallback onDecline;

  const _IncomingCallBanner({
    required this.call,
    required this.vehicle,
    required this.onAnswer,
    required this.onDecline,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      tint: SafarColors.ok,
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 18,
                backgroundColor: Color(0x22059669),
                child: Icon(Icons.ring_volume, color: SafarColors.ok, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Incoming Masked Call • ${vehicle?.reg ?? ""}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text('${call.callerLabel} wants to reach you', style: const TextStyle(fontSize: 12.5, color: SafarColors.inkMuted)),
                  ],
                ),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: SafarColors.danger),
                onPressed: onDecline,
                icon: const Icon(Icons.call_end, size: 17),
                label: const Text('Decline'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: SafarColors.ok),
                onPressed: onAnswer,
                icon: const Icon(Icons.call, size: 17),
                label: const Text('Answer'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class ReportPage extends StatefulWidget {
  const ReportPage({super.key});
  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  final reg = TextEditingController(), desc = TextEditingController();
  Vehicle? found;
  bool checked = false;
  String? issue;

  @override
  void dispose() {
    reg.dispose();
    desc.dispose();
    super.dispose();
  }

  void _lookup(SafarService s) {
    setState(() {
      found = validReg(reg.text) ? s.lookup(reg.text) : null;
      checked = true;
    });
  }

  @override
  Widget build(BuildContext c) {
    final s = c.watch<SafarService>();
    final isOwn = found != null && s.isMyVehicle(found!);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Contact Vehicle by Plate Number', style: Theme.of(c).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              const Text(
                'Type 1234 or an MH plate (e.g. MH 03 EF 1234) or pick from the quick combo to alert, chat, or call.',
                style: TextStyle(color: SafarColors.inkMuted, fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Autocomplete<Vehicle>(
                      displayStringForOption: (v) => v.reg,
                      optionsBuilder: (val) => s.searchVehicles(val.text),
                      onSelected: (v) {
                        reg.text = v.reg;
                        setState(() {
                          found = v;
                          checked = true;
                        });
                      },
                      fieldViewBuilder: (ctx, ctrl, focus, onSubmit) {
                        return TextField(
                          controller: ctrl,
                          focusNode: focus,
                          textCapitalization: TextCapitalization.characters,
                          onChanged: (txt) {
                            reg.text = txt;
                            setState(() {
                              found = null;
                              checked = false;
                            });
                          },
                          onSubmitted: (_) => _lookup(s),
                          decoration: const InputDecoration(
                            labelText: 'Search MH plate or 1234',
                            prefixIcon: Icon(Icons.search, size: 18),
                          ),
                        );
                      },
                      optionsViewBuilder: (ctx, onSelected, options) => Align(
                        alignment: Alignment.topLeft,
                        child: Material(
                          elevation: 4,
                          borderRadius: BorderRadius.circular(12),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 220, maxWidth: 420),
                            child: ListView(
                              padding: EdgeInsets.zero,
                              shrinkWrap: true,
                              children: [
                                for (final v in options)
                                  ListTile(
                                    dense: true,
                                    leading: const Icon(Icons.directions_car_outlined, size: 18, color: SafarColors.primary),
                                    title: Text(v.reg, style: const TextStyle(fontWeight: FontWeight.w600)),
                                    subtitle: Text([v.make, v.colour].where((e) => e.isNotEmpty).join(' • ')),
                                    onTap: () => onSelected(v),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(onPressed: () => _lookup(s), icon: const Icon(Icons.search), label: const Text('Find')),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final v in s.db.vehicles)
                    ActionChip(
                      avatar: Icon(
                        s.isMyVehicle(v) ? Icons.person_pin : Icons.directions_car_outlined,
                        size: 15,
                        color: SafarColors.primary,
                      ),
                      label: Text('${v.reg} (${v.make})', style: const TextStyle(fontSize: 11.5)),
                      onPressed: () {
                        reg.text = v.reg;
                        setState(() {
                          found = v;
                          checked = true;
                        });
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
        if (checked && found == null)
          const GlassCard(
            margin: EdgeInsets.only(top: 12),
            tint: SafarColors.danger,
            child: Text('This vehicle is not registered on SAFAR yet (or the number is invalid). Owner details cannot be accessed.'),
          ),
        if (found != null && isOwn)
          GlassCard(
            margin: const EdgeInsets.only(top: 12),
            tint: SafarColors.primary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.directions_car, color: SafarColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('This is your vehicle (${found!.reg})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Status: ${verificationLabel[found!.verification]} • Pass: ${found!.passCode}',
                  style: const TextStyle(color: SafarColors.inkMuted, fontSize: 13),
                ),
                const SizedBox(height: 10),
                FilledButton.tonalIcon(
                  icon: const Icon(Icons.qr_code_2, size: 18),
                  label: const Text('Open Windshield Pass'),
                  onPressed: () => showVehiclePassDialog(c, found!),
                ),
              ],
            ),
          ),
        if (found != null && !isOwn) ...[
          const SizedBox(height: 12),
          GlassCard(
            tint: SafarColors.accent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: Color(0x180F766E),
                    child: Icon(Icons.verified_user_outlined, color: SafarColors.accent),
                  ),
                  title: Text('Registered Vehicle: ${maskReg(found!.reg)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    [found!.make, found!.colour].where((e) => e.isNotEmpty).join(' • '),
                    style: const TextStyle(color: SafarColors.inkMuted),
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      icon: const Icon(Icons.chat_bubble_outline, size: 18),
                      label: const Text('Chat Privately'),
                      onPressed: () {
                        try {
                          final t = s.openOrCreateChat(found!.reg);
                          Navigator.push(c, MaterialPageRoute(builder: (_) => RelayChatScreen(threadId: t.id)));
                        } catch (e) {
                          toast(c, '$e');
                        }
                      },
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.call_outlined, size: 18),
                      label: const Text('Masked Voice Call'),
                      onPressed: () => startAndOpenCallDialog(c, found!),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Report Parking / Vehicle Issue', style: Theme.of(c).textTheme.titleSmall),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in issueTypes)
                      ChoiceChip(label: Text(t), selected: issue == t, onSelected: (_) => setState(() => issue = t)),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: desc,
                  maxLength: 250,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Location or details (optional)'),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.send),
                    label: const Text('Send Anonymous Alert'),
                    onPressed: () async {
                      if (issue == null) return toast(c, 'Select an issue.');
                      if (!await confirm(c, 'Send "$issue" alert for ${maskReg(found!.reg)}?')) return;
                      try {
                        final r = s.submit(found!.reg, issue!, desc.text);
                        if (!c.mounted) return;
                        await showDialog(
                          context: c,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Alert sent'),
                            content: Text('Reference: ${r.ref}\n\nThe vehicle owner and authorized drivers were notified without seeing your identity.'),
                            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
                          ),
                        );
                        if (!mounted) return;
                        setState(() {
                          reg.clear();
                          desc.clear();
                          found = null;
                          checked = false;
                          issue = null;
                        });
                      } catch (e) {
                        if (c.mounted) toast(c, '$e');
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class Dashboard extends StatelessWidget {
  const Dashboard({super.key});
  @override
  Widget build(BuildContext c) {
    final s = c.watch<SafarService>();
    final rs = s.myReports();
    final chats = s.myChats();
    final u = s.me!;
    final verifyColor = switch (u.verification) {
      VerificationStatus.verified => SafarColors.ok,
      VerificationStatus.pending => SafarColors.warn,
      VerificationStatus.rejected => SafarColors.danger,
    };

    Widget stat(String l, int n, IconData icon) => Expanded(
          child: GlassCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Icon(icon, color: SafarColors.primary, size: 20),
                const SizedBox(height: 6),
                Text('$n', style: Theme.of(c).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
                Text(l, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: SafarColors.inkMuted)),
              ],
            ),
          ),
        );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GlassCard(
          tint: SafarColors.primary,
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Welcome, ${u.name}', style: Theme.of(c).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  GlassPill('Account: ${verificationLabel[u.verification]}', icon: Icons.verified_user_outlined, color: verifyColor),
                ],
              ),
              FilledButton.icon(
                icon: const Icon(Icons.add_circle_outline),
                label: const Text('Register Vehicle & Pass'),
                onPressed: () => showVehicleRegistrationSheet(c),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            stat('My Vehicles', s.myVehicles().length, Icons.directions_car_outlined),
            const SizedBox(width: 10),
            stat('Incoming Alerts', rs.length, Icons.warning_amber_rounded),
            const SizedBox(width: 10),
            stat('Vehicle Chats', chats.length, Icons.chat_bubble_outline),
          ],
        ),
        const SizedBox(height: 16),
        Text('Alerts on your vehicles', style: Theme.of(c).textTheme.titleSmall),
        const SizedBox(height: 8),
        if (rs.isEmpty)
          const GlassCard(child: Text('No alerts on your vehicles right now.', style: TextStyle(color: SafarColors.inkMuted))),
        for (final r in rs.take(6)) ReportTile(r),
      ],
    );
  }
}

class ReportTile extends StatelessWidget {
  final Report r;
  const ReportTile(this.r, {super.key});
  @override
  Widget build(BuildContext c) => GlassCard(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        onTap: () => showReport(c, r),
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(r.flagged ? Icons.flag : Icons.warning_amber_rounded, color: r.flagged ? SafarColors.danger : SafarColors.warn),
          title: Text('${r.issue} • ${r.ref}', style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text('${statusLabel[r.status]} • ${r.at.toLocal().toString().substring(0, 16)}', style: const TextStyle(color: SafarColors.inkMuted)),
          trailing: const Icon(Icons.chevron_right),
        ),
      );
}

void showReport(BuildContext c, Report r) =>
    showModalBottomSheet(context: c, isScrollControlled: true, builder: (_) => ReportSheet(r));

class ReportSheet extends StatelessWidget {
  final Report r;
  const ReportSheet(this.r, {super.key});
  @override
  Widget build(BuildContext c) {
    final s = c.watch<SafarService>();
    final v = s.vehicle(r.vehicleId);
    final linkedChat = s.db.chats.where((t) => t.vehicleId == r.vehicleId && (t.reportId == r.id || t.reporterId == r.reporterId)).firstOrNull;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(r.ref, style: Theme.of(c).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text('Vehicle: ${v?.reg ?? '-'}'),
          Text('Issue: ${r.issue}'),
          if (r.desc.isNotEmpty) Text('Note: ${r.desc}', style: const TextStyle(color: SafarColors.inkMuted)),
          const SizedBox(height: 6),
          GlassPill('Status: ${statusLabel[r.status]}'),
          if (r.flagged) ...[
            const SizedBox(height: 6),
            GlassPill('Flagged: ${r.flagReason}', color: SafarColors.danger),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final n in s.nextStatuses(r))
                if (s.me!.role != Role.admin)
                  FilledButton(
                    onPressed: () => run(c, () {
                      s.setStatus(r, n);
                      Navigator.pop(c);
                    }),
                    child: Text('Mark ${statusLabel[n]}'),
                  ),
              if (linkedChat != null)
                FilledButton.tonalIcon(
                  icon: const Icon(Icons.chat_bubble_outline, size: 18),
                  label: const Text('Open Chat'),
                  onPressed: () {
                    Navigator.pop(c);
                    Navigator.push(c, MaterialPageRoute(builder: (_) => RelayChatScreen(threadId: linkedChat.id)));
                  },
                ),
              if (s.me!.role == Role.admin && r.flagged) ...[
                FilledButton(
                  onPressed: () => run(c, () {
                    s.moderate(r, reject: true);
                    Navigator.pop(c);
                  }),
                  child: const Text('Reject'),
                ),
                OutlinedButton(
                  onPressed: () => run(c, () {
                    s.moderate(r, reject: false);
                    Navigator.pop(c);
                  }),
                  child: const Text('Dismiss flag'),
                ),
              ] else if (!r.flagged)
                OutlinedButton(
                  onPressed: () {
                    s.flag(r, 'Flagged by ${s.me!.role.name}');
                    Navigator.pop(c);
                  },
                  child: const Text('Flag as spam/abuse'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class AlertsPage extends StatelessWidget {
  const AlertsPage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = c.watch<SafarService>();
    final admin = s.me!.role == Role.admin;
    final rs = s.myReports().where((r) => !admin || r.flagged).toList();
    if (rs.isEmpty) return empty(admin ? 'No flagged reports to moderate.' : 'No alerts for your vehicles yet.');
    return ListView(padding: const EdgeInsets.all(16), children: [for (final r in rs) ReportTile(r)]);
  }
}

class VehiclesPage extends StatelessWidget {
  const VehiclesPage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = c.watch<SafarService>();
    final vs = s.myVehicles();
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Register vehicle'),
        onPressed: () => showVehicleRegistrationSheet(c),
      ),
      body: vs.isEmpty
          ? empty('No vehicles registered yet. Tap "Register vehicle" to upload papers and submit for Admin verification.')
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
              children: [for (final v in vs) _VehicleCard(v: v)],
            ),
    );
  }
}

class _VehicleCard extends StatelessWidget {
  final Vehicle v;
  const _VehicleCard({required this.v});

  @override
  Widget build(BuildContext c) {
    final s = c.watch<SafarService>();
    final verifyColor = switch (v.verification) {
      VerificationStatus.verified => SafarColors.ok,
      VerificationStatus.pending => SafarColors.warn,
      VerificationStatus.rejected => SafarColors.danger,
    };
    final activeDrivers = s.db.drivers.where((d) => d.vehicleId == v.id && d.active).toList();

    return GlassCard(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                backgroundColor: Color(0x181D4ED8),
                child: Icon(Icons.directions_car, color: SafarColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(v.nick.isEmpty ? v.reg : '${v.nick} (${v.reg})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    Text([v.make, v.colour, v.passCode].where((e) => e.isNotEmpty).join(' • '), style: const TextStyle(color: SafarColors.inkMuted, fontSize: 12.5)),
                  ],
                ),
              ),
              GlassPill(verificationLabel[v.verification]!, icon: Icons.verified_user_outlined, color: verifyColor),
              IconButton(
                tooltip: 'Remove vehicle',
                icon: const Icon(Icons.delete_outline, color: SafarColors.danger),
                onPressed: () async {
                  if (await confirm(c, 'Remove ${v.reg}?') && c.mounted) run(c, () => s.removeVehicle(v));
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (v.docs.isEmpty)
            const Text('No vehicle papers uploaded yet.', style: TextStyle(fontSize: 12.5, color: SafarColors.inkMuted))
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final d in v.docs)
                  InputChip(
                    avatar: const Icon(Icons.description_outlined, size: 16, color: SafarColors.ok),
                    label: Text('${d.docType}: ${d.fileName}', style: const TextStyle(fontSize: 12)),
                    onDeleted: () => run(c, () => s.removeVehicleDoc(v, d.id)),
                  ),
              ],
            ),
          if (activeDrivers.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final d in activeDrivers)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.badge_outlined, size: 18, color: SafarColors.inkMuted),
                title: Text('Driver: ${s.user(d.userId)?.name ?? d.userId}'),
                subtitle: Text(d.perms.join(', '), style: const TextStyle(fontSize: 12)),
                trailing: TextButton(onPressed: () => run(c, () => s.revoke(d)), child: const Text('Revoke')),
              ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                icon: const Icon(Icons.qr_code_2, size: 18),
                label: const Text('View Pass'),
                onPressed: () => showVehiclePassDialog(c, v),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.upload_file, size: 18),
                label: const Text('Upload Paper'),
                onPressed: () => showAttachDocDialog(c, v),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.person_add_outlined, size: 18),
                label: const Text('Add Driver'),
                onPressed: () => addDriverDialog(c, v),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

void addDriverDialog(BuildContext c, Vehicle v) {
  final s = c.read<SafarService>();
  String? uid;
  bool ack = true, res = false;
  showDialog(
    context: c,
    builder: (ctx) => StatefulBuilder(
      builder: (_, set) => AlertDialog(
        title: const Text('Add authorized driver'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              hint: const Text('Select driver'),
              items: [for (final u in s.db.users.where((u) => u.role == Role.driver)) DropdownMenuItem(value: u.id, child: Text(u.name))],
              onChanged: (x) => uid = x,
            ),
            CheckboxListTile(title: const Text('Can acknowledge'), value: ack, onChanged: (x) => set(() => ack = x!)),
            CheckboxListTile(title: const Text('Can resolve'), value: res, onChanged: (x) => set(() => res = x!)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => run(c, () {
              if (uid == null) throw 'Choose a driver.';
              s.addDriver(v, uid!, [if (ack) 'acknowledge', if (res) 'resolve']);
              Navigator.pop(ctx);
            }),
            child: const Text('Add'),
          ),
        ],
      ),
    ),
  );
}

class AdminVerificationPage extends StatelessWidget {
  const AdminVerificationPage({super.key});

  @override
  Widget build(BuildContext c) {
    final s = c.watch<SafarService>();
    final reqs = s.db.verifications;
    if (reqs.isEmpty) return empty('No account or vehicle verification requests.');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [for (final req in reqs) _VerificationRequestCard(req: req)],
    );
  }
}

class _VerificationRequestCard extends StatelessWidget {
  final VerificationRequest req;
  const _VerificationRequestCard({required this.req});

  @override
  Widget build(BuildContext c) {
    final s = c.watch<SafarService>();
    final u = s.user(req.userId);
    final statusColor = switch (req.status) {
      VerificationStatus.verified => SafarColors.ok,
      VerificationStatus.pending => SafarColors.warn,
      VerificationStatus.rejected => SafarColors.danger,
    };

    return GlassCard(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: statusColor.withValues(alpha: 0.14),
                child: Icon(req.kind == 'account' ? Icons.person_outline : Icons.directions_car_outlined, color: statusColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(req.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    Text(
                      'Applicant: ${u?.name ?? req.userId} (${u?.email ?? '-'}) • ${req.submittedAt.toLocal().toString().substring(0, 16)}',
                      style: const TextStyle(color: SafarColors.inkMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              GlassPill(verificationLabel[req.status]!, color: statusColor),
            ],
          ),
          const SizedBox(height: 10),
          Text('Submitted Documents (${req.docs.length})', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(height: 6),
          if (req.docs.isEmpty)
            const Text('No documents attached.', style: TextStyle(color: SafarColors.danger, fontSize: 12.5))
          else
            Column(
              children: [
                for (final d in req.docs)
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: Theme.of(c).brightness == Brightness.dark
                          ? Colors.white.withValues(alpha: 0.06)
                          : Colors.white.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: Theme.of(c).brightness == Brightness.dark
                            ? SafarColors.darkBorder
                            : SafarColors.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.description_outlined, size: 18, color: SafarColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${d.docType} • ${d.fileName}'
                            '${d.docNumber.isNotEmpty ? " • #${d.docNumber}" : ""}'
                            '${d.expiry.isNotEmpty ? " • Exp ${d.expiry}" : ""}',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          if (req.adminNote.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('Admin note: ${req.adminNote}', style: const TextStyle(fontSize: 12.5, color: SafarColors.inkMuted)),
          ],
          if (req.status == VerificationStatus.pending) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  icon: const Icon(Icons.check, size: 18),
                  label: const Text('Approve & Verify'),
                  onPressed: () => run(c, () => s.reviewVerification(req, approve: true)),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.close, size: 18),
                  label: const Text('Reject'),
                  onPressed: () => _rejectDialog(c, s, req),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _rejectDialog(BuildContext c, SafarService s, VerificationRequest req) {
    final note = TextEditingController();
    showDialog(
      context: c,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject Verification'),
        content: TextField(controller: note, decoration: const InputDecoration(labelText: 'Reason (e.g. Blurry RC image)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              run(c, () => s.reviewVerification(req, approve: false, note: note.text));
              Navigator.pop(ctx);
            },
            child: const Text('Reject'),
          ),
        ],
      ),
    );
  }
}

class NotifPage extends StatelessWidget {
  const NotifPage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = c.watch<SafarService>();
    final ns = s.myNotifs();
    if (ns.isEmpty) return empty('No notifications.');
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final n in ns)
          GlassCard(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            onTap: () {
              s.markRead(n);
              final call = s.activeCallById(n.reportId);
              if (call != null) {
                openActiveCallDialog(c, call.id);
                return;
              }
              final chat = s.db.chats.where((t) => t.id == n.reportId || t.reportId == n.reportId).firstOrNull;
              if (chat != null) {
                Navigator.push(c, MaterialPageRoute(builder: (_) => RelayChatScreen(threadId: chat.id)));
                return;
              }
              final r = s.db.reports.where((r) => r.id == n.reportId);
              if (r.isNotEmpty && s.myReports().contains(r.first)) showReport(c, r.first);
            },
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(n.read ? Icons.drafts_outlined : Icons.mark_email_unread_outlined, color: SafarColors.primary),
              title: Text(n.title),
              subtitle: Text(n.at.toLocal().toString().substring(0, 16), style: const TextStyle(color: SafarColors.inkMuted)),
            ),
          ),
      ],
    );
  }
}

class AdminUsers extends StatelessWidget {
  const AdminUsers({super.key});
  @override
  Widget build(BuildContext c) {
    final s = c.watch<SafarService>();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Registered Accounts', style: Theme.of(c).textTheme.titleMedium),
              for (final u in s.db.users.where((u) => u.role != Role.admin))
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(u.name),
                  subtitle: Text('${u.role.name} • ${verificationLabel[u.verification]} • ${u.email}', style: const TextStyle(color: SafarColors.inkMuted, fontSize: 12.5)),
                  value: u.active,
                  onChanged: (v) => run(c, () => s.setActive(u, v)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Recent Activity & Call Logs', style: Theme.of(c).textTheme.titleMedium),
              for (final cl in s.db.calls.take(5))
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.call_outlined, size: 18, color: SafarColors.primary),
                  title: Text('${cl.callerAlias} -> ${cl.calleeAlias} (${cl.durationSec}s)'),
                  subtitle: Text(cl.at.toLocal().toString().substring(0, 16)),
                ),
              for (final a in s.db.audits.take(15))
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text('${a.action}: ${a.detail}'),
                  subtitle: Text('${a.actor} • ${a.at.toLocal().toString().substring(0, 16)}'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class HelpPage extends StatelessWidget {
  const HelpPage({super.key});
  @override
  Widget build(BuildContext c) => ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('How SAFAR works', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                SizedBox(height: 10),
                Text(
                  '1. Contact any registered vehicle using only its registration plate number (e.g. MH 00 EF 9012) via alert, private chat, or masked voice call.\n'
                  '2. Owners can register vehicles, upload RC/Insurance/PUC papers, and generate a windshield QR Pass.\n'
                  '3. New accounts and vehicle registrations go to the Admin Panel verification queue so documents can be inspected and approved.\n\n'
                  'Privacy: Personal phone numbers and emails are never shared between callers/reporters and vehicle owners.\n'
                  'Local prototype note: Data & call signaling run locally via shared_preferences and the local sync server.',
                  style: TextStyle(color: SafarColors.inkMuted, height: 1.45),
                ),
              ],
            ),
          ),
        ],
      );
}
