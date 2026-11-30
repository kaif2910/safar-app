import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'models.dart';
import 'repository.dart';
import 'sync_transport.dart';

const cooldownMinutes = 10;

Db seedDb() {
  final n = DateTime.now();
  final d = Db();
  d.users = [
    User('u_rep', 'Maya Nair', 'maya@demo.invalid', Role.reporter),
    User('u_rep2', 'Arjun Verma', 'arjun@demo.invalid', Role.reporter),
    User('u_o1', 'Asha Deshmukh', 'asha@demo.invalid', Role.owner),
    User('u_o2', 'Ravi Kulkarni', 'ravi@demo.invalid', Role.owner),
    User('u_o3', 'Priya Menon', 'priya@demo.invalid', Role.owner),
    User('u_d1', 'Kiran Patil', 'kiran@demo.invalid', Role.driver),
    User('u_d2', 'Meera Joshi', 'meera@demo.invalid', Role.driver),
    User('u_adm', 'Admin Desk', 'kaif282907@gmail.com', Role.admin, true, 'kaif2805'),
  ];
  d.vehicles = [
    Vehicle(
      'v1',
      'u_o1',
      'MH01AB1234',
      'Tata Nexon EV',
      'White',
      'Family car',
      [
        VehicleDoc('doc1', 'RC Book', 'rc_mh01ab1234.pdf', 'RC-MH01-8821', n.subtract(const Duration(days: 45)), expiry: '2038-05-12'),
        VehicleDoc('doc2', 'Insurance Policy', 'policy_nexon_2026.pdf', 'INS-991042', n.subtract(const Duration(days: 30)), expiry: '2027-03-31'),
      ],
      'SAF-PASS-AB1234',
      true,
      VerificationStatus.verified,
    ),
    Vehicle(
      'v2',
      'u_o1',
      'MH02CD1234',
      'Honda City',
      'Grey',
      'Office sedan',
      [
        VehicleDoc('doc3', 'RC Book', 'rc_mh02cd1234.pdf', 'RC-MH02-3410', n.subtract(const Duration(days: 90)), expiry: '2035-11-20'),
      ],
      'SAF-PASS-CD1234',
      true,
      VerificationStatus.verified,
    ),
    Vehicle(
      'v3',
      'u_o2',
      'MH03EF1234',
      'Mahindra XUV700',
      'Black',
      'Highway SUV',
      [
        VehicleDoc('doc4', 'RC Book', 'rc_mh03ef1234.pdf', 'RC-MH03-7741', n.subtract(const Duration(days: 60)), expiry: '2039-01-15'),
        VehicleDoc('doc5', 'PUC Certificate', 'puc_xuv_nov.jpg', 'PUC-44291', n.subtract(const Duration(days: 12)), expiry: '2027-05-11'),
      ],
      'SAF-PASS-EF1234',
      false,
      VerificationStatus.pending,
    ),
    Vehicle(
      'v4',
      'u_o3',
      'MH04GH1234',
      'Hyundai Creta',
      'Silver',
      'City SUV',
      [
        VehicleDoc('doc6', 'RC Book', 'rc_mh04gh1234.pdf', 'RC-MH04-5092', n.subtract(const Duration(days: 20)), expiry: '2040-08-01'),
        VehicleDoc('doc7', 'Insurance Policy', 'creta_comprehensive.pdf', 'INS-330218', n.subtract(const Duration(days: 18)), expiry: '2027-08-01'),
      ],
      'SAF-PASS-GH1234',
      true,
      VerificationStatus.verified,
    ),
  ];
  d.drivers = [
    Driver('dr1', 'v1', 'u_d1', ['view', 'acknowledge']),
    Driver('dr2', 'v3', 'u_d2', ['view', 'acknowledge', 'resolve']),
  ];
  d.reports = [
    Report('r1', 'SAF-2026-0001', 'v1', 'anon', 'Door or boot open', 'Rear door ajar near main gate.', n.subtract(const Duration(hours: 5)), Status.resolved),
    Report('r2', 'SAF-2026-0002', 'v1', 'u_rep', 'Headlights left on', 'Parked near B2 basement pillar.', n.subtract(const Duration(hours: 1))),
    Report('r3', 'SAF-2026-0003', 'v3', 'anon', 'Other', 'Spammy sample text.', n.subtract(const Duration(minutes: 30)), Status.fresh, true, 'Looks like spam'),
    Report('r4', 'SAF-2026-0004', 'v4', 'u_rep2', 'Window left open', 'Left rear window lowered ~2 inches.', n.subtract(const Duration(minutes: 18)), Status.acknowledged),
  ];
  d.notifs = [
    Notif('n1', 'u_o1', 'r2', 'Headlights left on - SAF-2026-0002', n.subtract(const Duration(hours: 1))),
    Notif('n2', 'u_o3', 'r4', 'Window left open - SAF-2026-0004', n.subtract(const Duration(minutes: 18))),
  ];
  d.chats = [
    ChatThread(
      'ch1',
      'v1',
      'u_rep',
      'Visitor #101',
      'Owner • MH01••34',
      n.subtract(const Duration(minutes: 42)),
      reportId: 'r2',
      messages: [
        ChatMessage('m1', 'SAFAR', 'Private vehicle chat opened. Phone numbers & identities remain hidden.', n.subtract(const Duration(minutes: 55)), fromReporter: true, isSystem: true),
        ChatMessage('m2', 'Visitor #101', 'Hi, your white Nexon headlights are still on near B2.', n.subtract(const Duration(minutes: 54)), fromReporter: true),
        ChatMessage('m3', 'Owner • MH01••34', 'Thank you! Sending my driver Kiran right away.', n.subtract(const Duration(minutes: 42)), fromReporter: false),
      ],
    ),
    ChatThread(
      'ch2',
      'v4',
      'u_rep2',
      'Visitor #102',
      'Owner • MH04••34',
      n.subtract(const Duration(minutes: 12)),
      reportId: 'r4',
      messages: [
        ChatMessage('m4', 'SAFAR', 'Private vehicle chat opened. Phone numbers & identities remain hidden.', n.subtract(const Duration(minutes: 17)), fromReporter: true, isSystem: true),
        ChatMessage('m5', 'Visitor #102', 'Left rear window looks slightly open — rain is starting.', n.subtract(const Duration(minutes: 16)), fromReporter: true),
        ChatMessage('m6', 'Owner • MH04••34', 'Got it, heading down now. Appreciate the heads-up!', n.subtract(const Duration(minutes: 12)), fromReporter: false),
      ],
    ),
  ];
  d.calls = [
    CallLog('cl1', 'v1', 'Visitor #101', 'Owner • MH01••34', 24, n.subtract(const Duration(minutes: 50))),
  ];
  d.verifications = [
    VerificationRequest(
      'vr1',
      'vehicle',
      'u_o2',
      'Vehicle MH03EF1234 (Mahindra XUV700)',
      n.subtract(const Duration(minutes: 25)),
      vehicleId: 'v3',
      status: VerificationStatus.pending,
      docs: [...d.vehicles[2].docs],
    ),
  ];
  d.audits = [
    Audit('u_rep', 'vehicle_chat', 'MH01••34', n.subtract(const Duration(minutes: 55))),
    Audit('u_o3', 'status', 'SAF-2026-0004 -> acknowledged', n.subtract(const Duration(minutes: 14))),
  ];
  d.seq = 16;
  return d;
}

