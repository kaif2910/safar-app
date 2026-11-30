import 'package:flutter_test/flutter_test.dart';
import 'package:safar/models.dart';
import 'package:safar/repository.dart';
import 'package:safar/service.dart';
import 'package:safar/sync_transport.dart';

void main() {
  late SafarService s;
  setUp(() async {
    s = SafarService(MemoryRepository());
    await s.init();
  });

  test('normalizes and validates registration numbers', () {
    expect(normalizeReg('mh 01-ab 1234'), 'MH01AB1234');
    expect(validReg('MH 01 AB 1234'), isTrue);
    expect(validReg('hello'), isFalse);
  });

  test('unregistered vehicle cannot receive alert', () {
    expect(() => s.submit('MH99ZZ9999', 'Door open', ''), throwsA(isA<String>()));
  });

  test('demo vehicles are MH-only with 1234 and easy partial search works', () {
    expect(s.db.vehicles.every((v) => v.reg.startsWith('MH') && v.reg.endsWith('1234')), isTrue);
    expect(s.searchVehicles('1234').length, 4);
    expect(s.searchVehicles('EF').single.reg, 'MH03EF1234');
  });

  test('report notifies owner and view-permitted driver, then cooldown applies', () {
    s.login('u_rep');
    s.submit('MH02CD1234', 'Door open', '');
    expect(s.db.notifs.where((n) => n.userId == 'u_o1').length, 2);
    s.submit('MH01AB1234', 'Flat tyre', '');
    expect(s.db.notifs.any((n) => n.userId == 'u_d1' && n.title.startsWith('Flat tyre')), isTrue);
    expect(() => s.submit('MH01AB1234', 'Flat tyre', ''), throwsA(isA<String>()));
  });

  test('revoked driver loses access', () {
    s.login('u_o1');
    s.revoke(s.db.drivers.first);
    s.logout();
    s.login('u_d1');
    expect(s.myReports(), isEmpty);
  });

  test('non-admin cannot moderate; invalid transition blocked', () {
    s.login('u_o1');
    final r = s.db.reports.firstWhere((r) => r.id == 'r3');
    expect(() => s.moderate(r, reject: true), throwsA(isA<String>()));
    final r2 = s.db.reports.firstWhere((r) => r.id == 'r2');
    expect(() => s.setStatus(r2, Status.resolved), throwsA(isA<String>()));
  });

  test('account creation sends verification request with docs to admin panel', () {
    final u = s.registerAccount(
      name: 'Neha Singh',
      email: 'neha@example.com',
      password: 'pass123',
      role: Role.owner,
      docs: [
        VehicleDoc('dl1', 'Driving License / ID', 'dl_neha.pdf', 'DL-9988', DateTime.now()),
      ],
    );
    expect(u.verification, VerificationStatus.pending);
    final req = s.db.verifications.firstWhere((vr) => vr.userId == u.id && vr.kind == 'account');
    expect(req.status, VerificationStatus.pending);
    expect(req.docs.first.fileName, 'dl_neha.pdf');

    s.logout();
    s.login('u_adm');
    s.reviewVerification(req, approve: true);
    expect(u.verification, VerificationStatus.verified);
    expect(s.db.notifs.any((n) => n.userId == u.id && n.title.contains('Verified')), isTrue);
  });

  test('vehicle registration attaches papers, queues admin review, and approves pass', () {
    s.login('u_o1');
    final v = s.addVehicle(
      'MH 12 PQ 1234',
      'Kia Seltos',
      'Silver',
      'Tourer',
      docs: [VehicleDoc('d_tmp', 'RC Book', 'rc_1234.pdf', 'RC-1234', DateTime.now())],
    );
    expect(v.passCode, 'SAF-PASS-PQ1234');
    expect(v.verification, VerificationStatus.pending);
    expect(v.passActive, isFalse);

    final vr = s.db.verifications.firstWhere((x) => x.vehicleId == v.id);
    expect(vr.docs.length, 1);

    s.logout();
    s.login('u_adm');
    s.reviewVerification(vr, approve: true);
    expect(v.verification, VerificationStatus.verified);
    expect(v.passActive, isTrue);
  });

  test('contact works strictly by vehicle number; own vehicle and non-plates are rejected', () {
    s.login('u_o1');
    expect(() => s.submit('MH01AB1234', 'Wrong parking / tow risk', ''), throwsA(isA<String>()));
    expect(() => s.openOrCreateChat('MH01AB1234'), throwsA(isA<String>()));
    expect(() => s.openOrCreateChat('@relay_ravi'), throwsA(isA<String>()));

    final r = s.submit('MH04GH1234', 'Blocking driveway / gate', 'Near exit B');
    expect(r.vehicleId, 'v4');
    final thread = s.openOrCreateChat('MH04GH1234');
    expect(thread.ownerAlias, 'Owner • MH04••34');
    s.sendChatMessage(thread, 'Please move your car from exit B.');

    s.logout();
    s.login('u_o3');
    expect(s.myChats().any((t) => t.id == thread.id), isTrue);
    s.sendChatMessage(thread, 'Coming down right now!');
    expect(thread.messages.last.senderAlias, 'Owner • MH04••34');
  });

  test('Asha messaging and calling Ravi by vehicle number syncs in real time with notifications', () async {
    final sharedRepo = MemoryRepository();
    final ashaSvc = SafarService(sharedRepo);
    await ashaSvc.init();
    final raviSvc = SafarService(sharedRepo);
    await raviSvc.init();

    ashaSvc.login('u_o1'); // Asha Deshmukh
    raviSvc.login('u_o2'); // Ravi Kulkarni (MH03EF1234)

    final thread = ashaSvc.openOrCreateChat('MH03EF1234');
    ashaSvc.sendChatMessage(thread, 'Hi, your SUV is blocking the exit ramp.');
    await ashaSvc.flush();
    await raviSvc.flush();

    await raviSvc.syncFromRepo();
    final synced = raviSvc.myChats().firstWhere((t) => t.id == thread.id);
    expect(synced.messages.last.text, 'Hi, your SUV is blocking the exit ramp.');
    expect(raviSvc.myNotifs().any((n) => n.reportId == thread.id && !n.read), isTrue);

    raviSvc.sendChatMessage(synced, 'Moving it in 2 minutes!');
    await raviSvc.flush();

    await ashaSvc.syncFromRepo();
    final ashaSynced = ashaSvc.myChats().firstWhere((t) => t.id == thread.id);
    expect(ashaSynced.messages.last.text, 'Moving it in 2 minutes!');
    expect(ashaSvc.myNotifs().any((n) => n.reportId == thread.id && !n.read), isTrue);

    final raviSuv = ashaSvc.lookup('MH03EF1234')!;
    final call = ashaSvc.startMaskedCall(raviSuv);
    ashaSvc.setCallOffer(call, 'v=0\r\no=- offer');
    await ashaSvc.flush();

    await raviSvc.syncFromRepo();
    expect(raviSvc.incomingRingingCalls().any((c) => c.id == call.id), isTrue);
    expect(raviSvc.myNotifs().any((n) => n.reportId == call.id && n.title.contains('Incoming')), isTrue);

    final raviCall = raviSvc.incomingRingingCalls().firstWhere((c) => c.id == call.id);
    expect(raviCall.offerSdp, 'v=0\r\no=- offer');
    raviSvc.answerCall(raviCall, answerSdp: 'v=0\r\no=- answer');
    await raviSvc.flush();

    await ashaSvc.syncFromRepo();
    expect(ashaSvc.activeCallById(call.id)?.status, CallStatus.connected);
    expect(ashaSvc.activeCallById(call.id)?.answerSdp, 'v=0\r\no=- answer');

    ashaSvc.endCall(ashaSvc.activeCallById(call.id)!);
    await ashaSvc.flush();
    await raviSvc.syncFromRepo();
    expect(raviSvc.activeCallById(call.id)?.status, CallStatus.ended);
    expect(raviSvc.incomingRingingCalls(), isEmpty);

    // Owner (Ravi) calling Visitor (Asha) back inside the chat thread also notifies & rings Asha
    final callback = raviSvc.startMaskedCall(raviSuv, thread: synced);
    await raviSvc.flush();
    await ashaSvc.syncFromRepo();
    expect(ashaSvc.incomingRingingCalls().any((c) => c.id == callback.id), isTrue);
    expect(ashaSvc.isCalleeForCall(ashaSvc.incomingRingingCalls().first), isTrue);
    ashaSvc.addCallIceBatch(callback, ['{"candidate":"c1"}', '{"candidate":"c2"}'], isCaller: false);
    expect(callback.calleeIce.length, 2);
    ashaSvc.answerCall(ashaSvc.incomingRingingCalls().first);
    await ashaSvc.flush();
    await raviSvc.syncFromRepo();
    expect(raviSvc.activeCallById(callback.id)?.status, CallStatus.connected);
    expect(normalizeSyncUrl('192.168.1.9'), 'http://192.168.1.9:8787/db');
    expect(normalizeSyncUrl('http://192.168.1.9:8787'), 'http://192.168.1.9:8787/db');
  });

  test('slow remote DB does not drop newly opened chat thread during concurrent syncFromRepo', () async {
    final base = MemoryRepository();
    final seedSvc = SafarService(base);
    await seedSvc.init();

    final slowRepo = _DelayedRepo(base, delay: const Duration(milliseconds: 120));
    final s = SafarService(slowRepo);
    await s.init();
    s.login('u_o1');

    final thread = s.openOrCreateChat('MH03EF1234');
    s.sendChatMessage(thread, 'Message while slow DB write is in-flight');
    // Concurrent background sync poll before slow write completes
    await s.syncFromRepo();
    expect(s.db.chats.any((t) => t.id == thread.id), isTrue);

    await s.flush();
    await s.syncFromRepo();
    final persisted = s.db.chats.firstWhere((t) => t.id == thread.id);
    expect(persisted.messages.last.text, 'Message while slow DB write is in-flight');
  });

  test('non-admin owners can log in by vehicle number and admin logs in by email', () async {
    final s = SafarService(MemoryRepository());
    await s.init();

    s.loginWithCredentials('MH01AB1234', 'demo123');
    expect(s.me?.id, 'u_o1');

    s.loginWithCredentials('mh 03 ef 1234', 'demo123');
    expect(s.me?.id, 'u_o2');

    s.loginWithCredentials('kaif282907@gmail.com', 'kaif2805');
    expect(s.me?.role, Role.admin);
  });
}

class _DelayedRepo implements Repository {
  final Repository inner;
  final Duration delay;
  _DelayedRepo(this.inner, {required this.delay});

  @override
  Future<Map<String, dynamic>?> read() async {
    await Future<void>.delayed(delay);
    return inner.read();
  }

  @override
  Future<void> write(Map<String, dynamic> db) async {
    await Future<void>.delayed(delay);
    return inner.write(db);
  }
}
