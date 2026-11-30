enum Role { reporter, owner, driver, admin }

enum Status { fresh, acknowledged, actionTaken, resolved, rejected }

enum VerificationStatus { pending, verified, rejected }

enum CallStatus { ringing, connected, declined, ended }

const issueTypes = [
  'Blocking driveway / gate',
  'Wrong parking / tow risk',
  'Headlights left on',
  'Door or boot open',
  'Window left open',
  'Flat tyre / damage',
  'Pet or item inside',
  'Other',
];

const statusLabel = {
  Status.fresh: 'New',
  Status.acknowledged: 'Acknowledged',
  Status.actionTaken: 'Action taken',
  Status.resolved: 'Resolved',
  Status.rejected: 'Rejected',
};

const verificationLabel = {
  VerificationStatus.pending: 'Pending Review',
  VerificationStatus.verified: 'Verified',
  VerificationStatus.rejected: 'Rejected',
};

const docTypes = ['RC Book', 'Insurance Policy', 'PUC Certificate', 'Driving License / ID', 'Other'];

String normalizeReg(String s) => s.toUpperCase().replaceAll(RegExp(r'[\s\-]'), '');
bool validReg(String s) => RegExp(r'^[A-Z]{2}\d{1,2}[A-Z]{0,3}\d{4}$').hasMatch(normalizeReg(s));
String maskReg(String n) => n.length < 6 ? n : '${n.substring(0, 4)}••${n.substring(n.length - 2)}';

class VehicleDoc {
  String id, docType, fileName, docNumber, expiry;
  DateTime uploadedAt;

  VehicleDoc(
    this.id,
    this.docType,
    this.fileName,
    this.docNumber,
    this.uploadedAt, {
    this.expiry = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'docType': docType,
        'fileName': fileName,
        'docNumber': docNumber,
        'expiry': expiry,
        'uploadedAt': uploadedAt.toIso8601String(),
      };

  factory VehicleDoc.fromJson(Map j) => VehicleDoc(
        j['id'],
        j['docType'],
        j['fileName'],
        j['docNumber'] ?? '',
        DateTime.parse(j['uploadedAt']),
        expiry: j['expiry'] ?? '',
      );
}

class User {
  String id, name, email, password;
  Role role;
  bool active;
  VerificationStatus verification;
  List<VehicleDoc> docs;

  User(
    this.id,
    this.name,
    this.email,
    this.role, [
    this.active = true,
    this.password = 'demo123',
    this.verification = VerificationStatus.verified,
    List<VehicleDoc>? docs,
  ]) : docs = docs ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'role': role.name,
        'active': active,
        'password': password,
        'verification': verification.name,
        'docs': docs.map((d) => d.toJson()).toList(),
      };

  factory User.fromJson(Map j) => User(
        j['id'],
        j['name'],
        j['email'],
        Role.values.byName(j['role']),
        j['active'] ?? true,
        j['password'] ?? 'demo123',
        VerificationStatus.values.byName(j['verification'] ?? 'verified'),
        [for (final d in (j['docs'] as List? ?? const [])) VehicleDoc.fromJson(d)],
      );
}

class Vehicle {
  String id, ownerId, reg, make, colour, nick, passCode;
  List<VehicleDoc> docs;
  bool passActive;
  VerificationStatus verification;

  Vehicle(
    this.id,
    this.ownerId,
    this.reg, [
    this.make = '',
    this.colour = '',
    this.nick = '',
    List<VehicleDoc>? docs,
    String? passCode,
    this.passActive = true,
    this.verification = VerificationStatus.verified,
  ])  : docs = docs ?? [],
        passCode = passCode ?? _defaultPass(reg);

  static String _defaultPass(String reg) {
    final n = normalizeReg(reg);
    final tail = n.length >= 6 ? n.substring(n.length - 6) : n;
    return 'SAF-PASS-$tail';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'ownerId': ownerId,
        'reg': reg,
        'make': make,
        'colour': colour,
        'nick': nick,
        'passCode': passCode,
        'passActive': passActive,
        'verification': verification.name,
        'docs': docs.map((d) => d.toJson()).toList(),
      };

  factory Vehicle.fromJson(Map j) => Vehicle(
        j['id'],
        j['ownerId'],
        j['reg'],
        j['make'] ?? '',
        j['colour'] ?? '',
        j['nick'] ?? '',
        [for (final d in (j['docs'] as List? ?? const [])) VehicleDoc.fromJson(d)],
        j['passCode'],
        j['passActive'] ?? true,
        VerificationStatus.values.byName(j['verification'] ?? 'verified'),
      );
}

class VerificationRequest {
  String id, kind, userId, title, adminNote;
  String? vehicleId;
  DateTime submittedAt;
  VerificationStatus status;
  List<VehicleDoc> docs;