class SafarService extends ChangeNotifier {
  SafarService(this.repo, {this.liveSync = false});
  final Repository repo;
  final bool liveSync;
  Db db = Db();
  User? me;
  Timer? _syncTimer;
  void Function()? _unsubSync;
  bool _syncing = false;
  int _pendingSaves = 0;
  bool isDarkMode = false;
  String _lastJson = '';
  Future<void> _writeChain = Future.value();

  void toggleTheme() {
    isDarkMode = !isDarkMode;
    notifyListeners();
  }

  String get serverSyncUrl {
    final r = repo;
    return r is LocalRepository ? r.syncUrl : 'Memory';
  }

  bool get isBackendReachable {
    final r = repo;
    return r is LocalRepository ? r.lastRemoteOk : true;
  }

  Future<bool> setServerSyncUrl(String? rawUrl) async {
    final r = repo;
    if (r is! LocalRepository) return false;
    final ok = await r.setCustomSyncUrl(rawUrl);
    await syncFromRepo();
    notifyListeners();
    return ok;
  }

  Future<void> init() async {
    final raw = await repo.read();
    if (raw == null) {
      db = seedDb();
      await _save();
    } else {
      try {
        db = Db.fromJson(raw);
        _lastJson = jsonEncode(db.toJson());
        notifyListeners();
      } catch (_) {
        db = seedDb();
        await _save();
      }
    }
    if (liveSync) {
      _syncTimer?.cancel();
      _syncTimer = Timer.periodic(const Duration(milliseconds: 1200), (_) => syncFromRepo());
      _unsubSync?.call();
      _unsubSync = subscribeSync(() => syncFromRepo());
    }
  }

