import 'dart:convert';

import 'net.dart';

Json asJson(Object? o) => (o as Map).cast<String, dynamic>();
List<Json> asList(Object? o) => [for (final x in o as List) asJson(x)];

enum KycStatus {
  none,
  inProgress,
  needsReview,
  approved,
  rejected,
  expired;

  static KycStatus of(Object? s) => switch (s) {
    'in_progress' => inProgress,
    'needs_review' => needsReview,
    'approved' => approved,
    'rejected' => rejected,
    'expired' => expired,
    _ => none,
  };
}

class Me {
  Me(
    this.phone,
    this.fullName,
    this.nrc,
    this.dob,
    this.domicile,
    this.occupation,
    this.kyc,
    this.reasons,
    this.canTransfer,
    this.dailyLimit,
    this.faceFrom,
  );

  factory Me.from(Json j) {
    final k = asJson(j['kyc']), l = asJson(j['limits']);
    return Me(
      '${j['phone']}',
      j['full_name'] as String?,
      j['nrc_no'] as String?,
      j['dob'] as String?,
      j['domicile'] as String?,
      j['occupation'] as String?,
      KycStatus.of(k['status']),
      [for (final r in k['reasons'] as List? ?? const []) '$r'],
      l['can_transfer'] == true,
      (l['daily_limit'] as num).toInt(),
      (l['face_required_from'] as num).toInt(),
    );
  }

  final String phone;
  final String? fullName, nrc, dob, domicile, occupation;
  final KycStatus kyc;
  final List<String> reasons;
  final bool canTransfer;
  final int dailyLimit, faceFrom;
}

class Account {
  Account.from(Json j)
    : id = '${j['account_id']}',
      number = '${j['account_number']}',
      holder = '${j['holder_name']}',
      balance = (j['balance'] as num).toInt();
  final String id, number, holder;
  final int balance;
}

class Txn {
  Txn.from(Json j)
    : id = '${j['transaction_id']}',
      isIn = j['direction'] == 'in',
      amount = (j['amount'] as num).toInt(),
      balanceAfter = (j['balance_after'] as num).toInt(),
      counterparty = '${j['counterparty'] ?? ''}',
      note = '${j['note'] ?? ''}',
      at = DateTime.parse('${j['created_at']}');
  final String id, counterparty, note;
  final bool isIn;
  final int amount, balanceAfter;
  final DateTime at;
}

class Person {
  Person.from(Json j)
    : id = '${j['beneficiary_id']}',
      number = '${j['account_number']}',
      holder = '${j['holder_name']}',
      nickname = '${j['nickname'] ?? ''}';
  final String id, number, holder, nickname;
  String get label => nickname.isEmpty ? holder : nickname;
}

/// A transfer to do again.
class Template {
  const Template({
    required this.name,
    required this.number,
    required this.holder,
    required this.amount,
    required this.note,
  });
  final String name, number, holder, note;
  final int amount;
  String get id => '$number|$amount|$note';
  Json get json => {
    'name': name,
    'number': number,
    'holder': holder,
    'amount': amount,
    'note': note,
  };

  /// What this phone kept. Anything that cannot be read counts as nothing.
  static List<Template> read(String? s) {
    try {
      return [
        for (final j in jsonDecode(s ?? '[]') as List)
          Template(
            name: j['name'] as String,
            number: j['number'] as String,
            holder: j['holder'] as String,
            amount: j['amount'] as int,
            note: j['note'] as String,
          ),
      ];
    } on Object {
      return [];
    }
  }
}

class Transfer {
  Transfer.from(Json j, this.expiresAt)
    : id = '${j['transfer_id']}',
      status = '${j['status']}',
      requires = [for (final r in j['requires'] as List) '$r'],
      fromId = '${j['from_account_id']}',
      to = '${j['to_account_number']}',
      toName = '${j['to_name']}',
      amount = (j['amount'] as num).toInt(),
      note = '${j['note'] ?? ''}',
      completedAt = j['completed_at'] == null
          ? null
          : DateTime.parse('${j['completed_at']}');
  final String id, status, fromId, to, toName, note;
  final List<String> requires;
  final int amount;
  final DateTime? completedAt;
  final DateTime expiresAt;
  bool get needsFace => requires.contains('face');
}

/// Fields of the card, in the order they are printed.
const kycFieldOrder = [
  'nrc_no',
  'issue_date',
  'name',
  'father_name',
  'dob',
  'ethnicity_religion',
  'height',
  'blood_type',
  'birthmark',
  'sr_no',
  'occupation',
  'domicile',
];

/// How the form names the person who gets the money.
enum SendBy { account, phone, card }

typedef Found = ({String number, String name});

/// Whose number is this? Null when nobody has it. The backend has no such call yet: see AppFlow.finder.
typedef NameFinder = Future<Found?> Function(SendBy by, String value);

class KycField {
  KycField.from(Json j)
    : value = '${j['value'] ?? ''}',
      needsReview = j['needs_review'] == true,
      edited = j['edited'] == true;
  final String value;
  final bool needsReview, edited;
}

Map<String, KycField> kycFields(Object? o) => o is Map
    ? {
        for (final e in o.entries)
          if (e.value is Map) '${e.key}': KycField.from(asJson(e.value)),
      }
    : {};

class Challenge {
  Challenge.from(Json j)
    : id = '${j['challenge_id']}',
      actions = [for (final a in j['actions'] as List) '$a'],
      frames = (j['frames_required'] as num).toInt(),
      expiresAt = DateTime.parse('${j['expires_at']}');
  final String id;
  final List<String> actions;
  final int frames;
  final DateTime expiresAt;
}

/// Whether the step was done, and if not, what to tell the person.
class StepAnswer {
  StepAnswer.from(Json j)
    : done = j['done'] == true,
      hint = '${j['hint'] ?? ''}';
  final bool done;
  final String hint;
}

/// The text that the person agrees to before the check. It is shown as the server sends it, never kept in the app:
/// the bank may change it on any day, and then everybody has to agree again.
class Terms {
  Terms.from(Json j)
    : version = '${j['version']}',
      lang = '${j['lang']}',
      title = '${j['title'] ?? ''}',
      text = '${j['text'] ?? ''}',
      due = j['required'] != false && j['accepted_at'] == null;
  final String version, lang, title, text;

  /// The person still has to agree to this version.
  final bool due;

  /// The text in lines, each with whether it is an item of a list. It is plain text with `- ` before an item.
  List<(bool, String)> get lines => [
    for (final l in text.split('\n'))
      if (l.trim() case final t when t.isNotEmpty)
        t.startsWith('- ') ? (true, t.substring(2).trim()) : (false, t),
  ];
}

class FaceResult {
  FaceResult.from(Json j)
    : passed = j['passed'] == true,
      problem = j['problem'] as String?,
      left = (j['attempts_left'] as num?)?.toInt() ?? 0;
  final bool passed;
  final String? problem;
  final int left;
}

class OtpTicket {
  OtpTicket(
    this.phone,
    this.expiresAt,
    this.resendAt,
    this.demoOtp,
    this.faceRequired,
  );
  factory OtpTicket.from(Json j, DateTime now) => OtpTicket(
    '${j['phone']}',
    now.add(Duration(seconds: (j['expires_in'] as num).toInt())),
    now.add(Duration(seconds: (j['resend_after'] as num).toInt())),
    j['demo_otp'] as String?,
    j['face_required'] == true,
  );
  final String phone;
  final DateTime expiresAt, resendAt;
  final String? demoOtp;
  final bool faceRequired;
}
