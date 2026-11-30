import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'call_audio.dart';
import 'models.dart';
import 'service.dart';
import 'theme_glass.dart';

class RelayChatListPage extends StatefulWidget {
  const RelayChatListPage({super.key});

  @override
  State<RelayChatListPage> createState() => _RelayChatListPageState();
}

class _RelayChatListPageState extends State<RelayChatListPage> {
  final _target = TextEditingController();

  @override
  void dispose() {
    _target.dispose();
    super.dispose();
  }

  void _startChat([String? regOverride]) {
    final s = context.read<SafarService>();
    final plate = regOverride ?? _target.text;
    try {
      final t = s.openOrCreateChat(plate);
      _target.clear();
      Navigator.push(context, MaterialPageRoute(builder: (_) => RelayChatScreen(threadId: t.id)));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SafarService>();
    final threads = s.myChats();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GlassCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.lock_outline, size: 18, color: SafarColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Message Any Vehicle Owner', style: Theme.of(context).textTheme.titleMedium),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Type 1234 or an MH plate (e.g. MH 03 EF 1234) or pick from the list to chat or call.',
                style: TextStyle(color: SafarColors.inkMuted, fontSize: 12.5),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Autocomplete<Vehicle>(
                      displayStringForOption: (v) => v.reg,
                      optionsBuilder: (val) => s.searchVehicles(val.text, excludeMine: true),
                      onSelected: (v) => _startChat(v.reg),
                      fieldViewBuilder: (ctx, ctrl, focus, onSubmit) {
                        ctrl.addListener(() {
                          if (_target.text != ctrl.text) _target.text = ctrl.text;
                        });
                        return TextField(
                          controller: ctrl,
                          focusNode: focus,
                          textCapitalization: TextCapitalization.characters,
                          onSubmitted: (_) => _startChat(ctrl.text),
                          decoration: const InputDecoration(
                            hintText: 'Search MH plate or 1234...',
                            prefixIcon: Icon(Icons.search, size: 18),
                            isDense: true,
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
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _startChat,
                    icon: const Icon(Icons.chat_bubble_outline, size: 18),
                    label: const Text('Chat'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final v in s.db.vehicles.where((x) => x.ownerId != s.me?.id))
                    ActionChip(
                      avatar: const Icon(Icons.directions_car_outlined, size: 15, color: SafarColors.primary),
                      label: Text('${v.reg} (${v.make})', style: const TextStyle(fontSize: 11.5)),
                      onPressed: () => _startChat(v.reg),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('Conversations (${threads.length})', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        if (threads.isEmpty)
          const GlassCard(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Text(
                'No conversations yet. Enter a vehicle number above to message its owner anonymously.',
                textAlign: TextAlign.center,
                style: TextStyle(color: SafarColors.inkMuted),
              ),
            ),
          ),
        for (final t in threads) _ThreadTile(thread: t),
      ],
    );
  }
}

class _ThreadTile extends StatelessWidget {
  final ChatThread thread;
  const _ThreadTile({required this.thread});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SafarService>();
    final v = s.vehicle(thread.vehicleId);
    final isOwnerSide = s.isOwnerOrDriverForThread(thread);
    final peerTitle = isOwnerSide ? '${thread.reporterAlias} (${v?.reg ?? "Vehicle"})' : thread.ownerAlias;
    final last = thread.messages.isNotEmpty ? thread.messages.last : null;

    return GlassCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RelayChatScreen(threadId: thread.id))),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: SafarColors.primary.withValues(alpha: 0.12),
            child: Icon(isOwnerSide ? Icons.person_outline : Icons.directions_car_outlined, color: SafarColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(peerTitle, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                    ),
                    const SizedBox(width: 8),
                    if (v != null && v.make.isNotEmpty)
                      Text(v.make, style: const TextStyle(fontSize: 11.5, color: SafarColors.inkMuted)),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  last?.text ?? 'Chat opened',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: SafarColors.inkMuted, fontSize: 13),
                ),
              ],
            ),
          ),
          if (v != null && (thread.reporterId != 'anon' || !isOwnerSide))
            IconButton(
              tooltip: 'Masked voice call',
              icon: const Icon(Icons.call_outlined, color: SafarColors.primary),
              onPressed: () => startAndOpenCallDialog(context, v, thread: isOwnerSide ? thread : null),
            ),
        ],
      ),
    );
  }
}