  Future<void> syncFromRepo() async {
    if (_syncing || _pendingSaves > 0) return;
    _syncing = true;
    final snapshotBefore = _lastJson;
    try {
      final raw = await repo.read();
      if (raw == null || _pendingSaves > 0) return;
      final nextDb = Db.fromJson(raw);
      final encoded = jsonEncode(nextDb.toJson());
      if (_lastJson != snapshotBefore || encoded == _lastJson) return;
      db = nextDb;
      _lastJson = encoded;
      if (me != null) {
        me = user(me!.id) ?? me;
      }
      notifyListeners();
    } catch (_) {
      // Ignore transient parse/network errors during background poll.
    } finally {
      _syncing = false;
    }
  }

  Future<void> _save({bool mergeRemote = true}) {
    final snapshot = Db.fromJson(db.toJson());
    _lastJson = jsonEncode(snapshot.toJson());
    _pendingSaves++;
    notifyListeners();
    _writeChain = _writeChain.then((_) async {
      try {
        if (mergeRemote) {
          try {
            final remoteRaw = await repo.read();
            if (remoteRaw != null) {
              final remote = Db.fromJson(remoteRaw);
              if (_mergeInto(db, remote)) {
                _lastJson = jsonEncode(db.toJson());
                notifyListeners();
              }
              _mergeInto(snapshot, remote);
            }
          } catch (_) {}
        }
        final out = snapshot.toJson();
        _lastJson = jsonEncode(out);
        await repo.write(out);
      } finally {
        _pendingSaves--;
      }
    });
    return _writeChain;
  }

  int _callRank(CallStatus s) => switch (s) {
        CallStatus.ringing => 0,
        CallStatus.connected => 1,
        CallStatus.declined => 2,
        CallStatus.ended => 3,
      };

  bool _mergeInto(Db target, Db remote) {
    var changed = false;
    final userIds = {for (final u in target.users) u.id};
    for (final u in remote.users) {
      if (userIds.add(u.id)) {
        target.users.add(u);
        changed = true;
      }
    }
    final vehicleIds = {for (final v in target.vehicles) v.id};
    for (final v in remote.vehicles) {
      if (vehicleIds.add(v.id)) {
        target.vehicles.add(v);
        changed = true;
      }
    }
    final reportIds = {for (final r in target.reports) r.id};
    for (final r in remote.reports) {
      if (reportIds.add(r.id)) {
        target.reports.add(r);
        changed = true;
      }
    }
    final notifIds = {for (final n in target.notifs) n.id};
    for (final n in remote.notifs) {
      if (notifIds.add(n.id)) {
        target.notifs.add(n);
        changed = true;
      }
    }
    final callIds = {for (final c in target.calls) c.id};
    for (final c in remote.calls) {
      if (callIds.add(c.id)) {
        target.calls.add(c);
        changed = true;
      }
    }
    final activeMap = {for (final ac in target.activeCalls) ac.id: ac};
    for (final rac in remote.activeCalls) {
      final lac = activeMap[rac.id];
      if (lac == null) {
        target.activeCalls.add(rac);
        changed = true;
      } else {
        if (_callRank(rac.status) > _callRank(lac.status)) {
          lac.status = rac.status;
          lac.connectedAt = rac.connectedAt ?? lac.connectedAt;
          lac.endedAt = rac.endedAt ?? lac.endedAt;
          changed = true;
        }
        if (lac.offerSdp.isEmpty && rac.offerSdp.isNotEmpty) {
          lac.offerSdp = rac.offerSdp;
          changed = true;
        }
        if (lac.answerSdp.isEmpty && rac.answerSdp.isNotEmpty) {
          lac.answerSdp = rac.answerSdp;
          changed = true;
        }
        for (final c in rac.callerIce) {
          if (!lac.callerIce.contains(c)) {
            lac.callerIce.add(c);
            changed = true;
          }
        }
        for (final c in rac.calleeIce) {
          if (!lac.calleeIce.contains(c)) {
            lac.calleeIce.add(c);
            changed = true;
          }
        }
      }
    }
    final verifIds = {for (final vr in target.verifications) vr.id};
    for (final vr in remote.verifications) {
      if (verifIds.add(vr.id)) {
        target.verifications.add(vr);
        changed = true;
      }
    }
    final chatMap = {for (final t in target.chats) t.id: t};
    for (final rt in remote.chats) {
      final lt = chatMap[rt.id];
      if (lt == null) {
        target.chats.add(rt);
        changed = true;
      } else {
        final msgIds = {for (final m in lt.messages) m.id};
        var addedMsg = false;
        for (final rm in rt.messages) {
          if (msgIds.add(rm.id)) {
            lt.messages.add(rm);
            addedMsg = true;
          }
        }
        if (addedMsg) {
          lt.messages.sort((a, b) => a.at.compareTo(b.at));
          if (rt.updatedAt.isAfter(lt.updatedAt)) lt.updatedAt = rt.updatedAt;
          changed = true;
        }
      }
    }
    if (remote.seq > target.seq) target.seq = remote.seq;
    return changed;
  }

