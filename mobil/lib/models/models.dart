/// Backend sözleşmesinin Dart karşılığı.
///
/// Alan adları backend Resource sınıflarıyla birebir aynıdır. Foundation
/// aşamasında kod üretimi (freezed/json_serializable) kurulmadı: fazladan
/// build_runner adımı ve üretilmiş dosyalar, elle yazılmış birkaç
/// fromJson'dan daha pahalı olurdu. Model sayısı büyüdüğünde yeniden
/// değerlendirilmeli.
library;

enum Role {
  owner,
  member;

  static Role fromJson(String value) =>
      value == 'owner' ? Role.owner : Role.member;

  String get value => name;
}

class User {
  const User({
    required this.id,
    required this.name,
    required this.email,
    this.emailVerifiedAt,
    this.activeCompanyId,
  });

  factory User.fromJson(Map<String, dynamic> json) => User(
        id: json['id'] as int,
        name: json['name'] as String,
        email: json['email'] as String,
        emailVerifiedAt: json['email_verified_at'] as String?,
        activeCompanyId: json['active_company_id'] as int?,
      );

  final int id;
  final String name;
  final String email;
  final String? emailVerifiedAt;
  final int? activeCompanyId;

  bool get isEmailVerified => emailVerifiedAt != null;
}

class Company {
  const Company({required this.id, required this.name, this.role});

  factory Company.fromJson(Map<String, dynamic> json) => Company(
        id: json['id'] as int,
        name: json['name'] as String,
        role:
            json['role'] == null ? null : Role.fromJson(json['role'] as String),
      );

  final int id;
  final String name;

  /// Yalnızca üyelik listesinde döner.
  final Role? role;
}

class Customer {
  const Customer({
    required this.id,
    required this.customerNo,
    required this.name,
    this.phone,
    this.createdAt,
    this.updatedAt,
  });

  factory Customer.fromJson(Map<String, dynamic> json) => Customer(
        id: json['id'] as int,
        customerNo: json['customer_no'] as int,
        name: json['name'] as String,
        phone: json['phone'] as String?,
        createdAt: json['created_at'] as String?,
        updatedAt: json['updated_at'] as String?,
      );

  final int id;

  /// Kullanıcıya gösterilen numara. Şirket içinde artar; `id` DEĞİLDİR.
  final int customerNo;

  final String name;
  final String? phone;

  /// CustomerResource bu iki alanı da döndürür (ISO-8601). Detay ekranı
  /// için modelde; `company_id` resource'ta zaten YOK.
  final String? createdAt;
  final String? updatedAt;
}

/// Görev yanıtlarında kullanılan, kişisel bilgileri sınırlı özet.
class TaskPersonSummary {
  const TaskPersonSummary({required this.id, required this.name});

  factory TaskPersonSummary.fromJson(Map<String, dynamic> json) =>
      TaskPersonSummary(id: json['id'] as int, name: json['name'] as String);

  final int id;
  final String name;
}

/// Görev yanıtlarında kullanılan müşteri özeti.
class TaskCustomerSummary {
  const TaskCustomerSummary({
    required this.id,
    required this.customerNo,
    required this.name,
  });

  factory TaskCustomerSummary.fromJson(Map<String, dynamic> json) =>
      TaskCustomerSummary(
        id: json['id'] as int,
        customerNo: json['customer_no'] as int,
        name: json['name'] as String,
      );

  final int id;
  final int customerNo;
  final String name;
}

/// Görev — `is_completed` ve saat dilimi backend yanıtından alınır.
class Task {
  const Task({
    required this.id,
    required this.title,
    required this.isCompleted,
    this.note,
    this.scheduledDate,
    this.scheduledTime,
    this.completedAt,
    this.customer,
    this.createdBy,
    this.assignedTo,
    this.createdAt,
    this.updatedAt,
  });