  VerificationRequest(
    this.id,
    this.kind,
    this.userId,
    this.title,
    this.submittedAt, {
    this.vehicleId,
    this.status = VerificationStatus.pending,
    this.adminNote = '',
    List<VehicleDoc>? docs,
  }) : docs = docs ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind,
        'userId': userId,
        'vehicleId': vehicleId,
        'title': title,
        'submittedAt': submittedAt.toIso8601String(),
        'status': status.name,
        'adminNote': adminNote,
        'docs': docs.map((d) => d.toJson()).toList(),
      };

  factory VerificationRequest.fromJson(Map j) => VerificationRequest(
        j['id'],
        j['kind'],
        j['userId'],
        j['title'] ?? '',
        DateTime.parse(j['submittedAt']),
        vehicleId: j['vehicleId'],
        status: VerificationStatus.values.byName(j['status'] ?? 'pending'),
        adminNote: j['adminNote'] ?? '',
        docs: [for (final d in (j['docs'] as List? ?? const [])) VehicleDoc.fromJson(d)],
      );
}

class Driver {
  String id, vehicleId, userId;
  List<String> perms;
  bool active;

  Driver(this.id, this.vehicleId, this.userId, this.perms, [this.active = true]);

  Map<String, dynamic> toJson() => {'id': id, 'vehicleId': vehicleId, 'userId': userId, 'perms': perms, 'active': active};

  factory Driver.fromJson(Map j) => Driver(j['id'], j['vehicleId'], j['userId'], List<String>.from(j['perms']), j['active']);
}

class Report {
  String id, ref, vehicleId, reporterId, issue, desc, flagReason;
  DateTime at;
  Status status;
  bool flagged;

  Report(
    this.id,
    this.ref,
    this.vehicleId,
    this.reporterId,
    this.issue,
    this.desc,
    this.at, [
    this.status = Status.fresh,
    this.flagged = false,
    this.flagReason = '',
  ]);

  Map<String, dynamic> toJson() => {
        'id': id,
        'ref': ref,
        'vehicleId': vehicleId,
        'reporterId': reporterId,
        'issue': issue,
        'desc': desc,
        'at': at.toIso8601String(),
        'status': status.name,
        'flagged': flagged,
        'flagReason': flagReason,
      };

  factory Report.fromJson(Map j) => Report(
        j['id'],
        j['ref'],
        j['vehicleId'],
        j['reporterId'],
        j['issue'],
        j['desc'],
        DateTime.parse(j['at']),
        Status.values.byName(j['status']),
        j['flagged'] ?? false,
        j['flagReason'] ?? '',
      );
}

class ChatMessage {
  String id, senderAlias, text;
  bool fromReporter, isSystem;
  DateTime at;

  ChatMessage(
    this.id,
    this.senderAlias,
    this.text,
    this.at, {
    required this.fromReporter,
    this.isSystem = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'senderAlias': senderAlias,
        'text': text,
        'at': at.toIso8601String(),
        'fromReporter': fromReporter,
        'isSystem': isSystem,
      };

  factory ChatMessage.fromJson(Map j) => ChatMessage(
        j['id'],
        j['senderAlias'],
        j['text'],
        DateTime.parse(j['at']),
        fromReporter: j['fromReporter'] ?? true,
        isSystem: j['isSystem'] ?? false,
      );
}

class ChatThread {
  String id, vehicleId, reporterId, reporterAlias, ownerAlias;
  String? reportId;
  DateTime updatedAt;
  List<ChatMessage> messages;

  ChatThread(
    this.id,
    this.vehicleId,
    this.reporterId,
    this.reporterAlias,
    this.ownerAlias,
    this.updatedAt, {
    this.reportId,
    List<ChatMessage>? messages,
  }) : messages = messages ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'vehicleId': vehicleId,
        'reporterId': reporterId,
        'reporterAlias': reporterAlias,
        'ownerAlias': ownerAlias,
        'reportId': reportId,
        'updatedAt': updatedAt.toIso8601String(),
        'messages': messages.map((m) => m.toJson()).toList(),
      };

  factory ChatThread.fromJson(Map j) => ChatThread(
        j['id'],
        j['vehicleId'],
        j['reporterId'],
        j['reporterAlias'],
        j['ownerAlias'],
        DateTime.parse(j['updatedAt']),
        reportId: j['reportId'],
        messages: [for (final m in (j['messages'] as List? ?? const [])) ChatMessage.fromJson(m)],
      );
}

class ActiveCall {
  String id, vehicleId, callerId, callerLabel, calleeId, calleeLabel;
  String offerSdp, answerSdp;
  List<String> callerIce, calleeIce;
  CallStatus status;
  DateTime startedAt;
  DateTime? connectedAt, endedAt;