  Future<void> flush() => _writeChain;

  @override
  void dispose() {
    _syncTimer?.cancel();
    _unsubSync?.call();
    super.dispose();
  }

  String _id(String p) => '$p${DateTime.now().microsecondsSinceEpoch}${db.seq++}';
  void _log(String a, String d) => db.audits.insert(0, Audit(me?.id ?? 'anon', a, d, DateTime.now()));
  User _need(Role r) {
    if (me?.role != r) throw 'Not allowed.';
    return me!;
  }

  User? user(String id) {
    for (final u in db.users) {
      if (u.id == id) return u;
    }
    return null;
  }

  Vehicle? vehicle(String id) {
    for (final v in db.vehicles) {
      if (v.id == id) return v;
    }
    return null;
  }

  void login(String id) {
    final u = user(id);
    if (u == null || !u.active) throw 'Account suspended or missing.';
    me = u;
    _log('login', id);
    _save();
  }

  void loginWithCredentials(String identifier, String password) {
    final raw = identifier.trim();
    final q = raw.toLowerCase();
    if (q.isEmpty || password.isEmpty) throw 'Enter your vehicle number (or email) and password.';
    User? found;
    for (final u in db.users) {
      if (u.email.toLowerCase() == q) {
        found = u;
        break;
      }
    }
    if (found == null) {
      final normPlate = normalizeReg(raw);
      for (final v in db.vehicles) {
        if (v.reg == normPlate) {
          found = user(v.ownerId);
          break;
        }
      }
    }
    if (found == null) throw 'No account found for "$identifier".';
    if (!found.active) throw 'This account is suspended.';
    if (found.password != password) throw 'Incorrect password.';
    me = found;
    _log('login_credentials', found.id);
    _save();
  }

  User registerAccount({
    required String name,
    required String email,
    required String password,
    required Role role,
    List<VehicleDoc> docs = const [],
  }) {
    if (role == Role.admin) throw 'Admin accounts cannot be self-registered.';
    final cleanName = name.trim();
    final cleanEmail = email.trim().toLowerCase();
    if (cleanName.length < 2) throw 'Enter your full name.';
    if (!cleanEmail.contains('@') || !cleanEmail.contains('.')) throw 'Enter a valid email address.';
    if (password.length < 4) throw 'Password must be at least 4 characters.';
    if (db.users.any((u) => u.email.toLowerCase() == cleanEmail)) {
      throw 'An account with this email already exists.';
    }
    final now = DateTime.now();
    final u = User(
      _id('u'),
      cleanName,
      cleanEmail,
      role,
      true,
      password,
      VerificationStatus.pending,
      [...docs],
    );
    db.users.add(u);
    me = u;
    db.verifications.insert(
      0,
      VerificationRequest(
        _id('vr'),
        'account',
        u.id,
        'Account: ${u.name} (${u.role.name})',
        now,
        status: VerificationStatus.pending,
        docs: [...docs],
      ),
    );
    _log('register', '${u.role.name}:${u.email} (pending review)');
    _save();
    return u;
  }

  void logout() {
    me = null;
    notifyListeners();
  }

  Future<void> reset() async {
    db = seedDb();
    me = null;
    await _save(mergeRemote: false);
  }

  /// Local registry only. Lookup strictly by vehicle registration number.
  Vehicle? lookup(String reg) {
    final n = normalizeReg(reg);
    for (final v in db.vehicles) {
      if (v.reg == n) return v;
    }
    return null;
  }

  /// Easy partial search for combo/dropdown (matches plate digits/letters, make, or colour).
  List<Vehicle> searchVehicles(String query, {bool excludeMine = false}) {
    final q = normalizeReg(query);
    final low = query.trim().toLowerCase();
    return db.vehicles.where((v) {
      if (excludeMine && isMyVehicle(v)) return false;
      if (q.isEmpty) return true;
      return v.reg.contains(q) || v.make.toLowerCase().contains(low) || v.colour.toLowerCase().contains(low);
    }).toList();
  }

  bool isMyVehicle(Vehicle v) {
    final u = me;
    if (u == null) return false;
    if (v.ownerId == u.id) return true;
    return db.drivers.any((d) => d.vehicleId == v.id && d.userId == u.id && d.active);
  }