  factory Task.fromJson(Map<String, dynamic> json) => Task(
        id: json['id'] as int,
        title: json['title'] as String,
        note: json['note'] as String?,
        scheduledDate: json['scheduled_date'] as String?,
        scheduledTime: json['scheduled_time'] as String?,
        completedAt: json['completed_at'] as String?,
        isCompleted: json['is_completed'] as bool,
        customer: json['customer'] == null
            ? null
            : TaskCustomerSummary.fromJson(
                json['customer'] as Map<String, dynamic>,
              ),
        createdBy: json['created_by'] == null
            ? null
            : TaskPersonSummary.fromJson(
                json['created_by'] as Map<String, dynamic>,
              ),
        assignedTo: json['assigned_to'] == null
            ? null
            : TaskPersonSummary.fromJson(
                json['assigned_to'] as Map<String, dynamic>,
              ),
        createdAt: json['created_at'] as String?,
        updatedAt: json['updated_at'] as String?,
      );

  final int id;
  final String title;
  final String? note;
  final String? scheduledDate;
  final String? scheduledTime;
  final String? completedAt;
  final bool isCompleted;
  final TaskCustomerSummary? customer;
  final TaskPersonSummary? createdBy;
  final TaskPersonSummary? assignedTo;
  final String? createdAt;
  final String? updatedAt;
}

/// POST/PUT /tasks gövdesi. Tam PUT sözleşmesi için scheduled_time daima
/// gönderilir; şirket, tamamlanma ve oluşturan bilgileri istemciden gelmez.
class TaskInput {
  const TaskInput({
    required this.title,
    required this.scheduledDate,
    required this.scheduledTime,
    this.note,
    this.customerId,
    this.assignedTo,
  });

  final String title;
  final String? note;
  final String scheduledDate;
  final String? scheduledTime;
  final int? customerId;
  final int? assignedTo;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'title': title,
        'note': note,
        'scheduled_date': scheduledDate,
        'scheduled_time': scheduledTime,
        'customer_id': customerId,
        'assigned_to': assignedTo,
      };
}

/// Müşteri özeti finans yanıtlarında.
class FinanceCustomerSummary {
  const FinanceCustomerSummary({
    required this.id,
    required this.customerNo,
    required this.name,
  });

  factory FinanceCustomerSummary.fromJson(Map<String, dynamic> json) =>
      FinanceCustomerSummary(
        id: json['id'] as int,
        customerNo: json['customer_no'] as int,
        name: json['name'] as String,
      );

  final int id;
  final int customerNo;
  final String name;
}

/// Gelir/gider kaydı. Tutar alanları sunucudan gelen minor unit değeridir.
class FinanceEntry {
  const FinanceEntry({
    required this.id,
    required this.direction,
    required this.netMinor,
    required this.vatMinor,
    required this.grossMinor,
    required this.currency,
    this.financialDate,
    this.category,
    this.note,
    this.vatRateBp,
    this.calculationBasis,
    this.customer,
    this.voidedAt,
    this.voidReason,
  });

  factory FinanceEntry.fromJson(Map<String, dynamic> json) => FinanceEntry(
        id: json['id'] as int,
        direction: json['direction'] as String,
        financialDate: json['financial_date'] as String?,
        category: json['category'] as String?,
        note: json['note'] as String?,
        netMinor: json['net_minor'] as int,
        vatRateBp: json['vat_rate_bp'] as int?,
        calculationBasis:
            (json['calculation'] as Map<String, dynamic>?)?['basis'] as String?,
        vatMinor: json['vat_minor'] as int,
        grossMinor: json['gross_minor'] as int,
        currency: json['currency'] as String,
        customer: json['customer'] == null
            ? null
            : FinanceCustomerSummary.fromJson(
                json['customer'] as Map<String, dynamic>,
              ),
        voidedAt: json['voided_at'] as String?,
        voidReason: json['void_reason'] as String?,
      );