  ActiveCall(
    this.id,
    this.vehicleId,
    this.callerId,
    this.callerLabel,
    this.calleeId,
    this.calleeLabel,
    this.status,
    this.startedAt, {
    this.connectedAt,
    this.endedAt,
    this.offerSdp = '',
    this.answerSdp = '',
    List<String>? callerIce,
    List<String>? calleeIce,
  })  : callerIce = callerIce ?? [],
        calleeIce = calleeIce ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'vehicleId': vehicleId,
        'callerId': callerId,
        'callerLabel': callerLabel,
        'calleeId': calleeId,
        'calleeLabel': calleeLabel,
        'status': status.name,
        'startedAt': startedAt.toIso8601String(),
        'connectedAt': connectedAt?.toIso8601String(),
        'endedAt': endedAt?.toIso8601String(),
        'offerSdp': offerSdp,
        'answerSdp': answerSdp,
        'callerIce': callerIce,
        'calleeIce': calleeIce,
      };

  factory ActiveCall.fromJson(Map j) => ActiveCall(
        j['id'],
        j['vehicleId'],
        j['callerId'],
        j['callerLabel'],
        j['calleeId'],
        j['calleeLabel'],
        CallStatus.values.byName(j['status'] ?? 'ended'),
        DateTime.parse(j['startedAt']),
        connectedAt: j['connectedAt'] != null ? DateTime.parse(j['connectedAt']) : null,
        endedAt: j['endedAt'] != null ? DateTime.parse(j['endedAt']) : null,
        offerSdp: j['offerSdp'] ?? '',
        answerSdp: j['answerSdp'] ?? '',
        callerIce: List<String>.from(j['callerIce'] ?? const []),
        calleeIce: List<String>.from(j['calleeIce'] ?? const []),
      );
}

class CallLog {
  String id, vehicleId, callerAlias, calleeAlias;
  int durationSec;
  DateTime at;

  CallLog(this.id, this.vehicleId, this.callerAlias, this.calleeAlias, this.durationSec, this.at);

  Map<String, dynamic> toJson() => {
        'id': id,
        'vehicleId': vehicleId,
        'callerAlias': callerAlias,
        'calleeAlias': calleeAlias,
        'durationSec': durationSec,
        'at': at.toIso8601String(),
      };

  factory CallLog.fromJson(Map j) => CallLog(
        j['id'],
        j['vehicleId'],
        j['callerAlias'],
        j['calleeAlias'],
        j['durationSec'] ?? 0,
        DateTime.parse(j['at']),
      );
}

class Notif {
  String id, userId, reportId, title;
  DateTime at;
  bool read;

  Notif(this.id, this.userId, this.reportId, this.title, this.at, [this.read = false]);

  Map<String, dynamic> toJson() => {'id': id, 'userId': userId, 'reportId': reportId, 'title': title, 'at': at.toIso8601String(), 'read': read};

  factory Notif.fromJson(Map j) => Notif(j['id'], j['userId'], j['reportId'], j['title'], DateTime.parse(j['at']), j['read']);
}

class Audit {
  String actor, action, detail;
  DateTime at;

  Audit(this.actor, this.action, this.detail, this.at);

  Map<String, dynamic> toJson() => {'actor': actor, 'action': action, 'detail': detail, 'at': at.toIso8601String()};

  factory Audit.fromJson(Map j) => Audit(j['actor'], j['action'], j['detail'], DateTime.parse(j['at']));
}

class Db {
  List<User> users = [];
  List<Vehicle> vehicles = [];
  List<Driver> drivers = [];
  List<Report> reports = [];
  List<Notif> notifs = [];
  List<Audit> audits = [];
  List<ChatThread> chats = [];
  List<ActiveCall> activeCalls = [];
  List<CallLog> calls = [];
  List<VerificationRequest> verifications = [];
  int seq = 0;

  Db();

  Map<String, dynamic> toJson() => {
        'users': users.map((e) => e.toJson()).toList(),
        'vehicles': vehicles.map((e) => e.toJson()).toList(),
        'drivers': drivers.map((e) => e.toJson()).toList(),
        'reports': reports.map((e) => e.toJson()).toList(),
        'notifs': notifs.map((e) => e.toJson()).toList(),
        'audits': audits.map((e) => e.toJson()).toList(),
        'chats': chats.map((e) => e.toJson()).toList(),
        'activeCalls': activeCalls.map((e) => e.toJson()).toList(),
        'calls': calls.map((e) => e.toJson()).toList(),
        'verifications': verifications.map((e) => e.toJson()).toList(),
        'seq': seq,
      };

  Db.fromJson(Map j) {
    users = [for (final e in j['users']) User.fromJson(e)];
    vehicles = [for (final e in j['vehicles']) Vehicle.fromJson(e)];
    drivers = [for (final e in j['drivers']) Driver.fromJson(e)];
    reports = [for (final e in j['reports']) Report.fromJson(e)];
    notifs = [for (final e in j['notifs']) Notif.fromJson(e)];
    audits = [for (final e in j['audits']) Audit.fromJson(e)];
    chats = [for (final e in (j['chats'] as List? ?? const [])) ChatThread.fromJson(e)];
    activeCalls = [for (final e in (j['activeCalls'] as List? ?? const [])) ActiveCall.fromJson(e)];
    calls = [for (final e in (j['calls'] as List? ?? const [])) CallLog.fromJson(e)];
    verifications = [for (final e in (j['verifications'] as List? ?? const [])) VerificationRequest.fromJson(e)];
    seq = j['seq'] ?? 0;
  }
}