  Report submit(String reg, String issue, String desc) {
    if (!validReg(reg)) throw 'Enter a valid vehicle number, e.g. MH 00 AB 1234.';
    final v = lookup(reg);
    if (v == null) {
      throw 'This vehicle is not registered on SAFAR yet. We cannot identify or contact its owner.';
    }
    if (me != null && v.ownerId == me!.id) {
      throw 'This is your own vehicle. Open Vehicles to manage it.';
    }
    if (!issueTypes.contains(issue) && issue != 'Door open' && issue != 'Flat tyre') {
      throw 'Select an issue.';
    }
    if (desc.length > 250) throw 'Description is limited to 250 characters.';
    final rid = me?.id ?? 'anon';
    final cut = DateTime.now().subtract(const Duration(minutes: cooldownMinutes));
    if (db.reports.any((r) => r.vehicleId == v.id && r.reporterId == rid && r.issue == issue && r.at.isAfter(cut))) {
      throw 'You already sent this alert recently. Please wait $cooldownMinutes minutes.';
    }
    final ref = 'SAF-${DateTime.now().year}-${(db.reports.length + 1).toString().padLeft(4, '0')}';
    final r = Report(_id('r'), ref, v.id, rid, issue, desc.trim(), DateTime.now());
    db.reports.add(r);
    final to = <String>{
      v.ownerId,
      ...db.drivers.where((d) => d.vehicleId == v.id && d.active && d.perms.contains('view')).map((d) => d.userId),
    };
    for (final u in to) {
      db.notifs.insert(0, Notif(_id('n'), u, r.id, '$issue - $ref', r.at));
    }
    _log('report_created', ref);
    _save();
    return r;
  }

  List<Report> myReports() {
    final u = me;
    if (u == null) return [];
    if (u.role == Role.admin) return [...db.reports]..sort((a, b) => b.at.compareTo(a.at));
    final ids = <String>{};
    if (u.role == Role.owner || u.role == Role.reporter) {
      ids.addAll(db.vehicles.where((v) => v.ownerId == u.id).map((v) => v.id));
    }
    if (u.role == Role.driver || u.role == Role.owner) {
      ids.addAll(db.drivers.where((d) => d.userId == u.id && d.active && d.perms.contains('view')).map((d) => d.vehicleId));
    }
    return db.reports.where((r) => ids.contains(r.vehicleId)).toList()..sort((a, b) => b.at.compareTo(a.at));
  }

  bool canAct(Report r, String perm) {
    final u = me;
    final v = vehicle(r.vehicleId);
    if (u == null || v == null) return false;
    if (v.ownerId == u.id) return true;
    return db.drivers.any((d) => d.vehicleId == v.id && d.userId == u.id && d.active && d.perms.contains(perm));
  }

  static const _next = {
    Status.fresh: [Status.acknowledged],
    Status.acknowledged: [Status.actionTaken, Status.resolved],
    Status.actionTaken: [Status.resolved],
  };

  List<Status> nextStatuses(Report r) => _next[r.status] ?? [];

  void setStatus(Report r, Status s) {
    if (!nextStatuses(r).contains(s)) throw 'Invalid status change.';
    if (!canAct(r, s == Status.resolved ? 'resolve' : 'acknowledge')) throw 'You do not have permission.';
    r.status = s;
    _log('status', '${r.ref} -> ${s.name}');
    _save();
  }

  void flag(Report r, String why) {
    r.flagged = true;
    r.flagReason = why;
    _log('flag', r.ref);
    _save();
  }

  void moderate(Report r, {required bool reject}) {
    _need(Role.admin);
    if (reject) r.status = Status.rejected;
    r.flagged = false;
    _log(reject ? 'reject' : 'dismiss_flag', r.ref);
    _save();
  }

  void reviewVerification(VerificationRequest req, {required bool approve, String note = ''}) {
    _need(Role.admin);
    final status = approve ? VerificationStatus.verified : VerificationStatus.rejected;
    req.status = status;
    req.adminNote = note.trim();
    if (req.kind == 'account') {
      final u = user(req.userId);
      if (u != null) u.verification = status;
    } else if (req.kind == 'vehicle' && req.vehicleId != null) {
      final v = vehicle(req.vehicleId!);
      if (v != null) {
        v.verification = status;
        v.passActive = approve;
      }
    }
    db.notifs.insert(
      0,
      Notif(
        _id('n'),
        req.userId,
        req.vehicleId ?? req.id,
        '${req.title}: ${approve ? "Verified by Admin" : "Rejected${req.adminNote.isNotEmpty ? " (${req.adminNote})" : ""}"}',
        DateTime.now(),
      ),
    );
    _log(approve ? 'verify_approve' : 'verify_reject', req.title);
    _save();
  }

  void setActive(User u, bool a) {
    _need(Role.admin);
    u.active = a;
    _log(a ? 'unsuspend' : 'suspend', u.id);
    _save();
  }