  final int id;
  final String direction;
  final String? financialDate;
  final String? category;
  final String? note;
  final int netMinor;
  final int? vatRateBp;
  final String? calculationBasis;
  final int vatMinor;
  final int grossMinor;
  final String currency;
  final FinanceCustomerSummary? customer;
  final String? voidedAt;
  final String? voidReason;
  bool get isVoided => voidedAt != null;
}

class PaymentAllocation {
  const PaymentAllocation({
    required this.amountMinor,
    this.entryId,
    this.entryDate,
    this.entryGrossMinor,
  });

  factory PaymentAllocation.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic>? entry =
        json['finance_entry'] as Map<String, dynamic>?;
    return PaymentAllocation(
      amountMinor: json['amount_minor'] as int,
      entryId: entry?['id'] as int?,
      entryDate: entry?['financial_date'] as String?,
      entryGrossMinor: entry?['gross_minor'] as int?,
    );
  }

  final int amountMinor;
  final int? entryId;
  final String? entryDate;
  final int? entryGrossMinor;
}

/// Tahsilat kaydı; kalan/dağıtılan tutar sunucu tarafından türetilir.
class Payment {
  const Payment({
    required this.id,
    required this.amountMinor,
    required this.allocatedMinor,
    required this.remainingMinor,
    required this.currency,
    this.financialDate,
    this.method,
    this.note,
    this.customer,
    this.allocations = const <PaymentAllocation>[],
    this.voidedAt,
    this.voidReason,
  });

  factory Payment.fromJson(Map<String, dynamic> json) => Payment(
        id: json['id'] as int,
        financialDate: json['financial_date'] as String?,
        amountMinor: json['amount_minor'] as int,
        currency: json['currency'] as String,
        method: json['method'] as String?,
        note: json['note'] as String?,
        customer: json['customer'] == null
            ? null
            : FinanceCustomerSummary.fromJson(
                json['customer'] as Map<String, dynamic>,
              ),
        allocations: (json['allocations'] as List<dynamic>? ?? <dynamic>[])
            .map(
              (dynamic item) =>
                  PaymentAllocation.fromJson(item as Map<String, dynamic>),
            )
            .toList(),
        allocatedMinor: json['allocated_minor'] as int,
        remainingMinor: json['remaining_minor'] as int,
        voidedAt: json['voided_at'] as String?,
        voidReason: json['void_reason'] as String?,
      );

  final int id;
  final String? financialDate;
  final int amountMinor;
  final String currency;
  final String? method;
  final String? note;
  final FinanceCustomerSummary? customer;
  final List<PaymentAllocation> allocations;
  final int allocatedMinor;
  final int remainingMinor;
  final String? voidedAt;
  final String? voidReason;
  bool get isVoided => voidedAt != null;
}

/// API isteği gövdeleri: istemci hesaplanmış KDV/toplam alanı göndermez.
class FinanceEntryInput {
  const FinanceEntryInput({
    required this.direction,
    required this.financialDate,
    required this.amountBasis,
    required this.amountMinor,
    required this.vatRateBp,
    this.customerId,
    this.category,
    this.note,
  });

  final String direction;
  final String financialDate;
  final String amountBasis;
  final int amountMinor;
  final int? vatRateBp;
  final int? customerId;
  final String? category;
  final String? note;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'direction': direction,
        'financial_date': financialDate,
        'amount_basis': amountBasis,
        'amount_minor': amountMinor,
        'vat_rate_bp': vatRateBp,
        'currency': 'TRY',
        'customer_id': customerId,
        'category': category,
        'note': note,
      };
}

class PaymentInput {
  const PaymentInput({
    required this.financialDate,
    required this.amountMinor,
    this.customerId,
    this.method,
    this.note,
    this.allocations = const <Map<String, int>>[],
  });