class RelayChatScreen extends StatefulWidget {
  final String threadId;
  const RelayChatScreen({super.key, required this.threadId});

  @override
  State<RelayChatScreen> createState() => _RelayChatScreenState();
}

class _RelayChatScreenState extends State<RelayChatScreen> {
  final _msg = TextEditingController();
  final _scroll = ScrollController();
  int _lastCount = 0;

  @override
  void dispose() {
    _msg.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SafarService>();
    final thread = s.db.chats.where((t) => t.id == widget.threadId).firstOrNull;
    if (thread == null) {
      return GlassBackdrop(
        child: Scaffold(appBar: AppBar(title: const Text('Vehicle Chat')), body: const Center(child: Text('Conversation unavailable.'))),
      );
    }
    if (thread.messages.length != _lastCount) {
      _lastCount = thread.messages.length;
      _scrollToBottom();
    }
    final v = s.vehicle(thread.vehicleId);
    final isOwnerSide = s.isOwnerOrDriverForThread(thread);
    final headerName = isOwnerSide ? thread.reporterAlias : thread.ownerAlias;
    final quickReplies = isOwnerSide
        ? const ['Thanks, checking now!', 'On my way in 2 mins', 'Moving vehicle shortly']
        : const ['Blocking gate / driveway', 'Headlights left on', 'Please move, tow risk'];

    void send(String text) {
      try {
        s.sendChatMessage(thread, text);
        _msg.clear();
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }

    return GlassBackdrop(
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(headerName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              Text(
                'Private identity • ${v != null ? maskReg(v.reg) : "Vehicle"}',
                style: const TextStyle(fontSize: 11.5, color: SafarColors.accent),
              ),
            ],
          ),
          actions: [
            if (v != null && (thread.reporterId != 'anon' || !isOwnerSide))
              IconButton(
                tooltip: 'Masked voice call',
                icon: const Icon(Icons.call_outlined, color: SafarColors.primary),
                onPressed: () => startAndOpenCallDialog(context, v, thread: isOwnerSide ? thread : null),
              ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    itemCount: thread.messages.length,
                    itemBuilder: (context, idx) {
                      final m = thread.messages[idx];
                      if (m.isSystem) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Center(child: GlassPill(m.text, icon: Icons.shield_outlined, color: SafarColors.inkMuted)),
                        );
                      }
                      final isMine = isOwnerSide ? !m.fromReporter : m.fromReporter;
                      return Align(
                        alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 460),
                          child: GlassCard(
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            radius: 16,
                            tint: isMine ? SafarColors.primary : null,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.senderAlias,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: isMine ? SafarColors.primary : SafarColors.inkMuted,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(m.text, style: const TextStyle(fontSize: 14.5)),
                                const SizedBox(height: 3),
                                Text(
                                  m.at.toLocal().toString().substring(11, 16),
                                  style: const TextStyle(fontSize: 10.5, color: SafarColors.inkMuted),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: Row(
                    children: [
                      for (final q in quickReplies)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(label: Text(q, style: const TextStyle(fontSize: 12)), onPressed: () => send(q)),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 14),
                  child: GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    radius: 24,
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _msg,
                            minLines: 1,
                            maxLines: 3,
                            onSubmitted: send,
                            decoration: const InputDecoration(
                              hintText: 'Write a message (identity stays hidden)...',
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                            ),
                          ),
                        ),
                        IconButton.filled(onPressed: () => send(_msg.text), icon: const Icon(Icons.send_rounded)),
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
}

void startAndOpenCallDialog(BuildContext context, Vehicle v, {ChatThread? thread}) {
  final s = context.read<SafarService>();
  try {
    final call = s.startMaskedCall(v, thread: thread);
    openActiveCallDialog(context, call.id);
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
  }
}

void openActiveCallDialog(BuildContext context, String callId) {
  showDialog(
    context: context,
    barrierDismissible: true,
    builder: (_) => _LiveMaskedCallDialog(callId: callId),
  );
}

class _LiveMaskedCallDialog extends StatefulWidget {
  final String callId;
  const _LiveMaskedCallDialog({required this.callId});

  @override
  State<_LiveMaskedCallDialog> createState() => _LiveMaskedCallDialogState();
}

class _LiveMaskedCallDialogState extends State<_LiveMaskedCallDialog> {
  Timer? _tick;
  Timer? _ringTimer;
  Timer? _iceFlushTimer;
  final RtcCallSession _rtc = createRtcCallSession();
  final List<String> _queuedIce = [];
  bool _muted = false;
  bool _speaker = true;
  bool _rtcStarted = false;
  bool _syncingRtc = false;
  bool _answerApplied = false;
  bool _connectedTonePlayed = false;
  int _appliedIceCount = 0;

  @override
  void initState() {
    super.initState();
    playRingBeep();
    _ringTimer = Timer.periodic(const Duration(milliseconds: 2200), (_) {
      if (!mounted) return;
      final call = context.read<SafarService>().activeCallById(widget.callId);
      if (call?.status == CallStatus.ringing) {
        playRingBeep();
      }
    });
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncRtc());
  }

  @override
  void dispose() {
    _tick?.cancel();
    _ringTimer?.cancel();
    _iceFlushTimer?.cancel();
    _rtc.dispose();
    super.dispose();
  }

  void _queueLocalIce(String candidateJson, {required bool isCaller}) {
    if (!mounted) return;
    _queuedIce.add(candidateJson);
    _iceFlushTimer?.cancel();
    _iceFlushTimer = Timer(const Duration(milliseconds: 160), () {
      if (!mounted || _queuedIce.isEmpty) return;
      final s = context.read<SafarService>();
      final call = s.activeCallById(widget.callId);
      if (call == null) return;
      final batch = List<String>.from(_queuedIce);
      _queuedIce.clear();
      s.addCallIceBatch(call, batch, isCaller: isCaller);
    });
  }

  Future<void> _syncRtc() async {
    if (!mounted || _syncingRtc) return;
    _syncingRtc = true;
    try {
      final s = context.read<SafarService>();
      final call = s.activeCallById(widget.callId);
      if (call == null || call.status == CallStatus.ended || call.status == CallStatus.declined) return;
      final isCallee = s.isCalleeForCall(call);

      if (!isCallee && !_rtcStarted) {
        _rtcStarted = true;
        final offer = await _rtc.startCaller((ice) => _queueLocalIce(ice, isCaller: true));
        if (offer != null && mounted) {
          final latest = s.activeCallById(widget.callId);
          if (latest != null) s.setCallOffer(latest, offer);
        }
      }
      if (!isCallee && call.answerSdp.isNotEmpty && !_answerApplied) {
        _answerApplied = true;
        await _rtc.applyAnswer(call.answerSdp);
      }
      if (isCallee && call.status == CallStatus.connected && !_rtcStarted && call.offerSdp.isNotEmpty) {
        _rtcStarted = true;
        final ans = await _rtc.answerOffer(call.offerSdp, (ice) => _queueLocalIce(ice, isCaller: false));
        if (ans != null && mounted) {
          final latest = s.activeCallById(widget.callId);
          if (latest != null) s.setCallAnswerSdp(latest, ans);
        }
      }
      final remoteIce = isCallee ? call.callerIce : call.calleeIce;
      while (_appliedIceCount < remoteIce.length) {
        await _rtc.addIceCandidate(remoteIce[_appliedIceCount]);
        _appliedIceCount++;
      }
    } finally {
      _syncingRtc = false;
    }
  }

  String _formatClock(ActiveCall call) {
    if (call.status != CallStatus.connected || call.connectedAt == null) return '00:00';
    final sec = DateTime.now().difference(call.connectedAt!).inSeconds;
    final safe = sec < 0 ? 0 : sec;
    return '${(safe ~/ 60).toString().padLeft(2, '0')}:${(safe % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SafarService>();
    final call = s.activeCallById(widget.callId);
    if (call == null) {
      return AlertDialog(
        content: const Text('Call not found.'),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
      );
    }
    final v = s.vehicle(call.vehicleId);
    final isCallee = s.isCalleeForCall(call);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncRtc());
    if (call.status == CallStatus.connected && !_connectedTonePlayed) {
      _connectedTonePlayed = true;
      playConnectTone();
    }
    final peerTitle = isCallee ? call.callerLabel : call.calleeLabel;
    final statusText = switch (call.status) {
      CallStatus.ringing => isCallee ? 'Incoming private call...' : 'Ringing (${call.calleeLabel} notified)...',
      CallStatus.connected => 'Connected • ${_formatClock(call)}${_rtc.hasLiveAudio ? " • Voice Live" : ""}',
      CallStatus.declined => 'Call declined',
      CallStatus.ended => 'Call ended',
    };
    final statusColor = switch (call.status) {
      CallStatus.ringing => SafarColors.warn,
      CallStatus.connected => SafarColors.ok,
      CallStatus.declined => SafarColors.danger,
      CallStatus.ended => SafarColors.inkMuted,
    };
    final finished = call.status == CallStatus.ended || call.status == CallStatus.declined;

    return Dialog(
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: GlassCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const GlassPill('Private Masked Voice Call', icon: Icons.security),
                  const Spacer(),
                  if (!finished)
                    IconButton(
                      tooltip: 'Minimize (keep call active)',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.keyboard_arrow_down),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              CircleAvatar(
                radius: 36,
                backgroundColor: SafarColors.primary.withValues(alpha: 0.12),
                child: Icon(
                  isCallee ? Icons.person_outline : Icons.directions_car_filled,
                  size: 34,
                  color: SafarColors.primary,
                ),
              ),
              const SizedBox(height: 14),
              Text(peerTitle, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              if (v != null) ...[
                const SizedBox(height: 2),
                Text('Vehicle ${maskReg(v.reg)}', style: const TextStyle(fontSize: 12.5, color: SafarColors.inkMuted)),
              ],
              const SizedBox(height: 6),
              Text(statusText, textAlign: TextAlign.center, style: TextStyle(color: statusColor, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              const Text('Phone numbers & personal names stay hidden', style: TextStyle(fontSize: 12, color: SafarColors.inkMuted)),
              const SizedBox(height: 22),
              if (finished)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
                )
              else if (isCallee && call.status == CallStatus.ringing)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: SafarColors.danger, foregroundColor: Colors.white),
                      onPressed: () {
                        playEndTone();
                        s.declineCall(call);
                        Navigator.pop(context);
                      },
                      icon: const Icon(Icons.call_end),
                      label: const Text('Decline'),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: SafarColors.ok, foregroundColor: Colors.white),
                      onPressed: () {
                        s.answerCall(call);
                        _syncRtc();
                      },
                      icon: const Icon(Icons.call),
                      label: const Text('Answer'),
                    ),
                  ],
                )
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton.filledTonal(
                      onPressed: () {
                        setState(() => _muted = !_muted);
                        _rtc.setMuted(_muted);
                      },
                      icon: Icon(_muted ? Icons.mic_off : Icons.mic),
                      tooltip: 'Mute',
                    ),
                    IconButton.filled(
                      style: IconButton.styleFrom(backgroundColor: SafarColors.danger, foregroundColor: Colors.white),
                      onPressed: () {
                        playEndTone();
                        s.endCall(call);
                        Navigator.pop(context);
                      },
                      icon: const Icon(Icons.call_end),
                      tooltip: 'End call',
                    ),
                    IconButton.filledTonal(
                      onPressed: () {
                        setState(() => _speaker = !_speaker);
                        _rtc.setSpeaker(_speaker);
                      },
                      icon: Icon(_speaker ? Icons.volume_up : Icons.volume_down),
                      tooltip: 'Speaker',
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