  List<Vehicle> myVehicles() => db.vehicles.where((v) => v.ownerId == me?.id).toList();

  Vehicle addVehicle(
    String reg,
    String make,
    String colour,
    String nick, {
    List<VehicleDoc> docs = const [],
  }) {
    if (me == null) throw 'Sign in to register a vehicle.';
    if (me!.role != Role.owner && me!.role != Role.reporter && me!.role != Role.driver) {
      throw 'Not allowed.';
    }
    if (!validReg(reg)) throw 'Invalid registration number format.';
    if (lookup(reg) != null) throw 'This vehicle is already registered.';
    final norm = normalizeReg(reg);
    final now = DateTime.now();
    final v = Vehicle(
      _id('v'),
      me!.id,
      norm,
      make.trim(),
      colour.trim(),
      nick.trim(),
      [...docs],
      null,
      false,
      VerificationStatus.pending,
    );
    db.vehicles.add(v);
    db.verifications.insert(
      0,
      VerificationRequest(
        _id('vr'),
        'vehicle',
        me!.id,
        'Vehicle $norm${make.trim().isEmpty ? "" : " (${make.trim()})"}',
        now,
        vehicleId: v.id,
        status: VerificationStatus.pending,
        docs: [...docs],
      ),
    );
    _log('vehicle_add', '$norm (${docs.length} docs -> pending review)');
    _save();
    return v;
  }

  void attachVehicleDoc(Vehicle v, String docType, String fileName, String docNumber, {String expiry = ''}) {
    if (v.ownerId != me?.id) throw 'Not allowed.';
    if (fileName.trim().isEmpty) throw 'Choose or enter a document file name.';
    final doc = VehicleDoc(_id('doc'), docType, fileName.trim(), docNumber.trim(), DateTime.now(), expiry: expiry.trim());
    v.docs.add(doc);
    v.verification = VerificationStatus.pending;
    final existing = db.verifications.where((r) => r.vehicleId == v.id && r.status == VerificationStatus.pending).firstOrNull;
    if (existing != null) {
      existing.docs = [...v.docs];
      existing.submittedAt = DateTime.now();
    } else {
      db.verifications.insert(
        0,
        VerificationRequest(
          _id('vr'),
          'vehicle',
          me!.id,
          'Vehicle ${v.reg}${v.make.isEmpty ? "" : " (${v.make})"}',
          DateTime.now(),
          vehicleId: v.id,
          status: VerificationStatus.pending,
          docs: [...v.docs],
        ),
      );
    }
    _log('doc_upload', '${v.reg}:$docType');
    _save();
  }

  void removeVehicleDoc(Vehicle v, String docId) {
    if (v.ownerId != me?.id) throw 'Not allowed.';
    v.docs.removeWhere((d) => d.id == docId);
    _log('doc_remove', v.reg);
    _save();
  }

  void regeneratePass(Vehicle v) {
    if (v.ownerId != me?.id) throw 'Not allowed.';
    final tail = v.reg.length >= 6 ? v.reg.substring(v.reg.length - 6) : v.reg;
    final tag = (100 + (db.seq++ % 900)).toString();
    v.passCode = 'SAF-PASS-$tail-$tag';
    _log('pass_regen', v.passCode);
    _save();
  }

  void removeVehicle(Vehicle v) {
    if (v.ownerId != me?.id) throw 'Not allowed.';
    db.vehicles.remove(v);
    db.drivers.removeWhere((d) => d.vehicleId == v.id);
    db.verifications.removeWhere((vr) => vr.vehicleId == v.id);
    _log('vehicle_remove', v.reg);
    _save(mergeRemote: false);
  }

  void addDriver(Vehicle v, String userId, List<String> perms) {
    if (v.ownerId != me?.id) throw 'Not allowed.';
    if (db.drivers.any((d) => d.vehicleId == v.id && d.userId == userId && d.active)) throw 'Driver already added.';
    db.drivers.add(Driver(_id('dr'), v.id, userId, {'view', ...perms}.toList()));
    _log('driver_add', '${v.reg}:$userId');
    _save();
  }

  void revoke(Driver d) {
    if (vehicle(d.vehicleId)?.ownerId != me?.id) throw 'Not allowed.';
    d.active = false;
    _log('driver_revoke', d.id);
    _save();
  }