  final String financialDate;
  final int amountMinor;
  final int? customerId;
  final String? method;
  final String? note;
  final List<Map<String, int>> allocations;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'financial_date': financialDate,
        'amount_minor': amountMinor,
        'currency': 'TRY',
        'customer_id': customerId,
        'method': method,
        'note': note,
        'allocations': allocations,
      };
}

class Member {
  const Member({
    required this.id,
    required this.name,
    required this.email,
    this.role,
    this.createdAt,
    this.updatedAt,
  });

  factory Member.fromJson(Map<String, dynamic> json) => Member(
        id: json['id'] as int,
        name: json['name'] as String,
        email: json['email'] as String,
        // Alan YOKSA null bırakılır; varsayım YAPILMAZ.
        role:
            json['role'] == null ? null : Role.fromJson(json['role'] as String),
        createdAt: json['created_at'] as String?,
        updatedAt: json['updated_at'] as String?,
      );

  final int id;
  final String name;
  final String email;

  /// Rol kullanıcının değil ÜYELİĞİN özelliğidir ve backend'de pivot'tan
  /// okunur. Pivot yüklenmemişse MemberResource bu alanı HİÇ döndürmez —
  /// bu yüzden nullable. 'member' varsaymak, kullanıcıya doğrulanmamış
  /// bir yetki bilgisi göstermek olurdu.
  final Role? role;

  final String? createdAt;
  final String? updatedAt;
}

enum InvitationStatus { pending, accepted, revoked, expired }

class Invitation {
  const Invitation({
    required this.id,
    required this.email,
    required this.role,
    required this.status,
    this.expiresAt,
    this.createdAt,
  });

  factory Invitation.fromJson(Map<String, dynamic> json) => Invitation(
        id: json['id'] as int,
        // Backend maskeli döndürür: "a***@example.com"
        email: json['email'] as String,
        role: Role.fromJson(json['role'] as String),
        status: InvitationStatus.values.firstWhere(
          (InvitationStatus status) => status.name == json['status'],
          orElse: () => InvitationStatus.pending,
        ),
        expiresAt: json['expires_at'] as String?,
        createdAt: json['created_at'] as String?,
      );

  final int id;
  final String email;
  final Role role;
  final InvitationStatus status;
  final String? expiresAt;
  final String? createdAt;
}

/// Oturumdaki kullanıcıya gelen şirket daveti.
///
/// Bu yanıt bilerek e-posta ve davet tokenı taşımaz; yalnız şirket özeti,
/// rol ve durum ekrana girer.
class IncomingInvitation {
  const IncomingInvitation({
    required this.id,
    required this.role,
    required this.status,
    this.companyId,
    this.companyName,
    this.expiresAt,
    this.createdAt,
  });

  factory IncomingInvitation.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> company =
        json['company'] as Map<String, dynamic>? ?? <String, dynamic>{};

    return IncomingInvitation(
      id: json['id'] as int,
      companyId: company['id'] as int?,
      companyName: company['name'] as String?,
      role: Role.fromJson(json['role'] as String),
      status: InvitationStatus.values.firstWhere(
        (InvitationStatus status) => status.name == json['status'],
        orElse: () => InvitationStatus.pending,
      ),
      expiresAt: json['expires_at'] as String?,
      createdAt: json['created_at'] as String?,
    );
  }

  final int id;
  final int? companyId;
  final String? companyName;
  final Role role;
  final InvitationStatus status;
  final String? expiresAt;
  final String? createdAt;
}

/// Denetim kaydının aktörü — TAM kullanıcı değil ÖZET.
///
/// Backend bilinçli olarak yalnızca id ve name gönderir: audit listesi,
/// kullanıcı verisini dolaylı yoldan dışarı sızdıran bir uç hâline
/// gelmemeli. E-POSTA ALANI YOKTUR ve burada da OKUNMAZ — yanıt bir gün
/// fazladan alan taşısa bile modele girmez.
class AuditActor {
  const AuditActor({required this.id, required this.name});

  factory AuditActor.fromJson(Map<String, dynamic> json) => AuditActor(
        id: json['id'] as int,
        name: json['name'] as String,
      );

  final int id;
  final String name;
}

/// Kaydın konusu: hangi nesneye ne yapıldı.
///
/// `type` sınıf yolu DEĞİL kısa addır ('customer', 'user'); kısaltmayı
/// backend yapar, iç sınıf yapısı API'ye sızmaz.
class AuditableRef {
  const AuditableRef({required this.type, required this.id});

  factory AuditableRef.fromJson(Map<String, dynamic> json) => AuditableRef(
        type: json['type'] as String,
        id: json['id'] as int,
      );

  final String type;
  final int id;
}

/// Denetim kaydı — AuditLogResource ile birebir.
///
/// Yanıtın TAM alan listesi (backend testiyle sabitlenmiş):
///   id, action, actor?, auditable?, old_values, new_values, metadata,
///   ip_address, created_at
///
/// `company_id` ve `user_agent` yanıtta HİÇ YOKTUR; bu yüzden modelde de
/// yok.
///
/// `actor` ve `auditable` KOŞULLU alanlardır ($this->when): aktörü olmayan
/// bir kayıtta anahtar hiç gelmez. Bu yüzden nullable — 'Sistem' gibi bir
/// varsayım yapmak, doğrulanmamış bilgi göstermek olurdu.
///
/// Üç sözlük (`metadata`, `old_values`, `new_values`) HAM hâlleriyle
/// taşınır ama ham hâlleriyle GÖSTERİLMEZ: gösterim beyaz listeden geçer
/// (features/audit/audit_format.dart).
class AuditLog {
  const AuditLog({
    required this.id,
    required this.action,
    this.actor,
    this.auditable,
    this.oldValues,
    this.newValues,
    this.metadata,
    this.ipAddress,
    this.createdAt,
  });

  factory AuditLog.fromJson(Map<String, dynamic> json) => AuditLog(
        id: json['id'] as int,
        action: json['action'] as String,
        actor: json['actor'] == null
            ? null
            : AuditActor.fromJson(json['actor'] as Map<String, dynamic>),
        auditable: json['auditable'] == null
            ? null
            : AuditableRef.fromJson(json['auditable'] as Map<String, dynamic>),
        oldValues: json['old_values'] as Map<String, dynamic>?,
        newValues: json['new_values'] as Map<String, dynamic>?,
        metadata: json['metadata'] as Map<String, dynamic>?,
        ipAddress: json['ip_address'] as String?,
        createdAt: json['created_at'] as String?,
      );

  final int id;

  /// Makine-okunur kod ('customer.created'). Kullanıcıya etiketi
  /// gösterilir; tanınmayan kod ham hâliyle kalır, uydurulmaz.
  final String action;

  final AuditActor? actor;
  final AuditableRef? auditable;

  final Map<String, dynamic>? oldValues;
  final Map<String, dynamic>? newValues;
  final Map<String, dynamic>? metadata;

  final String? ipAddress;
  final String? createdAt;
}

class Session {
  const Session({
    required this.id,
    required this.name,
    required this.current,
    this.lastUsedAt,
    this.createdAt,
  });

  factory Session.fromJson(Map<String, dynamic> json) => Session(
        id: json['id'] as int,
        name: json['name'] as String,
        current: json['current'] as bool? ?? false,
        lastUsedAt: json['last_used_at'] as String?,
        createdAt: json['created_at'] as String?,
      );

  final int id;
  final String name;
  final bool current;
  final String? lastUsedAt;
  final String? createdAt;
}

/// POST /auth/login yanıtı.
class LoginResult {
  const LoginResult({required this.token, required this.user});

  factory LoginResult.fromJson(Map<String, dynamic> json) => LoginResult(
        token: json['token'] as String,
        user: User.fromJson(json['user'] as Map<String, dynamic>),
      );

  final String token;
  final User user;
}