  List<ChatThread> myChats() {
    final u = me;
    if (u == null) {
      return db.chats.where((t) => t.reporterId == 'anon').toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    }
    if (u.role == Role.admin) {
      return [...db.chats]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    }
    final vehicleIds = <String>{
      ...db.vehicles.where((v) => v.ownerId == u.id).map((v) => v.id),
      ...db.drivers.where((d) => d.userId == u.id && d.active && d.perms.contains('view')).map((d) => d.vehicleId),
    };
    return db.chats
        .where((t) => t.reporterId == u.id || vehicleIds.contains(t.vehicleId))
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  bool isOwnerOrDriverForThread(ChatThread t) {
    final u = me;
    if (u == null) return false;
    final v = vehicle(t.vehicleId);
    if (v == null) return false;
    if (v.ownerId == u.id) return true;
    return db.drivers.any((d) => d.vehicleId == v.id && d.userId == u.id && d.active && d.perms.contains('view'));
  }

  ChatThread openOrCreateChat(String reg, {String? reportId}) {
    if (!validReg(reg)) {
      throw 'Enter a valid vehicle number, e.g. MH 00 EF 9012.';
    }
    final v = lookup(reg);
    if (v == null) throw 'Vehicle not registered on SAFAR. No personal identity is available.';
    final rid = me?.id ?? 'anon';
    if (v.ownerId == rid) throw 'This is your own vehicle.';
    for (final t in db.chats) {
      if (t.vehicleId == v.id && t.reporterId == rid) return t;
    }
    final visitorNum = 100 + (db.seq % 900);
    final alias = 'Visitor #$visitorNum';
    final now = DateTime.now();
    final thread = ChatThread(
      _id('ch'),
      v.id,
      rid,
      alias,
      'Owner • ${maskReg(v.reg)}',
      now,
      reportId: reportId,
      messages: [
        ChatMessage(
          _id('m'),
          'SAFAR',
          'Private vehicle chat opened. Phone numbers & identities remain hidden.',
          now,
          fromReporter: true,
          isSystem: true,
        ),
      ],
    );
    db.chats.add(thread);
    final recipients = <String>{
      v.ownerId,
      ...db.drivers.where((d) => d.vehicleId == v.id && d.active && d.perms.contains('view')).map((d) => d.userId),
    };
    for (final uid in recipients) {
      db.notifs.insert(0, Notif(_id('n'), uid, thread.id, 'New chat for ${v.reg} from $alias', now));
    }
    _log('vehicle_chat_open', maskReg(v.reg));
    _save();
    return thread;
  }

  void sendChatMessage(ChatThread t, String text) {
    final clean = text.trim();
    if (clean.isEmpty) return;
    if (clean.length > 400) throw 'Message is limited to 400 characters.';
    final v = vehicle(t.vehicleId);
    final asOwnerSide = isOwnerOrDriverForThread(t);
    final senderAlias = asOwnerSide
        ? (me?.role == Role.driver ? 'Driver • ${maskReg(v?.reg ?? '')}' : t.ownerAlias)
        : t.reporterAlias;
    final now = DateTime.now();
    t.messages.add(ChatMessage(_id('m'), senderAlias, clean, now, fromReporter: !asOwnerSide));
    t.updatedAt = now;
    if (!asOwnerSide && v != null) {
      final recipients = <String>{
        v.ownerId,
        ...db.drivers.where((d) => d.vehicleId == v.id && d.active && d.perms.contains('view')).map((d) => d.userId),
      };
      for (final uid in recipients) {
        db.notifs.insert(0, Notif(_id('n'), uid, t.id, 'New message for ${v.reg}: $clean', now));
      }
    } else if (asOwnerSide && t.reporterId != 'anon') {
      db.notifs.insert(0, Notif(_id('n'), t.reporterId, t.id, '${t.ownerAlias} replied: $clean', now));
    }
    _log('vehicle_msg', t.id);
    _save();
  }

  ActiveCall? activeCallById(String id) {
    for (final c in db.activeCalls) {
      if (c.id == id) return c;
    }
    return null;
  }

  bool isCalleeForCall(ActiveCall call) {
    final u = me;
    if (u == null) return false;
    if (call.callerId == u.id) return false;
    if (call.calleeId == u.id) return true;
    final v = vehicle(call.vehicleId);
    if (v != null && call.calleeId == v.ownerId) {
      return isMyVehicle(v);
    }
    return false;
  }

  List<ActiveCall> incomingRingingCalls() {
    if (me == null) return [];
    final cutoff = DateTime.now().subtract(const Duration(minutes: 10));
    return db.activeCalls
        .where((c) => c.status == CallStatus.ringing && c.startedAt.isAfter(cutoff) && isCalleeForCall(c))
        .toList();
  }

  List<ActiveCall> outgoingActiveCalls() {
    final uid = me?.id ?? 'anon';
    final cutoff = DateTime.now().subtract(const Duration(minutes: 10));
    return db.activeCalls
        .where(
          (c) =>
              (c.status == CallStatus.ringing || c.status == CallStatus.connected) &&
              c.startedAt.isAfter(cutoff) &&
              c.callerId == uid,
        )
        .toList();
  }

  ActiveCall startMaskedCall(Vehicle v, {ChatThread? thread}) {
    final now = DateTime.now();
    final callerId = me?.id ?? 'anon';
    final ownerCallingBack = thread != null && isOwnerOrDriverForThread(thread);
    if (!ownerCallingBack && me != null && v.ownerId == me!.id) {
      throw 'This is your own vehicle.';
    }
    final calleeId = ownerCallingBack ? thread.reporterId : v.ownerId;
    final callerLabel = ownerCallingBack ? 'Owner • ${maskReg(v.reg)}' : 'Anonymous Caller';
    final calleeLabel = ownerCallingBack ? thread.reporterAlias : 'Owner • ${maskReg(v.reg)}';
    final call = ActiveCall(
      _id('call'),
      v.id,
      callerId,
      callerLabel,
      calleeId,
      calleeLabel,
      CallStatus.ringing,
      now,
    );
    db.activeCalls.insert(0, call);
    if (ownerCallingBack) {
      if (calleeId != 'anon') {
        db.notifs.insert(0, Notif(_id('n'), calleeId, call.id, 'Incoming call from $callerLabel', now));
      }
    } else {
      final recipients = <String>{
        v.ownerId,
        ...db.drivers.where((d) => d.vehicleId == v.id && d.active && d.perms.contains('view')).map((d) => d.userId),
      };
      for (final uid in recipients) {
        db.notifs.insert(0, Notif(_id('n'), uid, call.id, 'Incoming anonymous call for ${v.reg}', now));
      }
    }
    _log('call_ring', maskReg(v.reg));
    _save();
    return call;
  }

  void answerCall(ActiveCall call, {String answerSdp = ''}) {
    if (call.status != CallStatus.ringing) return;
    call.status = CallStatus.connected;
    call.connectedAt = DateTime.now();
    if (answerSdp.isNotEmpty) call.answerSdp = answerSdp;
    _log('call_answer', call.id);
    _save();
  }

  void setCallOffer(ActiveCall call, String offerSdp) {
    if (offerSdp.isEmpty || call.offerSdp == offerSdp) return;
    call.offerSdp = offerSdp;
    _save();
  }

  void setCallAnswerSdp(ActiveCall call, String answerSdp) {
    if (answerSdp.isEmpty || call.answerSdp == answerSdp) return;
    call.answerSdp = answerSdp;
    _save();
  }

  void addCallIce(ActiveCall call, String candidateJson, {required bool isCaller}) =>
      addCallIceBatch(call, [candidateJson], isCaller: isCaller);

  void addCallIceBatch(ActiveCall call, List<String> candidates, {required bool isCaller}) {
    if (candidates.isEmpty) return;
    final list = isCaller ? call.callerIce : call.calleeIce;
    var added = false;
    for (final candidateJson in candidates) {
      if (!list.contains(candidateJson)) {
        list.add(candidateJson);
        added = true;
      }
    }
    if (added) _save();
  }

  void declineCall(ActiveCall call) {
    if (call.status == CallStatus.ended || call.status == CallStatus.declined) return;
    final now = DateTime.now();
    call.status = CallStatus.declined;
    call.endedAt = now;
    db.calls.insert(0, CallLog(_id('cl'), call.vehicleId, call.callerLabel, call.calleeLabel, 0, now));
    if (call.callerId != 'anon') {
      db.notifs.insert(0, Notif(_id('n'), call.callerId, call.id, 'Call declined by ${call.calleeLabel}', now));
    }
    _log('call_decline', call.id);
    _save();
  }

  void endCall(ActiveCall call) {
    if (call.status == CallStatus.ended || call.status == CallStatus.declined) return;
    final now = DateTime.now();
    final dur = call.connectedAt != null ? now.difference(call.connectedAt!).inSeconds : 0;
    call.status = CallStatus.ended;
    call.endedAt = now;
    db.calls.insert(0, CallLog(_id('cl'), call.vehicleId, call.callerLabel, call.calleeLabel, dur, now));
    final v = vehicle(call.vehicleId);
    if (dur == 0 && v != null && me?.id == call.callerId) {
      db.notifs.insert(0, Notif(_id('n'), v.ownerId, call.id, 'Missed anonymous call for ${v.reg}', now));
    }
    _log('call_end', '${call.id} (${dur}s)');
    _save();
  }

  List<Notif> myNotifs() => db.notifs.where((n) => n.userId == me?.id).toList()..sort((a, b) => b.at.compareTo(a.at));
  void markRead(Notif n) {
    n.read = true;
    _save();
  }
}
